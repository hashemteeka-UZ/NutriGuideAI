"""One-day meal plans (Step F.1 greedy_v1 baseline, Step H cpsat_v1; §28.1-§28.6, §11.7).

create_day_plan uses the CP-SAT optimizer (cpsat_v1, with the #87 general limits) by default.
greedy_v1 is kept as the #88 baseline and is selected with planner="greedy".

build_day_plan writes nothing and is the greedy algorithm. create_day_plan screens the user,
resolves the condition limits and stores the plan with its frozen target_snapshot.

Hard rules (never relaxed): every Layer 1 rule at the item's multiplier, every resolved
max_per_day (with a lookahead over the main slots still to fill), LIMIT-tag servings, no meal
and no variant_group (#76) twice in one day. Soft rules (reported, not enforced): day energy
within ±10% of target_kcal and the resolved min_per_day values.

A LIMIT tag's weekly number is checked against this day's servings only; accounting across
the plans of one week is out of Step F.1 scope.
"""

from __future__ import annotations

from collections import Counter
from collections.abc import Iterable, Mapping, Sequence
from dataclasses import dataclass, field
from datetime import date, datetime, timedelta
from decimal import Decimal
from typing import Any, Final, Literal
from zoneinfo import ZoneInfo

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.db.models import MealPlan, MealPlanItem, Nutrient, UserProfile, UserTarget
from app.db.models.user import MealSlot
from app.services.common import round_half_up, to_decimal
from app.services.condition_limits import (
    ENERGY_NUTRIENT,
    ResolvedLimits,
    apply_general_limits,
    resolve_condition_limits,
)
from app.services.meal_filter import (
    MealEvaluation,
    MealFacts,
    UserPreferences,
    evaluate_meal,
    load_meal_facts,
    load_user_preferences,
    per_meal_violations,
)
from app.services.meal_nutrition import COMPUTATION_VERSION
from app.services.screening import ProfileNotFoundError, screen_user
from app.services.tag_rules import BEVERAGE_TAG, TAG_RULES_VERSION
from app.services.targets import KCAL_PER_G_PROTEIN, UserNotEligibleError, fiber_target_g

PLANNER_VERSION: Final = "greedy_v1"
GENERATED_BY: Final = "greedy"
PlannerName = Literal["greedy", "cpsat"]
DEFAULT_PLANNER: Final[PlannerName] = "cpsat"
PROTEIN_NUTRIENT: Final = "protein"

# --- Step F.1 planner decision, to be recorded in the next doc version -------------------------
MAIN_SLOTS: Final = (MealSlot.BREAKFAST, MealSlot.LUNCH, MealSlot.DINNER)
SLOT_ENERGY_SHARE: Final[Mapping[str, Decimal]] = {
    MealSlot.BREAKFAST: Decimal("0.25"),
    MealSlot.LUNCH: Decimal("0.35"),
    MealSlot.DINNER: Decimal("0.25"),
}
SNACK_ENERGY_SHARE: Final = Decimal("0.15")
MULTIPLIERS: Final = (Decimal("0.5"), Decimal("1.0"), Decimal("1.5"), Decimal("2.0"))  # §11.8
LOOKAHEAD_MULTIPLIER: Final = Decimal("0.5")
MAX_SNACKS: Final = 2
SNACKS_WHILE_BELOW: Final = Decimal("0.90")  # of target_kcal
DAY_KCAL_CEILING: Final = Decimal("1.10")  # of target_kcal, for snacks
KCAL_TOLERANCE: Final = Decimal("0.10")  # kcal_within_10pct (§28.4, §30.5)
# §28.6 reason-code thresholds.
FITS_KCAL_TOLERANCE: Final = Decimal("0.15")  # of the item's slot target
HIGH_PROTEIN_ENERGY_SHARE: Final = Decimal("0.20")
LOW_SODIUM_MG_PER_100G: Final = Decimal(120)  # UK FSA "low" (foods and drinks; salt <= 0.3 g)
LOW_SUGAR_G_PER_100G: Final = Decimal(5)  # UK FSA "low", foods per 100 g
LOW_SATURATED_FAT_G_PER_100G: Final = Decimal("1.5")  # UK FSA "low", foods per 100 g
# UK FSA drinks "low" per 100 ml (Guide to creating a front of pack nutrition label, 2016).
# 100 ml ≈ 100 g assumed for water- and milk-based drinks (Decision #97). LOW_SODIUM stays 120 mg.
BEVERAGE_LOW_SUGAR_G_PER_100G: Final = Decimal("2.5")
BEVERAGE_LOW_SATURATED_FAT_G_PER_100G: Final = Decimal("0.75")
HIGH_FIBER_G_PER_100G: Final = Decimal(6)  # EU "high fibre" claim
# ---------------------------------------------------------------------------------------------


