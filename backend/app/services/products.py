"""Packaged products by barcode (v2): Open Food Facts cache, label scans, personal evaluation.

Lookup order: the user's own confirmed label scan, then the shared Open Food Facts row while
it is younger than PRODUCT_CACHE_DAYS, then a fresh read (a stale row is served when the read
fails). Nutrition is stored per 100 g from the label/manufacturer values only; OFF estimates
are ignored. Numbers shown to the user always come from here, never from an LLM.

The evaluation uses the UK FSA front-of-pack criteria (Department of Health / FSA, "Guide to
creating a front of pack (FoP) nutrition label for pre-packed products sold through retail
outlets", November 2016, Tables 2-3 and Steps 3.1-3.2): food values per 100 g, drink values per
100 ml for products in the Open Food Facts category en:beverages (food criteria apply to food
"whether or not it is sold by volume"), and the per-portion HIGH limits when a serving is larger
than 100 g (food) or 150 ml (drink). It weighs the nutrients that matter for the user's
conditions, and gives a grade only when all four lights are known.
"""

from __future__ import annotations

from collections.abc import Iterable, Mapping
from dataclasses import dataclass
from datetime import datetime, timedelta
from decimal import Decimal
from enum import StrEnum
from typing import Any, Final

from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.db.models import (
    Allergen,
    HealthCondition,
    ProductCache,
    UserAllergenPref,
    UserHealthCondition,
)
from app.db.models.smart import ProductSource
from app.services.common import InputRejectedError, require_aware, round_half_up
from app.services.off_client import (
    OffClient,
    ProductLookupBusyError,
    ProductLookupUnavailableError,
)

PER100_PLACES: Final = 3
SALT_PER_SODIUM: Final = Decimal("2.5")  # salt (g) = sodium (g) x 2.5
KJ_PER_KCAL: Final = Decimal("4.184")

# per100 key -> (OFF nutrient name, unit we store)
PER100_FIELDS: Final[Mapping[str, tuple[str, str]]] = {
    "energy_kcal": ("energy-kcal", "kcal"),
    "protein_g": ("proteins", "g"),
    "carbs_g": ("carbohydrates", "g"),
    "sugars_g": ("sugars", "g"),
    "fat_g": ("fat", "g"),
    "sat_fat_g": ("saturated-fat", "g"),
    "fiber_g": ("fiber", "g"),
    "salt_g": ("salt", "g"),
    "sodium_mg": ("sodium", "mg"),
    "cholesterol_mg": ("cholesterol", "mg"),
    "potassium_mg": ("potassium", "mg"),
}
# per100 key -> mandatory nutrient code of nutrients_snapshot (§9.7)
PER100_TO_NUTRIENT: Final[Mapping[str, str]] = {
    "energy_kcal": "energy_kcal",
    "protein_g": "protein",
    "carbs_g": "carbohydrate",
    "sugars_g": "sugars",
    "fat_g": "total_fat",
    "sat_fat_g": "saturated_fat",
    "fiber_g": "fiber",
    "sodium_mg": "sodium",
    "cholesterol_mg": "cholesterol",
    "potassium_mg": "potassium",
}
_GRAMS_PER_UNIT: Final[Mapping[str, Decimal]] = {
    "kg": Decimal(1000),
    "g": Decimal(1),
    "mg": Decimal("0.001"),
    "µg": Decimal("0.000001"),
    "μg": Decimal("0.000001"),
    "mcg": Decimal("0.000001"),
}
_PER_100: Final = frozenset({"100g", "100ml"})  # 100 ml is taken as 100 g
# Open Food Facts allergen tags -> allergens.code
OFF_ALLERGENS: Final[Mapping[str, str]] = {
    "en:gluten": "GLUTEN",
    "en:milk": "MILK",
    "en:eggs": "EGG",
    "en:fish": "FISH",
    "en:crustaceans": "SHELLFISH",
    "en:molluscs": "SHELLFISH",
    "en:peanuts": "PEANUT",
    "en:nuts": "TREE_NUTS",
    "en:sesame-seeds": "SESAME",
    "en:soybeans": "SOY",
}
DRINK_CATEGORY: Final = "en:beverages"


