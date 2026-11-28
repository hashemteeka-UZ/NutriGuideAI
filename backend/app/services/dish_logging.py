"""Off-catalog dish logs (v2): one consumption_logs row plus its consumption_log_items.

A dish (a photo result, a scanned product, or a hand-made list) has no meal and no food; it
carries entry_label, entry_group = its client_uuid, and grams_consumed = the sum of its items.
nutrients_snapshot is computed here, once: an ingredient item uses its default food's values
per 100 g (§9.8), a product item its cached per-100 g label values. A nutrient that one item
does not know is left out of the dish snapshot, so the day total reads as unknown, not zero.
"""

from __future__ import annotations

from collections import defaultdict
from collections.abc import Sequence
from dataclasses import dataclass
from datetime import datetime
from decimal import Decimal
from typing import Any, Final
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.db.models import ConsumptionLog, ConsumptionLogItem, Ingredient
from app.services.common import InputRejectedError, measure, require_aware
from app.services.consumption import (
    SNAPSHOT_NUTRIENTS_KEY,
    SNAPSHOT_VERSION_KEY,
    ClientUuidConflictError,
    IncompleteNutritionError,
    LogResult,
    LogStatus,
    checked_slot,
    food_snapshot,
    local_date,
)
from app.services.meal_nutrition import COMPUTATION_VERSION
from app.services.products import PER100_TO_NUTRIENT, product_for_log, validate_barcode

MAX_ITEMS: Final = 20
MAX_LABEL: Final = 120
PRODUCT_PLACES: Final = Decimal("0.001")


class IngredientNotFoundError(LookupError):
    pass


@dataclass(frozen=True)
class DishItemInput:
    label: str
    grams: Decimal | int | float
    ingredient_id: int | None = None
    product_barcode: str | None = None


@dataclass(frozen=True)
class _Item:
    ingredient_id: int | None
    product_barcode: str | None
    label: str
    grams: Decimal


def _label(text: str, name: str) -> str:
    cleaned = text.strip()
    if not cleaned or len(cleaned) > MAX_LABEL:
        raise InputRejectedError(f"{name} must be 1 to {MAX_LABEL} characters")
    return cleaned


def _items(items: Sequence[DishItemInput]) -> list[_Item]:
    if not 1 <= len(items) <= MAX_ITEMS:
        raise InputRejectedError(f"a dish has 1 to {MAX_ITEMS} items")
    checked: list[_Item] = []
    for item in items:
        if (item.ingredient_id is None) == (item.product_barcode is None):
            raise InputRejectedError("each item has exactly one of ingredient_id, product_barcode")
        grams = measure(item.grams, "grams")
        if grams <= 0:
            raise InputRejectedError("grams must be > 0")
        barcode = None if item.product_barcode is None else validate_barcode(item.product_barcode)
        checked.append(_Item(item.ingredient_id, barcode, _label(item.label, "label"), grams))
    return checked


def _item_amounts(session: Session, user_id: int, item: _Item) -> dict[str, Decimal]:
    if item.ingredient_id is not None:
        ingredient = session.get(Ingredient, item.ingredient_id)
        if ingredient is None:
            raise IngredientNotFoundError(f"ingredient {item.ingredient_id} does not exist")
        if ingredient.default_food_id is None:
            raise IncompleteNutritionError(f"ingredient {ingredient.code} has no food values")
        snapshot = food_snapshot(session, ingredient.default_food_id, item.grams)
        return {code: Decimal(v) for code, v in snapshot[SNAPSHOT_NUTRIENTS_KEY].items()}
    assert item.product_barcode is not None
    product = product_for_log(session, user_id, item.product_barcode)
    amounts: dict[str, Decimal] = {}
    for key, code in PER100_TO_NUTRIENT.items():
        per100 = product.per100.get(key)
        if per100 is not None:
            value = Decimal(str(per100)) * item.grams / 100
            amounts[code] = value.quantize(PRODUCT_PLACES)
    return amounts


def dish_snapshot(session: Session, user_id: int, items: Sequence[_Item]) -> dict[str, Any]:
    """Sum over the items; a nutrient missing from any item is left out (unknown ≠ zero)."""
    totals: dict[str, Decimal] = defaultdict(Decimal)
    seen: list[set[str]] = []
    for item in items:
        amounts = _item_amounts(session, user_id, item)
        seen.append(set(amounts))
        for code, value in amounts.items():
            totals[code] += value
    known = set.intersection(*seen) if seen else set()
    return {
        SNAPSHOT_VERSION_KEY: COMPUTATION_VERSION,
        SNAPSHOT_NUTRIENTS_KEY: {code: str(totals[code]) for code in sorted(known)},
    }


def items_of(session: Session, log_ids: Sequence[int]) -> dict[int, list[ConsumptionLogItem]]:
    if not log_ids:
        return {}
    grouped: dict[int, list[ConsumptionLogItem]] = defaultdict(list)
    for row in session.scalars(
        select(ConsumptionLogItem)
        .where(ConsumptionLogItem.consumption_log_id.in_(log_ids))
        .order_by(ConsumptionLogItem.consumption_log_id, ConsumptionLogItem.id)
    ):
        grouped[row.consumption_log_id].append(row)
    return grouped


def _same(
    session: Session,
    row: ConsumptionLog,
    user_id: int,
    label: str,
    items: list[_Item],
    consumed_at: datetime,
    slot: str | None,
) -> bool:
    if (
        row.user_id != user_id
        or row.meal_id is not None
        or row.food_id is not None
        or row.entry_label != label
        or row.consumed_at != consumed_at
        or row.slot != slot
    ):
        return False
    stored = [
        _Item(i.ingredient_id, i.product_barcode, i.label, Decimal(str(i.grams)))
        for i in items_of(session, [row.id]).get(row.id, [])
    ]
    return stored == items


def log_dish(
    session: Session,
    user_id: int,
    label: str,
    items: Sequence[DishItemInput],
    consumed_at: datetime,
    slot: str | None,
    client_uuid: UUID,
    now: datetime,
) -> LogResult:
    """Insert the dish row and its items. A repeated client_uuid is DUPLICATE or a conflict."""
    require_aware(consumed_at, "consumed_at")
    require_aware(now, "now")
    name = _label(label, "label")
    checked = _items(items)
    slot = checked_slot(slot)
    existing = session.execute(
        select(ConsumptionLog).where(ConsumptionLog.client_uuid == client_uuid)
    ).scalar_one_or_none()
    if existing is not None:
        if _same(session, existing, user_id, name, checked, consumed_at, slot):
            return LogResult(existing, LogStatus.DUPLICATE)
        raise ClientUuidConflictError(
            f"client_uuid {client_uuid} already belongs to log {existing.id} with other content"
        )
    log = ConsumptionLog(
        user_id=user_id,
        consumed_at=consumed_at,
        log_date=local_date(session, user_id, consumed_at),
        slot=slot,
        plan_item_id=None,
        meal_id=None,
        food_id=None,
        servings_consumed=None,
        grams_consumed=float(sum((item.grams for item in checked), Decimal(0))),
        created_at=now,
        entry_group=client_uuid,
        entry_label=name,
        deleted_at=None,
        client_uuid=client_uuid,
        nutrients_snapshot=dish_snapshot(session, user_id, checked),
    )
    session.add(log)
    session.flush()
    for item in checked:
        session.add(
            ConsumptionLogItem(
                consumption_log_id=log.id,
                ingredient_id=item.ingredient_id,
                product_barcode=item.product_barcode,
                label=item.label,
                grams=float(item.grams),
            )
        )
    session.flush()
    return LogResult(log, LogStatus.CREATED)