@dataclass(frozen=True)
class SlotTemplate:
    """Which main slots a day has and each slot's share of the day's energy (v2).

    Ramadan reuses the stored slot codes: suhoor is kept as BREAKFAST and iftar as DINNER,
    so meal suitability by slot, the database CHECKs and the app need no new codes; the app
    shows the Ramadan names. The day total and every nutrient limit are unchanged.
    """

    code: str
    main_slots: tuple[MealSlot, ...]
    shares: Mapping[str, Decimal]
    snack_share: Decimal
    max_snacks: int

    def slot_kcal(self, slot: str, target_kcal: Decimal, snack_count: int) -> Decimal:
        """Energy target of one item: its slot share, or the snack share split over snacks."""
        if slot == MealSlot.SNACK:
            return self.snack_share * target_kcal / snack_count if snack_count else Decimal(0)
        return self.shares[slot] * target_kcal


REGULAR_TEMPLATE: Final = SlotTemplate(
    "REGULAR", MAIN_SLOTS, SLOT_ENERGY_SHARE, SNACK_ENERGY_SHARE, MAX_SNACKS
)
# Ramadan (v2): suhoor 40 %, iftar 45 %, one optional snack between them 15 %.
RAMADAN_TEMPLATE: Final = SlotTemplate(
    "RAMADAN",
    (MealSlot.BREAKFAST, MealSlot.DINNER),
    {MealSlot.BREAKFAST: Decimal("0.40"), MealSlot.DINNER: Decimal("0.45")},
    Decimal("0.15"),
    1,
)
SLOT_TEMPLATES: Final = {t.code: t for t in (REGULAR_TEMPLATE, RAMADAN_TEMPLATE)}


def slot_template(ramadan_mode: bool) -> SlotTemplate:
    return RAMADAN_TEMPLATE if ramadan_mode else REGULAR_TEMPLATE


def plan_slot_template(snapshot: Mapping[str, Any] | None) -> SlotTemplate:
    """The template a stored plan was built with; plans from before v2 are REGULAR."""
    code = (snapshot or {}).get("slot_template")
    return SLOT_TEMPLATES.get(str(code), REGULAR_TEMPLATE)


FITS_KCAL_TARGET: Final = "FITS_KCAL_TARGET"
HIGH_PROTEIN: Final = "HIGH_PROTEIN"
LOW_SODIUM: Final = "LOW_SODIUM"
LOW_SUGAR: Final = "LOW_SUGAR"
LOW_SATURATED_FAT: Final = "LOW_SATURATED_FAT"
HIGH_FIBER: Final = "HIGH_FIBER"
SUITS_CONDITION_PREFIX: Final = "SUITS_CONDITION_"
MATCHES_LIKED_INGREDIENT: Final = "MATCHES_LIKED_INGREDIENT"
# #294: the learned model expects this user to accept the meal (cpsat_v2_learned only).
LEARNED_PREFERENCE: Final = "LEARNED_PREFERENCE"
PER_100G_REASONS: Final = (
    (LOW_SODIUM, "sodium", LOW_SODIUM_MG_PER_100G, False),
    (LOW_SUGAR, "sugars", LOW_SUGAR_G_PER_100G, False),
    (LOW_SATURATED_FAT, "saturated_fat", LOW_SATURATED_FAT_G_PER_100G, False),
    (HIGH_FIBER, "fiber", HIGH_FIBER_G_PER_100G, True),
)
# Drinks: LOW_SUGAR and LOW_SATURATED_FAT use the FSA per-100 ml "low" figures; LOW_SODIUM stays.
BEVERAGE_PER_100G_REASONS: Final = (
    (LOW_SODIUM, "sodium", LOW_SODIUM_MG_PER_100G, False),
    (LOW_SUGAR, "sugars", BEVERAGE_LOW_SUGAR_G_PER_100G, False),
    (LOW_SATURATED_FAT, "saturated_fat", BEVERAGE_LOW_SATURATED_FAT_G_PER_100G, False),
    (HIGH_FIBER, "fiber", HIGH_FIBER_G_PER_100G, True),
)

