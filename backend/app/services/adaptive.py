"""v2 adaptive calories: estimate real maintenance energy from logged intake and weight.

Energy balance over a window: TDEE_est = mean logged intake - (weight change x 7700) / days.
The 7700 kcal/kg rule is a static approximation; it ignores the adaptive fall in energy
expenditure during weight change (Hall et al., Lancet 2011), so the result is only used as
a capped, user-approved correction and the window is short (at most 28 days).

The weight change is the least-squares slope of the raw weights times the window length.
The exponential moving average (alpha 0.1, carried forward on days without a weight) is the
trend line shown to the user; it is not used for the slope because it lags a steady change
by about (1 - alpha) / alpha = 9 days and would shrink the estimate.

Nothing changes on its own: accept_suggestion creates a new target only when the user taps
accept, and the server recomputes the suggestion instead of trusting the client.
"""

from __future__ import annotations

from collections.abc import Mapping
from dataclasses import dataclass
from datetime import date, datetime, timedelta
from decimal import Decimal
from enum import StrEnum
from typing import Final
from zoneinfo import ZoneInfo

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.db.models import ConsumptionLog, UserProfile, UserTarget
from app.db.models.user import TargetReason
from app.services.common import round_half_up, to_decimal
from app.services.condition_limits import ENERGY_NUTRIENT
from app.services.consumption import SNAPSHOT_NUTRIENTS_KEY
from app.services.planner import MissingTargetError
from app.services.screening import ProfileNotFoundError
from app.services.targets import (
    KCAL_PER_KG_BODY_WEIGHT,
    create_user_target,
    preview_targets,
)
from app.services.weight import weights_between

# --- adaptive_v1 constants (engineering defaults, reviewed with the team) -----------------
TREND_ALPHA: Final = Decimal("0.1")
WINDOW_DAYS: Final = 28
MIN_WINDOW_DAYS: Final = 14
MIN_LOGGED_FRACTION: Final = Decimal("0.70")
MIN_WEIGHTS: Final = 3
SUGGEST_THRESHOLD_KCAL: Final = 100
MAX_STEP_KCAL: Final = 150  # per accepted suggestion, and one acceptance per week
COOLDOWN_DAYS: Final = 7
MAX_ABS_OFFSET_KCAL: Final = 500  # same bound as ck_user_targets_adaptive_offset_range
# FAO/WHO/UNU 2004: sustainable physical activity levels lie between 1.40 and 2.40 x BMR.
# An estimate below BMR or above 2.40 x BMR points to incomplete logging, not metabolism.
MAX_PLAUSIBLE_PAL: Final = Decimal("2.40")
KCAL_PLACES: Final = 0
KG_PLACES: Final = 2
# -----------------------------------------------------------------------------------------


class AdaptiveStatus(StrEnum):
    INSUFFICIENT_DATA = "INSUFFICIENT_DATA"
    UNRELIABLE = "UNRELIABLE"
    NO_CHANGE = "NO_CHANGE"
    COOLDOWN = "COOLDOWN"
    AT_LIMIT = "AT_LIMIT"
    SUGGEST = "SUGGEST"


class NoAdaptiveSuggestionError(Exception):
    """accept was called while the current status is not SUGGEST."""


@dataclass(frozen=True)
class TrendPoint:
    day: date
    weight_kg: Decimal | None
    trend_kg: Decimal


@dataclass(frozen=True)
class Estimate:
    window_days: int
    logged_days: int
    weights: int
    mean_intake_kcal: Decimal | None
    weight_change_kg: Decimal | None
    tdee_kcal: Decimal | None


@dataclass(frozen=True)
class AdaptiveSuggestion:
    status: AdaptiveStatus
    date_from: date
    date_to: date
    window_days: int
    logged_days: int
    weights: int
    trend: tuple[TrendPoint, ...]
    mean_intake_kcal: int | None
    weight_change_kg: Decimal | None
    estimated_tdee_kcal: int | None
    current_tdee_kcal: int
    current_target_kcal: int
    proposed_target_kcal: int | None
    change_kcal: int | None
    current_offset_kcal: int
    proposed_offset_kcal: int | None
    next_possible_on: date | None


def trend_series(
    weights: Mapping[date, Decimal], date_from: date, date_to: date
) -> list[TrendPoint]:
    """EMA of daily weights from the first weight on; a day without a weight keeps the trend."""
    points: list[TrendPoint] = []
    trend: Decimal | None = None
    day = date_from
    while day <= date_to:
        weight = weights.get(day)
        if trend is None:
            trend = weight
        elif weight is not None:
            trend = trend + TREND_ALPHA * (weight - trend)
        if trend is not None:
            points.append(TrendPoint(day, weight, trend))
        day += timedelta(days=1)
    return points