class Criteria(StrEnum):
    FOOD = "FOOD"
    DRINK = "DRINK"


class Basis(StrEnum):
    PER_100 = "PER_100"
    PER_PORTION = "PER_PORTION"


# --- UK FSA front-of-pack (2016 guide, Tables 2-3): (per100 key, low <=, high >) ----------
FSA_THRESHOLDS: Final[Mapping[Criteria, Mapping[str, tuple[str, Decimal, Decimal]]]] = {
    Criteria.FOOD: {  # per 100 g
        "fat": ("fat_g", Decimal(3), Decimal("17.5")),
        "saturates": ("sat_fat_g", Decimal("1.5"), Decimal(5)),
        "sugars": ("sugars_g", Decimal(5), Decimal("22.5")),
        "salt": ("salt_g", Decimal("0.3"), Decimal("1.5")),
    },
    Criteria.DRINK: {  # per 100 ml
        "fat": ("fat_g", Decimal("1.5"), Decimal("8.75")),
        "saturates": ("sat_fat_g", Decimal("0.75"), Decimal("2.5")),
        "sugars": ("sugars_g", Decimal("2.5"), Decimal("11.25")),
        "salt": ("salt_g", Decimal("0.3"), Decimal("0.75")),
    },
}
# A serving above this size (g or ml) is also judged per portion (Step 3.1-3.2).
PORTION_TRIGGER: Final[Mapping[Criteria, Decimal]] = {
    Criteria.FOOD: Decimal(100),
    Criteria.DRINK: Decimal(150),
}
# Per-portion HIGH: amount per serving above this is HIGH whatever the per-100 value.
PORTION_HIGH: Final[Mapping[Criteria, Mapping[str, Decimal]]] = {
    Criteria.FOOD: {
        "fat": Decimal(21),
        "saturates": Decimal("6.0"),
        "sugars": Decimal(27),
        "salt": Decimal("1.8"),
    },
    Criteria.DRINK: {
        "fat": Decimal("10.5"),
        "saturates": Decimal("3.0"),
        "sugars": Decimal("13.5"),
        "salt": Decimal("0.9"),
    },
}
INSUFFICIENT_DATA: Final = "INSUFFICIENT_DATA"
CONDITION_WEIGHTS: Final[Mapping[str, Mapping[str, Decimal]]] = {
    "HYPERTENSION": {"salt": Decimal(2)},
    "DIABETES_T2": {"sugars": Decimal(2)},
    "HEART_DISEASE": {"saturates": Decimal(2), "salt": Decimal("1.5")},
}
GRADE_BOUNDS: Final = ((Decimal("0.2"), "A"), (Decimal("0.4"), "B"), (Decimal("0.6"), "C"))
# A grade never looks better than its worst relevant light (WHO 2015: sugars in
# fruit juice count as free sugars). The cap only ever lowers the score letter.
_WORSE: Final = {"A": 0, "B": 1, "C": 2, "D": 3}
HIGH_LIGHT: Final = "HIGH_LIGHT"
HIGH_CONDITION_NUTRIENT: Final = "HIGH_CONDITION_NUTRIENT"
MEDIUM_CONDITION_NUTRIENT: Final = "MEDIUM_CONDITION_NUTRIENT"
DRINK_SUGARS_MEDIUM: Final = "DRINK_SUGARS_MEDIUM"
MAX_REASONS: Final = 3
SCORE_PLACES: Final = 3
# ------------------------------------------------------------------------------------------


class ProductNotFoundError(LookupError):
    """Open Food Facts has no such product, or no usable nutrition for it."""


class InvalidBarcodeError(InputRejectedError):
    pass


class Light(StrEnum):
    LOW = "LOW"
    MEDIUM = "MEDIUM"
    HIGH = "HIGH"
    UNKNOWN = "UNKNOWN"


_POINTS: Final = {Light.LOW: 0, Light.MEDIUM: 1, Light.HIGH: 2}