# Planner rules, as counted in NoFeasiblePlanError.reasons (Layer 1 codes are counted as is).
MEAL_ALREADY_USED: Final = "MEAL_ALREADY_USED"
VARIANT_GROUP_USED: Final = "VARIANT_GROUP_USED"
MAX_PER_DAY: Final = "MAX_PER_DAY"
LOOKAHEAD_MAX_PER_DAY: Final = "LOOKAHEAD_MAX_PER_DAY"
LIMIT_TAG: Final = "LIMIT_TAG"
DAY_KCAL_ABOVE_CEILING: Final = "DAY_KCAL_ABOVE_CEILING"


class PlanError(Exception):
    pass


class PlannerTimeoutError(PlanError):
    """The last solver pass ended without an accepted status."""


class MissingTargetError(PlanError, LookupError):
    pass


class NoFeasiblePlanError(PlanError):
    """A main slot has no valid (meal, multiplier) pair; no limit is relaxed, no slot dropped.

    reasons counts, per rule, the candidate pairs it removed; a pair failing several rules is
    counted under each of them.
    """

    def __init__(self, slot: str, reasons: Mapping[str, int], candidates: int) -> None:
        self.slot = str(slot)
        self.reasons = dict(sorted(reasons.items()))
        self.candidates = candidates
        summary = ", ".join(f"{rule} {count}" for rule, count in self.reasons.items())
        super().__init__(
            f"no valid (meal, multiplier) pair for {self.slot}: {candidates} candidate pairs, "
            f"removed by {summary}"
        )


@dataclass(frozen=True)
class PlanTarget:
    formula_version: str
    kcal: Decimal
    protein_g: Decimal
    carb_g: Decimal
    fat_g: Decimal
    fiber_g: Decimal

    @classmethod
    def from_user_target(cls, target: UserTarget) -> PlanTarget:
        kcal = to_decimal(target.target_kcal)
        return cls(
            formula_version=target.formula_version,
            kcal=kcal,
            protein_g=to_decimal(target.target_protein_g),
            carb_g=to_decimal(target.target_carb_g),
            fat_g=to_decimal(target.target_fat_g),
            fiber_g=Decimal(fiber_target_g(kcal)),
        )

    def to_snapshot(self) -> dict[str, str]:
        return {
            "kcal": str(self.kcal),
            "protein_g": str(self.protein_g),
            "carb_g": str(self.carb_g),
            "fat_g": str(self.fat_g),
            "fiber_g": str(self.fiber_g),
        }


@dataclass(frozen=True)
class PlanItem:
    slot: str
    meal_id: int
    ref_external: str | None
    name: str
    multiplier: Decimal
    nutrients: Mapping[str, Decimal]
    reason_codes: tuple[str, ...]


@dataclass(frozen=True)
class UnmetMinimum:
    nutrient: str
    minimum: Decimal
    total: Decimal | None
    gap: Decimal | None


@dataclass(frozen=True)
class DayPlan:
    plan_date: date
    target: PlanTarget
    items: tuple[PlanItem, ...]
    totals: Mapping[str, Decimal | None]
    kcal_within_10pct: bool
    unmet_minimums: tuple[UnmetMinimum, ...]
    planner_version: str = PLANNER_VERSION


@dataclass(frozen=True)
class _Pair:
    meal: MealFacts
    multiplier: Decimal

    @property
    def kcal(self) -> Decimal:
        return self.meal.per_serving[ENERGY_NUTRIENT] * self.multiplier

    @property
    def protein(self) -> Decimal:
        return self.meal.per_serving[PROTEIN_NUTRIENT] * self.multiplier


