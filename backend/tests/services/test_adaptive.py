"""Adaptive calories (v2): pure math, then the suggestion and accept on the integrity database."""

from __future__ import annotations

from datetime import UTC, date, datetime, timedelta
from decimal import Decimal

import pytest
from sqlalchemy import select
from sqlalchemy.engine import Connection
from sqlalchemy.orm import Session

from app.db.models import UserTarget
from app.db.models.user import TargetReason
from app.services.adaptive import (
    MAX_ABS_OFFSET_KCAL,
    AdaptiveStatus,
    NoAdaptiveSuggestionError,
    accept_suggestion,
    adaptive_suggestion,
    estimate_tdee,
    least_squares_change,
    next_offset,
    trend_series,
)
from app.services.consumption import SNAPSHOT_NUTRIENTS_KEY
from app.services.targets import create_user_target
from tests.builders import make_consumption_log, make_user_profile, make_weight_log

D0 = date(2026, 11, 2)


def _days(count: int) -> list[date]:
    return [D0 + timedelta(days=offset) for offset in range(count)]


# --- pure -------------------------------------------------------------------------------


def test_trend_is_an_ema_that_carries_forward() -> None:
    weights = {D0: Decimal(80), D0 + timedelta(days=2): Decimal(81)}
    points = trend_series(weights, D0 - timedelta(days=1), D0 + timedelta(days=3))

    assert [point.day for point in points] == _days(4)  # starts at the first weight
    assert [point.trend_kg for point in points] == [
        Decimal(80),
        Decimal(80),  # no weight: carried forward
        Decimal("80.1"),  # 80 + 0.1 x (81 - 80)
        Decimal("80.1"),
    ]
    assert points[1].weight_kg is None


def test_least_squares_change_follows_a_straight_line() -> None:
    weights = {day: Decimal(90) - Decimal("0.05") * index for index, day in enumerate(_days(15))}
    assert least_squares_change(weights, D0, 14) == Decimal("-0.70")


def test_estimate_needs_14_days_3_weights_and_70_percent_logged() -> None:
    days = _days(14)
    weights = {days[0]: Decimal(90), days[7]: Decimal(90), days[13]: Decimal(90)}
    intake: dict[date, Decimal | None] = {day: Decimal(2500) for day in days[:10]}

    ok = estimate_tdee(intake, weights, days[0], days[13])
    assert ok.tdee_kcal == Decimal(2500)  # flat weight: maintenance = mean intake
    assert ok.logged_days == 10

    nine = dict(list(intake.items())[:9])  # 9 / 14 < 70 %
    assert estimate_tdee(nine, weights, days[0], days[13]).tdee_kcal is None
    two = {days[0]: Decimal(90), days[13]: Decimal(90)}
    assert estimate_tdee(intake, two, days[0], days[13]).tdee_kcal is None
    assert estimate_tdee(intake, weights, days[1], days[13]).tdee_kcal is None  # 13 days


def test_estimate_skips_unknown_energy_days_and_uses_7700_per_kg() -> None:
    days = _days(15)
    weights = {days[0]: Decimal(90), days[7]: Decimal("89.5"), days[14]: Decimal(89)}
    intake: dict[date, Decimal | None] = {day: Decimal(2000) for day in days[:12]}
    intake[days[12]] = None  # a log without a known energy value is not a logged day

    result = estimate_tdee(intake, weights, days[0], days[14])

    assert result.logged_days == 12
    assert result.weight_change_kg == Decimal(-1)
    assert result.tdee_kcal == Decimal(2000) + Decimal(7700) / 14


def test_next_offset_threshold_cap_bound_and_plausibility() -> None:
    bmr = Decimal(1800)
    assert next_offset(Decimal(2580), Decimal(2500), bmr, 0).status is AdaptiveStatus.NO_CHANGE
    assert next_offset(Decimal(2600), Decimal(2500), bmr, 0).status is AdaptiveStatus.NO_CHANGE
    up = next_offset(Decimal(2601), Decimal(2500), bmr, 0)
    assert (up.status, up.proposed_offset) == (AdaptiveStatus.SUGGEST, 101)
    down = next_offset(Decimal(2000), Decimal(2500), bmr, 0)
    assert down.proposed_offset == -150  # capped per step
    near = next_offset(Decimal(2000), Decimal(2500), bmr, -450)
    assert near.proposed_offset == -MAX_ABS_OFFSET_KCAL
    stuck = next_offset(Decimal(2000), Decimal(2500), bmr, -MAX_ABS_OFFSET_KCAL)
    assert stuck.status is AdaptiveStatus.AT_LIMIT
    assert next_offset(Decimal(1700), Decimal(2500), bmr, 0).status is AdaptiveStatus.UNRELIABLE
    too_high = next_offset(Decimal(4400), Decimal(2500), bmr, 0)
    assert too_high.status is AdaptiveStatus.UNRELIABLE  # above 2.40 x BMR


# --- database ---------------------------------------------------------------------------

START = datetime(2026, 10, 6, 9, 0, tzinfo=UTC)
NOW = datetime(2026, 11, 30, 9, 0, tzinfo=UTC)  # window 2026-11-02 .. 2026-11-29