@dataclass(frozen=True)
class Reason:
    code: str  # e.g. SALT_HIGH; the app turns it into Arabic or English text
    nutrient: str
    level: Light
    condition: str | None
    per100: Decimal
    basis: Basis = Basis.PER_100
    per_portion: Decimal | None = None


@dataclass(frozen=True)
class Evaluation:
    grade: str | None
    score: Decimal | None
    lights: Mapping[str, Light]
    reasons: tuple[Reason, ...]
    allergen_conflicts: tuple[str, ...]
    criteria: Criteria = Criteria.FOOD
    light_basis: Mapping[str, Basis] | None = None
    grade_reason: str | None = None
    grade_capped_by: str | None = None


@dataclass(frozen=True)
class ProductView:
    product: ProductCache
    evaluation: Evaluation


@dataclass(frozen=True)
class LabelInput:
    per100: Mapping[str, float | None]
    name: str | None = None
    brand: str | None = None
    serving_g: float | None = None
    is_drink: bool = False


def validate_barcode(barcode: str) -> str:
    """8 to 14 digits with a valid GS1 (EAN/UPC) mod-10 check digit."""
    if not (barcode.isascii() and barcode.isdigit() and 8 <= len(barcode) <= 14):
        raise InvalidBarcodeError("a barcode has 8 to 14 digits")
    body, check = barcode[:-1], int(barcode[-1])
    total = sum(int(d) * (3 if i % 2 == 0 else 1) for i, d in enumerate(reversed(body)))
    if (10 - total % 10) % 10 != check:
        raise InvalidBarcodeError(f"barcode {barcode} has a wrong check digit")
    return barcode


def _decimal(value: object) -> Decimal | None:
    if isinstance(value, bool) or not isinstance(value, int | float | str):
        return None
    try:
        number = Decimal(str(value))
    except ArithmeticError:
        return None
    return number if number.is_finite() and number >= 0 else None


def _converted(entry: Mapping[str, Any], unit: str, serving_g: Decimal | None) -> Decimal | None:
    """One OFF nutrient entry in our unit per 100 g, or None if unusable or an estimate."""
    if entry.get("source") == "estimate":
        return None
    value = _decimal(entry.get("value"))
    if value is None:
        return None
    per = entry.get("source_per", "100g")
    if per not in _PER_100:
        if per != "serving" or not serving_g:
            return None
        value = value * 100 / serving_g
    given = str(entry.get("unit", "")).strip()
    if unit == "kcal":
        if given == "kcal":
            return value
        return value / KJ_PER_KCAL if given.lower() == "kj" else None
    grams = _GRAMS_PER_UNIT.get(given)
    if grams is None:
        return None
    in_grams = value * grams
    return in_grams * 1000 if unit == "mg" else in_grams


def normalise_nutrition(product: Mapping[str, Any]) -> dict[str, float]:
    """v3.6 `nutrition.aggregated_set.nutrients` -> per100 (only the keys that are known)."""
    nutrition = product.get("nutrition")
    aggregated = nutrition.get("aggregated_set") if isinstance(nutrition, Mapping) else None
    nutrients = aggregated.get("nutrients") if isinstance(aggregated, Mapping) else None
    if not isinstance(nutrients, Mapping):
        return {}
    serving_g = _decimal(product.get("serving_quantity")) or None
    found: dict[str, Decimal] = {}
    for key, (off_name, unit) in PER100_FIELDS.items():
        entry = nutrients.get(off_name)
        if isinstance(entry, Mapping) and (value := _converted(entry, unit, serving_g)) is not None:
            found[key] = value
    if "energy_kcal" not in found:
        for off_name in ("energy-kj", "energy"):
            entry = nutrients.get(off_name)
            if isinstance(entry, Mapping):
                value = _converted({**entry, "unit": entry.get("unit", "kJ")}, "kcal", serving_g)
                if value is not None:
                    found["energy_kcal"] = value
                    break
    return complete_salt_sodium(found)