@dataclass
class _Day:
    chosen: list[tuple[str, _Pair]] = field(default_factory=list)

    def total(self, nutrient: str) -> Decimal | None:
        total = Decimal(0)
        for _slot, pair in self.chosen:
            amount = pair.meal.amount(nutrient, pair.multiplier)
            if amount is None:
                return None
            total += amount
        return total

    @property
    def kcal(self) -> Decimal:
        return sum((pair.kcal for _slot, pair in self.chosen), Decimal(0))

    def uses(self, meal: MealFacts) -> tuple[bool, bool]:
        """(meal already used, its variant_group already used)."""
        used_meals = {pair.meal.meal_id for _slot, pair in self.chosen}
        groups = {pair.meal.variant_group for _slot, pair in self.chosen} - {None}
        return meal.meal_id in used_meals, meal.variant_group in groups

    def tag_servings(self, tag: str) -> Decimal:
        return sum(
            (pair.multiplier for _slot, pair in self.chosen if tag in pair.meal.tags), Decimal(0)
        )

    @property
    def snack_count(self) -> int:
        return sum(1 for slot, _pair in self.chosen if slot == MealSlot.SNACK)


Evaluations = Mapping[tuple[str, Decimal], Mapping[int, MealEvaluation]]


def _minimum_additions(
    meals: Iterable[MealFacts],
    evaluations: Mapping[int, MealEvaluation],
    limits: ResolvedLimits,
) -> dict[str, Decimal]:
    """Smallest amount, per max_per_day nutrient, that any eligible meal adds at 0.5 servings."""
    smallest: dict[str, Decimal] = {}
    for meal in meals:
        if not evaluations[meal.meal_id].eligible:
            continue
        for nutrient in limits.max_per_day:
            amount = meal.amount(nutrient, LOOKAHEAD_MULTIPLIER)
            if amount is not None and (nutrient not in smallest or amount < smallest[nutrient]):
                smallest[nutrient] = amount
    return smallest


def _rejections(
    pair: _Pair,
    evaluation: MealEvaluation,
    day: _Day,
    limits: ResolvedLimits,
    reserve: Mapping[str, Decimal],
    kcal_ceiling: Decimal | None,
) -> list[str]:
    rules = list(evaluation.exclusion_codes)
    meal_used, group_used = day.uses(pair.meal)
    if meal_used:
        rules.append(MEAL_ALREADY_USED)
    if group_used:
        rules.append(VARIANT_GROUP_USED)
    for nutrient, limit in limits.max_per_day.items():
        amount = pair.meal.amount(nutrient, pair.multiplier)
        running = day.total(nutrient)
        if amount is None or running is None or running + amount > limit.value:
            rules.append(f"{MAX_PER_DAY}:{nutrient}")
        elif running + amount + reserve.get(nutrient, Decimal(0)) > limit.value:
            rules.append(f"{LOOKAHEAD_MAX_PER_DAY}:{nutrient}")
    for tag, weekly in limits.limit_tags.items():
        if (
            weekly is not None
            and tag in pair.meal.tags
            and day.tag_servings(tag) + pair.multiplier > weekly
        ):
            rules.append(f"{LIMIT_TAG}:{tag}")
    if kcal_ceiling is not None and (
        ENERGY_NUTRIENT not in pair.meal.per_serving or day.kcal + pair.kcal > kcal_ceiling
    ):
        rules.append(DAY_KCAL_ABOVE_CEILING)
    return rules


def placement_rejections(
    meal: MealFacts,
    multiplier: Decimal,
    evaluation: MealEvaluation,
    day_items: Sequence[tuple[str, MealFacts, Decimal]],
    limits: ResolvedLimits,
) -> list[str]:
    """Rules `meal` breaks when added to a day holding `day_items` (slot, meal, multiplier).

    The same hard rules as plan_day (Layer 1 codes of `evaluation`, repeated meal or
    variant_group, max_per_day, LIMIT-tag servings) without the lookahead or the snack ceiling,
    which only apply while a day is being built.
    """
    day = _Day([(slot, _Pair(m, mult)) for slot, m, mult in day_items])
    return _rejections(_Pair(meal, multiplier), evaluation, day, limits, {}, None)


def slot_target_kcal(
    slot: str,
    target_kcal: Decimal,
    snack_count: int,
    template: SlotTemplate = REGULAR_TEMPLATE,
) -> Decimal:
    """Energy target of one item: its slot share, or the snack share split over the snacks."""
    return template.slot_kcal(slot, target_kcal, snack_count)