def least_squares_change(weights: Mapping[date, Decimal], date_from: date, days: int) -> Decimal:
    """Slope of weight on day index, times `days` (the window length in day steps)."""
    xs = [Decimal((day - date_from).days) for day in weights]
    ys = list(weights.values())
    count = Decimal(len(xs))
    mean_x = sum(xs, Decimal(0)) / count
    mean_y = sum(ys, Decimal(0)) / count
    sxx = sum(((x - mean_x) ** 2 for x in xs), Decimal(0))
    if sxx == 0:
        return Decimal(0)
    sxy = sum(((x - mean_x) * (y - mean_y) for x, y in zip(xs, ys, strict=True)), Decimal(0))
    return sxy / sxx * days


def estimate_tdee(
    intake: Mapping[date, Decimal | None],
    weights: Mapping[date, Decimal],
    date_from: date,
    date_to: date,
) -> Estimate:
    """Pure energy-balance estimate over [date_from, date_to]; tdee None when data is short.

    intake holds the logged energy per day: a missing day was not logged, None means a log
    without a known energy value. Only days with a known, positive total count as logged.
    """
    window_days = (date_to - date_from).days + 1
    logged = [kcal for day, kcal in intake.items() if date_from <= day <= date_to and kcal]
    in_window = {day: kg for day, kg in weights.items() if date_from <= day <= date_to}
    mean = sum(logged, Decimal(0)) / len(logged) if logged else None
    enough = (
        window_days >= MIN_WINDOW_DAYS
        and len(in_window) >= MIN_WEIGHTS
        and Decimal(len(logged)) >= MIN_LOGGED_FRACTION * window_days
    )
    if not enough or mean is None:
        return Estimate(window_days, len(logged), len(in_window), mean, None, None)
    steps = window_days - 1
    change = least_squares_change(in_window, date_from, steps)
    tdee = mean - change * KCAL_PER_KG_BODY_WEIGHT / steps
    return Estimate(window_days, len(logged), len(in_window), mean, change, tdee)


@dataclass(frozen=True)
class Step:
    status: AdaptiveStatus
    proposed_offset: int | None


def next_offset(
    estimated_tdee: Decimal, current_tdee: Decimal, bmr: Decimal, current_offset: int
) -> Step:
    """Pure decision: plausibility, threshold, weekly step cap and the total offset bound."""
    if estimated_tdee < bmr or estimated_tdee > MAX_PLAUSIBLE_PAL * bmr:
        return Step(AdaptiveStatus.UNRELIABLE, None)
    difference = estimated_tdee - current_tdee
    if abs(difference) <= SUGGEST_THRESHOLD_KCAL:
        return Step(AdaptiveStatus.NO_CHANGE, None)
    cap = Decimal(MAX_STEP_KCAL)
    step = int(round_half_up(max(-cap, min(cap, difference)), 0))
    proposed = max(-MAX_ABS_OFFSET_KCAL, min(MAX_ABS_OFFSET_KCAL, current_offset + step))
    if proposed == current_offset:
        return Step(AdaptiveStatus.AT_LIMIT, None)
    return Step(AdaptiveStatus.SUGGEST, proposed)


def _daily_intake(
    session: Session, user_id: int, date_from: date, date_to: date
) -> dict[date, Decimal | None]:
    rows = session.execute(
        select(ConsumptionLog.log_date, ConsumptionLog.nutrients_snapshot).where(
            ConsumptionLog.user_id == user_id,
            ConsumptionLog.log_date >= date_from,
            ConsumptionLog.log_date <= date_to,
            ConsumptionLog.deleted_at.is_(None),
        )
    ).all()
    totals: dict[date, Decimal | None] = {}
    for log_date, snapshot in rows:
        values = snapshot.get(SNAPSHOT_NUTRIENTS_KEY) if isinstance(snapshot, Mapping) else None
        value = values.get(ENERGY_NUTRIENT) if isinstance(values, Mapping) else None
        running = totals.get(log_date, Decimal(0))
        totals[log_date] = None if running is None or value is None else running + Decimal(value)
    return totals


def _current_target(session: Session, user_id: int) -> UserTarget:
    target = session.execute(
        select(UserTarget).where(UserTarget.user_id == user_id, UserTarget.valid_to.is_(None))
    ).scalar_one_or_none()
    if target is None:
        raise MissingTargetError(f"user {user_id} has no current user_targets row")
    return target