def complete_salt_sodium(per100: Mapping[str, Decimal]) -> dict[str, float]:
    """salt = sodium x 2.5 when only one of them is known; values rounded to 3 places."""
    values = dict(per100)
    if "salt_g" in values and "sodium_mg" not in values:
        values["sodium_mg"] = values["salt_g"] / SALT_PER_SODIUM * 1000
    elif "sodium_mg" in values and "salt_g" not in values:
        values["salt_g"] = values["sodium_mg"] / 1000 * SALT_PER_SODIUM
    return {key: float(round_half_up(value, PER100_PLACES)) for key, value in values.items()}


def has_usable_nutrition(per100: Mapping[str, float]) -> bool:
    keys = ("energy_kcal", *(key for key, _low, _high in FSA_THRESHOLDS[Criteria.FOOD].values()))
    return any(key in per100 for key in keys)


def _light(value: Decimal | None, low: Decimal, high: Decimal) -> Light:
    if value is None:
        return Light.UNKNOWN
    if value <= low:
        return Light.LOW
    return Light.HIGH if value > high else Light.MEDIUM


def _portion(serving_g: float | None, criteria: Criteria) -> Decimal | None:
    """The serving size when it is large enough for the per-portion criteria, else None."""
    if serving_g is None:
        return None
    serving = Decimal(str(serving_g))
    return serving if serving > PORTION_TRIGGER[criteria] else None


def evaluate_product(
    per100: Mapping[str, float | None],
    conditions: Iterable[str],
    avoided_allergens: Iterable[str],
    product_allergens: Iterable[str],
    *,
    is_drink: bool = False,
    serving_g: float | None = None,
) -> Evaluation:
    """Grade A-D from FSA traffic lights weighted by the user's conditions."""
    criteria = Criteria.DRINK if is_drink else Criteria.FOOD
    thresholds = FSA_THRESHOLDS[criteria]
    portion = _portion(serving_g, criteria)
    chosen = sorted(set(conditions))
    weights: dict[str, tuple[Decimal, str | None]] = {}
    for nutrient in thresholds:
        weight, because = Decimal(1), None
        for condition in chosen:
            stated = CONDITION_WEIGHTS.get(condition, {}).get(nutrient)
            if stated is not None and stated > weight:
                weight, because = stated, condition
        weights[nutrient] = (weight, because)
    lights: dict[str, Light] = {}
    bases: dict[str, Basis] = {}
    reasons: list[tuple[Decimal, Decimal, int, Reason]] = []
    earned = possible = Decimal(0)
    for order, (nutrient, (key, low, high)) in enumerate(thresholds.items()):
        raw = per100.get(key)
        value = None if raw is None else Decimal(str(raw))
        light, basis, per_portion = _light(value, low, high), Basis.PER_100, None
        if value is not None and portion is not None:
            per_portion = round_half_up(value * portion / 100, PER100_PLACES)
            if per_portion > PORTION_HIGH[criteria][nutrient]:
                light, basis = Light.HIGH, Basis.PER_PORTION
        lights[nutrient], bases[nutrient] = light, basis
        if light is Light.UNKNOWN:
            continue
        assert value is not None
        weight, because = weights[nutrient]
        points = Decimal(_POINTS[light])
        earned += weight * points
        possible += weight * 2
        code = f"{nutrient.upper()}_{light.value}"
        reason = Reason(code, nutrient, light, because, value, basis, per_portion)
        reasons.append((weight * points, weight, -order, reason))
    reasons.sort(key=lambda item: (item[0], item[1], item[2]), reverse=True)
    complete = all(light is not Light.UNKNOWN for light in lights.values())
    score = grade = capped_by = None
    if complete:
        score = round_half_up(earned / possible, SCORE_PLACES)
        grade = next((letter for bound, letter in GRADE_BOUNDS if score < bound), "D")
        grade, capped_by = _cap_grade(grade, lights, weights, criteria)
    conflicts = sorted(set(avoided_allergens) & set(product_allergens))
    return Evaluation(
        grade=grade,
        score=score,
        lights=lights,
        reasons=tuple(item[3] for item in reasons[:MAX_REASONS]),
        allergen_conflicts=tuple(conflicts),
        criteria=criteria,
        light_basis=bases,
        grade_reason=None if complete else INSUFFICIENT_DATA,
        grade_capped_by=capped_by,
    )