def _valid_pairs(
    meals: Sequence[MealFacts],
    evaluations: Evaluations,
    slot: str,
    day: _Day,
    limits: ResolvedLimits,
    reserve: Mapping[str, Decimal],
    kcal_ceiling: Decimal | None = None,
) -> tuple[list[_Pair], Counter[str], int]:
    valid: list[_Pair] = []
    removed: Counter[str] = Counter()
    candidates = 0
    for meal in meals:
        for multiplier in MULTIPLIERS:
            candidates += 1
            pair = _Pair(meal, multiplier)
            rules = _rejections(
                pair,
                evaluations[(slot, multiplier)][meal.meal_id],
                day,
                limits,
                reserve,
                kcal_ceiling,
            )
            if rules:
                removed.update(set(rules))
            else:
                valid.append(pair)
    return valid, removed, candidates


def per_100g_reason_rules(
    tag_codes: Iterable[str],
) -> tuple[tuple[str, str, Decimal, bool], ...]:
    """§28.6 per-100 g reason codes: drink thresholds for a `beverage` meal, else foods."""
    if BEVERAGE_TAG in tag_codes:
        return BEVERAGE_PER_100G_REASONS
    return PER_100G_REASONS


def reason_codes(
    meal: MealFacts,
    multiplier: Decimal,
    slot_target_kcal: Decimal,
    limits: ResolvedLimits,
    preferences: UserPreferences,
) -> tuple[str, ...]:
    """§28.6 explanation codes, deterministic, sorted. NEW_FOR_VARIETY needs history (not F.1)."""
    codes: set[str] = set()
    kcal = meal.per_serving[ENERGY_NUTRIENT] * multiplier
    if abs(kcal - slot_target_kcal) <= FITS_KCAL_TOLERANCE * slot_target_kcal:
        codes.add(FITS_KCAL_TARGET)
    protein = meal.per_serving.get(PROTEIN_NUTRIENT)
    serving_kcal = meal.per_serving[ENERGY_NUTRIENT]
    if (
        protein is not None
        and serving_kcal > 0
        and protein * KCAL_PER_G_PROTEIN >= HIGH_PROTEIN_ENERGY_SHARE * serving_kcal
    ):
        codes.add(HIGH_PROTEIN)
    for code, nutrient, threshold, at_least in per_100g_reason_rules(meal.tags):
        amount = meal.per_100g.get(nutrient)
        if amount is not None and (amount >= threshold if at_least else amount <= threshold):
            codes.add(code)
    for condition in limits.conditions:
        absolute, percent = limits.condition_max_per_meal(condition)
        if not per_meal_violations(meal, multiplier, absolute, percent) and not (
            meal.tags & limits.condition_tags(condition)
        ):
            codes.add(f"{SUITS_CONDITION_PREFIX}{condition}")
    if meal.ingredient_ids & preferences.liked_ingredient_ids:
        codes.add(MATCHES_LIKED_INGREDIENT)
    return tuple(sorted(codes))


