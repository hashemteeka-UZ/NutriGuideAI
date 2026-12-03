"""What may leave the server for Gemini (data minimisation; Gemini free-tier terms).

The only personal context ever sent: condition codes, the weight goal, today's remaining
kcal / sodium / carbohydrate rounded to coarse steps, and allergy names. Never a name, e-mail,
user id, birth date or age, raw blood-pressure or glucose values, weights, or photo metadata.
Every payload passes `assert_minimal` before the gateway sees it.
"""

from __future__ import annotations

from collections.abc import Mapping
from dataclasses import dataclass
from datetime import datetime
from decimal import Decimal
from typing import Any, Final

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.db.models import (
    Allergen,
    HealthCondition,
    UserAllergenPref,
    UserHealthCondition,
    UserProfile,
)
from app.services.adherence import daily_adherence, target_on
from app.services.condition_limits import (
    ConditionConflictError,
    apply_general_limits,
    resolve_condition_limits,
)
from app.services.consumption import local_date
from app.services.screening import ProfileNotFoundError

KCAL_STEP: Final = 50
SODIUM_STEP_MG: Final = 100
CARB_STEP_G: Final = 10

ALLOWED_CONTEXT_KEYS: Final = frozenset(
    {
        "conditions",
        "goal",
        "remaining_kcal",
        "remaining_sodium_mg",
        "remaining_carb_g",
        "allergies",
    }
)
# Keys that must never appear anywhere in a payload sent to Gemini.
FORBIDDEN_KEYS: Final = frozenset(
    {
        "user_id",
        "email",
        "name",
        "display_name",
        "birth_date",
        "age",
        "sex",
        "height_cm",
        "weight_kg",
        "systolic",
        "diastolic",
        "pulse",
        "glucose_mgdl",
        "timezone",
        "exif",
        "location",
        "phone",
    }
)


class PrivacyViolationError(RuntimeError):
    """A payload for Gemini contains a forbidden key (a programming error, never user input)."""


def _rounded(value: Decimal | None, step: int) -> int | None:
    if value is None:
        return None
    return int((value / step).to_integral_value()) * step


@dataclass(frozen=True)
class AiContext:
    conditions: tuple[str, ...]
    goal: str
    remaining_kcal: int | None
    remaining_sodium_mg: int | None
    remaining_carb_g: int | None
    allergies: tuple[str, ...]

    def to_prompt(self) -> dict[str, Any]:
        payload: dict[str, Any] = {
            "conditions": list(self.conditions),
            "goal": self.goal,
            "remaining_kcal": self.remaining_kcal,
            "remaining_sodium_mg": self.remaining_sodium_mg,
            "remaining_carb_g": self.remaining_carb_g,
            "allergies": list(self.allergies),
        }
        assert_minimal(payload)
        return payload


def assert_minimal(payload: object) -> None:
    """Walk dicts and lists; raise PrivacyViolationError on any forbidden key."""
    if isinstance(payload, Mapping):
        for key, value in payload.items():
            if str(key).lower() in FORBIDDEN_KEYS:
                raise PrivacyViolationError(f"forbidden key {key!r} in a Gemini payload")
            assert_minimal(value)
    elif isinstance(payload, list | tuple):
        for value in payload:
            assert_minimal(value)


def _conditions(session: Session, user_id: int) -> tuple[str, ...]:
    return tuple(
        session.execute(
            select(HealthCondition.code)
            .join(
                UserHealthCondition,
                UserHealthCondition.condition_id == HealthCondition.condition_id,
            )
            .where(UserHealthCondition.user_id == user_id)
            .order_by(HealthCondition.code)
        ).scalars()
    )


def _allergies(session: Session, user_id: int) -> tuple[str, ...]:
    return tuple(
        session.execute(
            select(Allergen.name_en)
            .join(UserAllergenPref, UserAllergenPref.allergen_id == Allergen.allergen_id)
            .where(UserAllergenPref.user_id == user_id)
            .order_by(Allergen.name_en)
        ).scalars()
    )


def build_context(session: Session, user_id: int, now: datetime) -> AiContext:
    """The minimal context of this user for today (user-local date)."""
    profile = session.get(UserProfile, user_id)
    if profile is None:
        raise ProfileNotFoundError(f"user {user_id} has no user_profiles row")
    today = local_date(session, user_id, now)
    day = daily_adherence(session, user_id, today)
    remaining_kcal = remaining_sodium = remaining_carb = None
    target = target_on(session, user_id, today, profile.timezone)
    if target is not None and day.target_kcal is not None:
        eaten_kcal = day.totals.get("energy_kcal")
        if eaten_kcal is not None:
            remaining_kcal = day.target_kcal - eaten_kcal
        eaten_carb = day.totals.get("carbohydrate")
        if eaten_carb is not None:
            remaining_carb = Decimal(str(target.target_carb_g)) - eaten_carb
        eaten_sodium = day.totals.get("sodium")
        try:
            limits = apply_general_limits(
                resolve_condition_limits(session, user_id, day.target_kcal)
            )
        except ConditionConflictError:
            limits = None
        sodium_limit = None if limits is None else limits.max_per_day.get("sodium")
        if sodium_limit is not None and eaten_sodium is not None:
            remaining_sodium = sodium_limit.value - eaten_sodium
    return AiContext(
        conditions=_conditions(session, user_id),
        goal=profile.goal_type,
        remaining_kcal=_rounded(remaining_kcal, KCAL_STEP),
        remaining_sodium_mg=_rounded(remaining_sodium, SODIUM_STEP_MG),
        remaining_carb_g=_rounded(remaining_carb, CARB_STEP_G),
        allergies=_allergies(session, user_id),
    )