def _cap_grade(
    grade: str,
    lights: Mapping[str, Light],
    weights: Mapping[str, tuple[Decimal, str | None]],
    criteria: Criteria,
) -> tuple[str, str | None]:
    """The worse of the score letter and each light cap. The reason is the cap that bound."""
    caps: list[tuple[str, str]] = []
    any_high = any(light is Light.HIGH for light in lights.values())
    if any(light is Light.HIGH and weights[name][0] > 1 for name, light in lights.items()):
        caps.append(("D", HIGH_CONDITION_NUTRIENT))
    if any_high:
        caps.append(("C", HIGH_LIGHT))
    if any(light is Light.MEDIUM and weights[name][0] > 1 for name, light in lights.items()):
        caps.append(("B", MEDIUM_CONDITION_NUTRIENT))
    if criteria is Criteria.DRINK and lights.get("sugars") is Light.MEDIUM:
        caps.append(("B", DRINK_SUGARS_MEDIUM))
    capped_by = None
    for letter, reason in caps:
        if _WORSE[letter] > _WORSE[grade]:
            grade, capped_by = letter, reason
    return grade, capped_by


def _user_conditions(session: Session, user_id: int) -> list[str]:
    return list(
        session.scalars(
            select(HealthCondition.code)
            .join(
                UserHealthCondition,
                UserHealthCondition.condition_id == HealthCondition.condition_id,
            )
            .where(UserHealthCondition.user_id == user_id)
        ).all()
    )


def _user_allergens(session: Session, user_id: int) -> list[str]:
    return list(
        session.scalars(
            select(Allergen.code)
            .join(UserAllergenPref, UserAllergenPref.allergen_id == Allergen.allergen_id)
            .where(UserAllergenPref.user_id == user_id)
        ).all()
    )


def evaluate_for_user(session: Session, user_id: int, product: ProductCache) -> Evaluation:
    return evaluate_product(
        product.per100,
        _user_conditions(session, user_id),
        _user_allergens(session, user_id),
        product.allergens,
        is_drink=product.is_drink,
        serving_g=product.serving_g,
    )


def _label_row(session: Session, user_id: int, barcode: str) -> ProductCache | None:
    return session.execute(
        select(ProductCache).where(
            ProductCache.owner_user_id == user_id, ProductCache.barcode == barcode
        )
    ).scalar_one_or_none()


def _shared_row(session: Session, barcode: str) -> ProductCache | None:
    return session.execute(
        select(ProductCache).where(
            ProductCache.owner_user_id.is_(None), ProductCache.barcode == barcode
        )
    ).scalar_one_or_none()


def product_for_log(session: Session, user_id: int, barcode: str) -> ProductCache:
    """The row a dish log reads: the user's label scan, else the cached OFF product."""
    row = _label_row(session, user_id, barcode) or _shared_row(session, barcode)
    if row is None:
        raise ProductNotFoundError(f"product {barcode} is not cached; look it up first")
    return row


def _allergen_codes(tags: object) -> list[str]:
    if not isinstance(tags, list):
        return []
    return sorted({OFF_ALLERGENS[tag] for tag in tags if tag in OFF_ALLERGENS})


def _is_drink(categories: object) -> bool:
    return isinstance(categories, list) and DRINK_CATEGORY in categories


def _text(value: object) -> str | None:
    if not isinstance(value, str):
        return None
    stripped = value.strip()
    return stripped or None


def _nutriscore(value: object) -> str | None:
    text = _text(value)
    return text.upper() if text is not None and text.upper() in "ABCDE" and len(text) == 1 else None