def plan_day(
    meals: Sequence[MealFacts],
    preferences: UserPreferences,
    limits: ResolvedLimits,
    target: PlanTarget,
    plan_date: date,
    nutrient_codes: Sequence[str],
    template: SlotTemplate = REGULAR_TEMPLATE,
) -> DayPlan:
    """The greedy_v1 algorithm on already-loaded data (pure)."""
    meals = sorted(meals, key=lambda meal: meal.sort_key)
    evaluations: dict[tuple[str, Decimal], dict[int, MealEvaluation]] = {
        (slot, multiplier): {
            meal.meal_id: evaluate_meal(meal, preferences, slot, limits, multiplier)
            for meal in meals
        }
        for slot in MealSlot
        for multiplier in MULTIPLIERS
    }
    smallest = {
        slot: _minimum_additions(meals, evaluations[(slot, LOOKAHEAD_MULTIPLIER)], limits)
        for slot in template.main_slots
    }
    day = _Day()

    for index, slot in enumerate(template.main_slots):
        later = template.main_slots[index + 1 :]
        reserve = {
            nutrient: sum((smallest[s].get(nutrient, Decimal(0)) for s in later), Decimal(0))
            for nutrient in limits.max_per_day
        }
        valid, removed, candidates = _valid_pairs(meals, evaluations, slot, day, limits, reserve)
        if not valid:
            raise NoFeasiblePlanError(slot, removed, candidates)
        slot_kcal = template.shares[slot] * target.kcal
        slot_protein = template.shares[slot] * target.protein_g
        best = min(
            valid,
            key=lambda p: (
                abs(p.kcal - slot_kcal),
                abs(p.protein - slot_protein),
                p.meal.sort_key,
                p.multiplier,
            ),
        )
        day.chosen.append((slot, best))

    ceiling = DAY_KCAL_CEILING * target.kcal
    while day.snack_count < template.max_snacks and day.kcal < SNACKS_WHILE_BELOW * target.kcal:
        valid, _removed, _candidates = _valid_pairs(
            meals, evaluations, MealSlot.SNACK, day, limits, {}, ceiling
        )
        if not valid:
            break
        gap = target.kcal - day.kcal
        best = min(valid, key=lambda p: (abs(gap - p.kcal), p.meal.sort_key, p.multiplier))
        day.chosen.append((MealSlot.SNACK, best))

    items = tuple(
        PlanItem(
            slot=str(slot),
            meal_id=pair.meal.meal_id,
            ref_external=pair.meal.ref_external,
            name=pair.meal.name,
            multiplier=pair.multiplier,
            nutrients={
                code: amount
                for code in nutrient_codes
                if (amount := pair.meal.amount(code, pair.multiplier)) is not None
            },
            reason_codes=reason_codes(
                pair.meal,
                pair.multiplier,
                slot_target_kcal(slot, target.kcal, day.snack_count, template),
                limits,
                preferences,
            ),
        )
        for slot, pair in day.chosen
    )
    totals = {code: day.total(code) for code in nutrient_codes}
    return DayPlan(
        plan_date=plan_date,
        target=target,
        items=items,
        totals=totals,
        kcal_within_10pct=abs(day.kcal - target.kcal) <= KCAL_TOLERANCE * target.kcal,
        unmet_minimums=unmet_minimums(totals, limits),
    )


def unmet_minimums(
    totals: Mapping[str, Decimal | None], limits: ResolvedLimits
) -> tuple[UnmetMinimum, ...]:
    """Resolved min_per_day values the day totals do not reach (a missing total is unmet)."""
    unmet = []
    for nutrient, minimum in limits.min_per_day.items():
        total = totals.get(nutrient)
        if total is None or total < minimum.value:
            unmet.append(
                UnmetMinimum(
                    nutrient=nutrient,
                    minimum=minimum.value,
                    total=total,
                    gap=None if total is None else minimum.value - total,
                )
            )
    return tuple(unmet)


def build_day_plan(
    session: Session,
    user_id: int,
    limits: ResolvedLimits,
    target: PlanTarget,
    plan_date: date,
    template: SlotTemplate = REGULAR_TEMPLATE,
) -> DayPlan:
    """One deterministic day for the user (no writes); raises NoFeasiblePlanError."""
    nutrient_codes = tuple(
        session.execute(select(Nutrient.code).order_by(Nutrient.nutrient_id)).scalars()
    )
    return plan_day(
        load_meal_facts(session),
        load_user_preferences(session, user_id),
        limits,
        target,
        plan_date,
        nutrient_codes,
        template,
    )


def target_snapshot(
    target: PlanTarget,
    limits: ResolvedLimits,
    planner_version: str = PLANNER_VERSION,
    solver: Mapping[str, Any] | None = None,
    template: SlotTemplate = REGULAR_TEMPLATE,
) -> dict[str, Any]:
    """meal_plans.target_snapshot: immutable copy of what the plan was built against (§11.7)."""
    snapshot: dict[str, Any] = {
        "formula_version": target.formula_version,
        "target": target.to_snapshot(),
        "limits": limits.to_snapshot(),
        "tag_rules_version": TAG_RULES_VERSION,
        "planner_version": planner_version,
        "computation_version": COMPUTATION_VERSION,
    }
    if solver is not None:
        snapshot["solver"] = dict(solver)
    if template is not REGULAR_TEMPLATE:
        # Absent means REGULAR, so plans from before v2 read the same (plan_slot_template).
        snapshot["slot_template"] = template.code
    return snapshot


def _previous_meal_ids(session: Session, user_id: int, plan_date: date) -> frozenset[int]:
    """Meal ids of the current plan on the previous calendar day (#72), or none."""
    plan_id = current_plan_id(session, user_id, plan_date - timedelta(days=1))
    if plan_id is None:
        return frozenset()
    return frozenset(
        session.scalars(select(MealPlanItem.meal_id).where(MealPlanItem.plan_id == plan_id))
    )