def _last_adaptive_on(session: Session, user_id: int, timezone: ZoneInfo) -> date | None:
    started = session.execute(
        select(UserTarget.valid_from)
        .where(UserTarget.user_id == user_id, UserTarget.reason == TargetReason.ADAPTIVE)
        .order_by(UserTarget.valid_from.desc())
        .limit(1)
    ).scalar_one_or_none()
    return None if started is None else started.astimezone(timezone).date()


def _kcal(value: Decimal | None) -> int | None:
    return None if value is None else int(round_half_up(value, KCAL_PLACES))


def adaptive_suggestion(session: Session, user_id: int, now: datetime) -> AdaptiveSuggestion:
    """The current suggestion. The window ends yesterday (today is still being logged)."""
    profile = session.get(UserProfile, user_id)
    if profile is None:
        raise ProfileNotFoundError(f"user {user_id} has no user_profiles row")
    timezone = ZoneInfo(profile.timezone)
    today = now.astimezone(timezone).date()
    current = _current_target(session, user_id)
    date_to = today - timedelta(days=1)
    earliest = date_to - timedelta(days=WINDOW_DAYS - 1)
    weights = {
        row.measured_on: to_decimal(row.weight_kg)
        for row in weights_between(session, user_id, earliest, date_to)
    }
    # The window starts at the first weight inside it, so the slope has a start point.
    date_from = min(weights, default=earliest)
    intake = _daily_intake(session, user_id, date_from, date_to)
    estimate = estimate_tdee(intake, weights, date_from, date_to)
    current_tdee = to_decimal(current.tdee_kcal)
    offset = current.adaptive_offset_kcal

    status = AdaptiveStatus.INSUFFICIENT_DATA
    proposed_offset: int | None = None
    next_possible: date | None = None
    if estimate.tdee_kcal is not None:
        step = next_offset(estimate.tdee_kcal, current_tdee, to_decimal(current.bmr_kcal), offset)
        status, proposed_offset = step.status, step.proposed_offset
    last = _last_adaptive_on(session, user_id, timezone)
    if last is not None and today < last + timedelta(days=COOLDOWN_DAYS):
        next_possible = last + timedelta(days=COOLDOWN_DAYS)
        if status is AdaptiveStatus.SUGGEST:
            status, proposed_offset = AdaptiveStatus.COOLDOWN, None

    proposed_kcal: int | None = None
    if proposed_offset is not None:
        proposed_kcal = preview_targets(session, user_id, now, proposed_offset).target_kcal
        if proposed_kcal == int(current.target_kcal):
            # The safe calorie floor already binds: the change would not move the target.
            status, proposed_offset, proposed_kcal = AdaptiveStatus.AT_LIMIT, None, None

    return AdaptiveSuggestion(
        status=status,
        date_from=date_from,
        date_to=date_to,
        window_days=estimate.window_days,
        logged_days=estimate.logged_days,
        weights=estimate.weights,
        trend=tuple(trend_series(weights, date_from, date_to)),
        mean_intake_kcal=_kcal(estimate.mean_intake_kcal),
        weight_change_kg=(
            None
            if estimate.weight_change_kg is None
            else round_half_up(estimate.weight_change_kg, KG_PLACES)
        ),
        estimated_tdee_kcal=_kcal(estimate.tdee_kcal),
        current_tdee_kcal=int(round_half_up(current_tdee, KCAL_PLACES)),
        current_target_kcal=int(current.target_kcal),
        proposed_target_kcal=proposed_kcal,
        change_kcal=None if proposed_kcal is None else proposed_kcal - int(current.target_kcal),
        current_offset_kcal=offset,
        proposed_offset_kcal=proposed_offset,
        next_possible_on=next_possible,
    )


def accept_suggestion(session: Session, user_id: int, now: datetime) -> UserTarget:
    """Create the ADAPTIVE target the current suggestion proposes; recomputed on the server."""
    suggestion = adaptive_suggestion(session, user_id, now)
    if suggestion.status is not AdaptiveStatus.SUGGEST or suggestion.proposed_offset_kcal is None:
        raise NoAdaptiveSuggestionError(f"user {user_id}: status {suggestion.status}")
    return create_user_target(
        session,
        user_id,
        TargetReason.ADAPTIVE,
        now,
        adaptive_offset_kcal=suggestion.proposed_offset_kcal,
    )