def _store_off(
    session: Session, barcode: str, product: Mapping[str, Any], now: datetime
) -> ProductCache:
    per100 = normalise_nutrition(product)
    if not has_usable_nutrition(per100):
        raise ProductNotFoundError(f"product {barcode} has no usable nutrition values")
    serving = _decimal(product.get("serving_quantity"))
    values = {
        "barcode": barcode,
        "source": ProductSource.OPEN_FOOD_FACTS.value,
        "owner_user_id": None,
        "name": _text(product.get("product_name")),
        "name_ar": _text(product.get("product_name_ar")),
        "brand": _text(product.get("brands")),
        "image_url": _text(product.get("image_front_url")),
        "serving_g": float(serving) if serving else None,
        "per100": per100,
        "allergens": _allergen_codes(product.get("allergens_tags")),
        "nutriscore": _nutriscore(product.get("nutriscore_grade")),
        "is_drink": _is_drink(product.get("categories_tags")),
        "fetched_at": now,
    }
    statement = insert(ProductCache).values(**values)
    session.execute(
        statement.on_conflict_do_update(
            index_elements=[ProductCache.barcode],
            index_where=ProductCache.owner_user_id.is_(None),
            set_={key: statement.excluded[key] for key in values if key != "barcode"},
        )
    )
    row = _shared_row(session, barcode)
    assert row is not None
    session.refresh(row)
    return row


def lookup_product(
    session: Session,
    user_id: int,
    barcode: str,
    now: datetime,
    client: OffClient,
    cache_days: int,
) -> ProductView:
    """Label scan, fresh cache, or Open Food Facts; evaluated for this user."""
    require_aware(now, "now")
    validate_barcode(barcode)
    row = _label_row(session, user_id, barcode)
    if row is None:
        cached = _shared_row(session, barcode)
        if cached is not None and cached.fetched_at > now - timedelta(days=cache_days):
            row = cached
        else:
            row = _refresh(session, barcode, now, client, cached)
    return ProductView(row, evaluate_for_user(session, user_id, row))


def _refresh(
    session: Session,
    barcode: str,
    now: datetime,
    client: OffClient,
    stale: ProductCache | None,
) -> ProductCache:
    try:
        product = client.fetch(barcode)
    except (ProductLookupBusyError, ProductLookupUnavailableError):
        if stale is not None:
            return stale
        raise
    if product is None:
        raise ProductNotFoundError(f"Open Food Facts has no product {barcode}")
    return _store_off(session, barcode, product, now)


def save_label(
    session: Session, user_id: int, barcode: str, label: LabelInput, now: datetime
) -> ProductView:
    """Store the user's confirmed label values (one row per user and barcode)."""
    require_aware(now, "now")
    validate_barcode(barcode)
    known = {key: Decimal(str(v)) for key, v in label.per100.items() if v is not None}
    unknown_keys = set(known) - set(PER100_FIELDS)
    if unknown_keys:
        raise InputRejectedError(f"unknown per100 keys {sorted(unknown_keys)}")
    if "energy_kcal" not in known:
        raise InputRejectedError("a label needs energy_kcal per 100 g")
    per100 = complete_salt_sodium(known)
    shared = _shared_row(session, barcode)
    values = {
        "barcode": barcode,
        "source": ProductSource.LABEL_SCAN.value,
        "owner_user_id": user_id,
        "name": label.name or (shared.name if shared else None),
        "name_ar": shared.name_ar if shared else None,
        "brand": label.brand or (shared.brand if shared else None),
        "image_url": shared.image_url if shared else None,
        "serving_g": label.serving_g,
        "per100": per100,
        "allergens": shared.allergens if shared else [],
        "nutriscore": None,
        "is_drink": label.is_drink,
        "fetched_at": now,
    }
    statement = insert(ProductCache).values(**values)
    session.execute(
        statement.on_conflict_do_update(
            index_elements=[ProductCache.owner_user_id, ProductCache.barcode],
            set_={key: statement.excluded[key] for key in values if key != "barcode"},
        )
    )
    row = _label_row(session, user_id, barcode)
    assert row is not None
    session.refresh(row)
    return ProductView(row, evaluate_for_user(session, user_id, row))