def create_day_plan(
    session: Session,
    user_id: int,
    plan_date: date,
    now: datetime,
    planner: PlannerName = DEFAULT_PLANNER,
) -> MealPlan:
    """Generate and store a one-day plan; older plans of the same day are never touched (#72).

    Screening uses the user's local date of `now`. created_at = now, so the newest plan
    covering a day is the current one. The default is cpsat_v1, which applies the #87 general
    limits and excludes the previous day's meals. ``planner="greedy"`` selects the baseline.
    """
    if now.tzinfo is None:
        raise ValueError("now must be timezone-aware")
    profile = session.get(UserProfile, user_id)
    if profile is None:
        raise ProfileNotFoundError(f"user {user_id} has no user_profiles row")
    screening = screen_user(session, user_id, now.astimezone(ZoneInfo(profile.timezone)).date())
    if not screening.eligible:
        raise UserNotEligibleError(user_id, screening.reasons)
    current = session.execute(
        select(UserTarget).where(UserTarget.user_id == user_id, UserTarget.valid_to.is_(None))
    ).scalar_one_or_none()
    if current is None:
        raise MissingTargetError(f"user {user_id} has no current user_targets row")
    target = PlanTarget.from_user_target(current)
    limits = resolve_condition_limits(session, user_id, target.kcal)
    template = slot_template(profile.ramadan_mode)
    if planner == "greedy":
        day_items = build_day_plan(session, user_id, limits, target, plan_date, template).items
        generated_by = GENERATED_BY
        algorithm_version = PLANNER_VERSION
        snapshot = target_snapshot(target, limits, template=template)
    else:
        # optimizer imports this module, so a module-level import would cycle.
        from app.ml.planning import learned_inputs_or_none
        from app.services.optimizer import GENERATED_BY as CPSAT_GENERATED_BY
        from app.services.optimizer import build_optimized_day_plan

        limits = apply_general_limits(limits)
        excluded = _previous_meal_ids(session, user_id, plan_date)
        learned, ml_block = learned_inputs_or_none(session, user_id, plan_date, limits)
        optimized = build_optimized_day_plan(
            session, user_id, limits, target, plan_date, excluded, learned, template
        )
        day_items = optimized.plan.items
        generated_by = CPSAT_GENERATED_BY
        algorithm_version = optimized.plan.planner_version
        snapshot = target_snapshot(
            target,
            limits,
            algorithm_version,
            {
                "solver_status": optimized.solver_status,
                "kcal_relaxed": optimized.kcal_relaxed,
                "objective": optimized.objective,
                "excluded_meal_ids": sorted(excluded),
                "solve_seconds": float(round_half_up(Decimal(str(optimized.solve_seconds)), 3)),
                "candidate_meals": optimized.candidate_meals,
                "slot_band_pass": optimized.slot_band_pass,
            },
            template,
        )
        snapshot.update(ml_block)

    plan = MealPlan(
        user_id=user_id,
        date_from=plan_date,
        date_to=plan_date,
        generated_by=generated_by,
        algorithm_version=algorithm_version,
        target_id=current.target_id,
        target_snapshot=snapshot,
        created_at=now,
        updated_at=now,
    )
    session.add(plan)
    session.flush()
    session.add_all(
        MealPlanItem(
            plan_id=plan.plan_id,
            day_index=0,
            slot=item.slot,
            meal_id=item.meal_id,
            servings_multiplier=float(item.multiplier),
            was_swapped=False,
            reason_codes=list(item.reason_codes),
            created_at=now,
            updated_at=now,
        )
        for item in day_items
    )
    session.flush()
    return plan


def current_plan_id(session: Session, user_id: int, day: date) -> int | None:
    """§11.7 current-plan rule (#72): the newest plan (created_at) whose dates cover `day`."""
    return session.execute(
        select(MealPlan.plan_id)
        .where(MealPlan.user_id == user_id, MealPlan.date_from <= day, MealPlan.date_to >= day)
        .order_by(MealPlan.created_at.desc(), MealPlan.plan_id.desc())
        .limit(1)
    ).scalar_one_or_none()
