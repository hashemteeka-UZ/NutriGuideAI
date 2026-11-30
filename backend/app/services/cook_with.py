"""Cook with what I have (v2): catalog meals ranked by the ingredients the user already has.

Order: the share of a meal's ingredients the user has (most first); safety is a filter, not a
score: a meal that fails Layer 1 for this user (allergens, excluded ingredients, condition
avoid tags and per-meal limits) in every slot is never returned. Then the fit of one serving
to the energy left today, then the learned preference (LinUCB mean), then the catalog order.
"""

from __future__ import annotations

from collections.abc import Sequence
from dataclasses import dataclass
from datetime import datetime
from decimal import Decimal
from typing import Final

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.text import pick_name
from app.db.models import Ingredient, UserProfile, UserTarget
from app.db.models.user import MealSlot
from app.ml.planning import learned_means
from app.services.adherence import daily_adherence
from app.services.common import to_decimal, zone
from app.services.condition_limits import ENERGY_NUTRIENT, resolve_condition_limits
from app.services.meal_catalog import MealSummaryData, summaries_for
from app.services.meal_filter import (
    DEFAULT_MULTIPLIER,
    evaluate_meal,
    load_meal_facts,
    load_user_preferences,
)
from app.services.planner import MissingTargetError
from app.services.screening import ProfileNotFoundError

COOK_WITH_LIMIT: Final = 10
MAX_INGREDIENTS: Final = 60


@dataclass(frozen=True)
class MissingIngredient:
    ingredient_id: int
    name: str


@dataclass(frozen=True)
class CookWithMatch:
    meal: MealSummaryData
    have_count: int
    total_count: int
    missing: tuple[MissingIngredient, ...]
    slots: tuple[str, ...]


@dataclass(frozen=True)
class CookWithResult:
    remaining_kcal: int | None
    matches: tuple[CookWithMatch, ...]


def _remaining_kcal(session: Session, user_id: int, now: datetime) -> Decimal | None:
    profile = session.get(UserProfile, user_id)
    if profile is None:
        raise ProfileNotFoundError(f"user {user_id} has no user_profiles row")
    target = session.execute(
        select(UserTarget).where(UserTarget.user_id == user_id, UserTarget.valid_to.is_(None))
    ).scalar_one_or_none()
    if target is None:
        raise MissingTargetError(f"user {user_id} has no current user_targets row")
    today = now.astimezone(zone(profile.timezone)).date()
    eaten = daily_adherence(session, user_id, today).energy_kcal
    # A log with unknown energy leaves the day unknown: no fit term rather than a wrong one.
    return None if eaten is None else to_decimal(target.target_kcal) - eaten


def cook_with(
    session: Session,
    user_id: int,
    ingredient_ids: Sequence[int],
    now: datetime,
    lang: str,
) -> CookWithResult:
    have = frozenset(ingredient_ids)
    remaining = _remaining_kcal(session, user_id, now)
    target = session.execute(
        select(UserTarget.target_kcal).where(
            UserTarget.user_id == user_id, UserTarget.valid_to.is_(None)
        )
    ).scalar_one()
    limits = resolve_condition_limits(session, user_id, to_decimal(target))
    preferences = load_user_preferences(session, user_id)

    rows: list[tuple[Decimal, int, Decimal, int, tuple[str, ...], frozenset[int]]] = []
    for meal in load_meal_facts(session):
        if not meal.is_active or not meal.ingredient_ids:
            continue
        shared = meal.ingredient_ids & have
        if not shared:
            continue
        slots = tuple(
            slot.value
            for slot in MealSlot
            if evaluate_meal(meal, preferences, slot, limits, DEFAULT_MULTIPLIER).eligible
        )
        if not slots:
            continue
        energy = meal.per_serving.get(ENERGY_NUTRIENT)
        fit = (
            abs(energy - remaining)
            if energy is not None and remaining is not None and remaining > 0
            else Decimal(0)
        )
        share = Decimal(len(shared)) / Decimal(len(meal.ingredient_ids))
        rows.append((share, len(shared), fit, meal.meal_id, slots, meal.ingredient_ids - have))

    means = learned_means(session, user_id, [row[3] for row in rows])
    rows.sort(key=lambda row: (-row[0], -row[1], row[2], -means.get(row[3], 0.0), row[3]))
    chosen = rows[:COOK_WITH_LIMIT]

    summaries = summaries_for(session, user_id, [row[3] for row in chosen], lang)
    missing_ids = sorted({ingredient for row in chosen for ingredient in row[5]})
    names = {
        ingredient_id: pick_name(lang, name_ar, name_en)
        for ingredient_id, name_ar, name_en in session.execute(
            select(
                Ingredient.ingredient_id, Ingredient.canonical_name_ar, Ingredient.canonical_name
            ).where(Ingredient.ingredient_id.in_(missing_ids))
        ).all()
    }
    matches: list[CookWithMatch] = []
    for _share, count, _fit, meal_id, slots, missing in chosen:
        stored = summaries.get(meal_id)
        if stored is None:
            continue
        matches.append(
            CookWithMatch(
                meal=stored.summary,
                have_count=count,
                total_count=count + len(missing),
                missing=tuple(
                    MissingIngredient(ingredient_id, names.get(ingredient_id, ""))
                    for ingredient_id in sorted(missing)
                ),
                slots=slots,
            )
        )
    return CookWithResult(
        remaining_kcal=None if remaining is None else int(remaining.to_integral_value()),
        matches=tuple(matches),
    )