def _user(conn: Connection, *, logged_days: int = 24, kcal: int = 2600) -> int:
    """Male, 30 y, 180 cm, 90 kg, MODERATE, LOSE 0.5: TDEE 2914, target 2364 (targets tests)."""
    user = make_user_profile(
        conn,
        sex="MALE",
        birth_date=date(1996, 1, 15),
        height_cm=180,
        activity_level="MODERATE",
        goal_type="LOSE",
        target_weight_kg=80,
        weekly_rate_kg=0.5,
        timezone="Africa/Tripoli",
    )
    make_weight_log(conn, user_id=user, measured_on=date(2026, 10, 1), weight_kg=90)
    for day in (D0, D0 + timedelta(days=9), D0 + timedelta(days=18), D0 + timedelta(days=27)):
        make_weight_log(conn, user_id=user, measured_on=day, weight_kg=90)
    for day in _days(logged_days):
        make_consumption_log(
            conn,
            user_id=user,
            log_date=day,
            consumed_at=datetime(day.year, day.month, day.day, 12, tzinfo=UTC),
            nutrients_snapshot={SNAPSHOT_NUTRIENTS_KEY: {"energy_kcal": str(kcal)}},
        )
    return user


def test_suggestion_lowers_the_target_by_at_most_150(
    session: Session, integrity_conn: Connection
) -> None:
    user = _user(integrity_conn)
    create_user_target(session, user, TargetReason.INITIAL, START)

    suggestion = adaptive_suggestion(session, user, NOW)

    assert suggestion.status is AdaptiveStatus.SUGGEST
    assert (suggestion.date_from, suggestion.date_to) == (D0, date(2026, 11, 29))
    assert (suggestion.window_days, suggestion.logged_days, suggestion.weights) == (28, 24, 4)
    assert suggestion.estimated_tdee_kcal == 2600
    assert suggestion.current_tdee_kcal == 2914
    assert (suggestion.current_target_kcal, suggestion.proposed_target_kcal) == (2364, 2214)
    assert suggestion.change_kcal == -150
    assert len(suggestion.trend) == 28
    # Reading the suggestion changes nothing.
    assert session.scalar(select(UserTarget.reason).where(UserTarget.valid_to.is_(None))) == (
        TargetReason.INITIAL
    )


def test_accept_creates_an_adaptive_target_then_waits_a_week(
    session: Session, integrity_conn: Connection
) -> None:
    user = _user(integrity_conn)
    create_user_target(session, user, TargetReason.INITIAL, START)

    target = accept_suggestion(session, user, NOW)

    assert target.reason == TargetReason.ADAPTIVE
    assert (target.adaptive_offset_kcal, target.tdee_kcal, target.target_kcal) == (
        -150,
        2764.0,
        2214.0,
    )
    again = adaptive_suggestion(session, user, NOW + timedelta(days=1))
    assert again.status is AdaptiveStatus.COOLDOWN
    assert again.next_possible_on == date(2026, 12, 7)
    with pytest.raises(NoAdaptiveSuggestionError):
        accept_suggestion(session, user, NOW + timedelta(days=1))


def test_offset_survives_a_weight_update_but_not_a_profile_change(
    session: Session, integrity_conn: Connection
) -> None:
    user = _user(integrity_conn)
    create_user_target(session, user, TargetReason.INITIAL, START)
    accept_suggestion(session, user, NOW)

    kept = create_user_target(session, user, TargetReason.WEIGHT_UPDATE, NOW + timedelta(hours=1))
    reset = create_user_target(session, user, TargetReason.PROFILE_CHANGE, NOW + timedelta(hours=2))

    assert (kept.adaptive_offset_kcal, kept.target_kcal) == (-150, 2214.0)
    assert (reset.adaptive_offset_kcal, reset.target_kcal) == (0, 2364.0)


def test_too_few_logged_days_gives_no_suggestion(
    session: Session, integrity_conn: Connection
) -> None:
    user = _user(integrity_conn, logged_days=19)  # 19 / 28 < 70 %
    create_user_target(session, user, TargetReason.INITIAL, START)

    suggestion = adaptive_suggestion(session, user, NOW)

    assert suggestion.status is AdaptiveStatus.INSUFFICIENT_DATA
    assert suggestion.estimated_tdee_kcal is None
    assert suggestion.proposed_target_kcal is None
    with pytest.raises(NoAdaptiveSuggestionError):
        accept_suggestion(session, user, NOW)


def test_floor_blocks_a_change_that_would_not_move_the_target(
    session: Session, integrity_conn: Connection
) -> None:
    user = make_user_profile(
        integrity_conn,
        sex="FEMALE",
        birth_date=date(1980, 1, 15),
        height_cm=150,
        activity_level="SEDENTARY",
        goal_type="LOSE",
        target_weight_kg=45,
        weekly_rate_kg=0.5,
        timezone="Africa/Tripoli",
    )
    for day in (D0, D0 + timedelta(days=9), D0 + timedelta(days=18), D0 + timedelta(days=27)):
        make_weight_log(integrity_conn, user_id=user, measured_on=day, weight_kg=50)
    for day in _days(28):
        make_consumption_log(
            integrity_conn,
            user_id=user,
            log_date=day,
            consumed_at=datetime(day.year, day.month, day.day, 12, tzinfo=UTC),
            nutrients_snapshot={SNAPSHOT_NUTRIENTS_KEY: {"energy_kcal": "1100"}},
        )
    target = create_user_target(session, user, TargetReason.INITIAL, START)
    assert target.was_floor_applied is True

    suggestion = adaptive_suggestion(session, user, NOW)

    assert suggestion.status is AdaptiveStatus.AT_LIMIT
    assert suggestion.proposed_target_kcal is None
