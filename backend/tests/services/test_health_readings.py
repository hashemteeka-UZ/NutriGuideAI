"""Health readings (v2): classification, idempotent writes, LWW, Health Connect dedupe, insights."""

from __future__ import annotations

from datetime import date, datetime, timedelta
from decimal import Decimal
from typing import Any
from uuid import UUID, uuid4

import pytest
from sqlalchemy.engine import Connection
from sqlalchemy.orm import Session

from app.services.common import InputRejectedError
from app.services.consumption import ClientUuidConflictError
from app.services.health_readings import (
    INSIGHT_MAX_DAYS,
    ReadingCategory,
    ReadingInput,
    ReadingNotFoundError,
    ReadingStatus,
    classify_blood_pressure,
    classify_glucose,
    create_reading,
    delete_reading,
    reading_insights,
    readings_between,
    readings_changed_since,
    update_reading,
)
from app.services.weight import ClockSkewError
from tests.builders import make_consumption_log, make_user_profile
from tests.services.conftest import NOW

LATER = NOW + timedelta(minutes=5)


def bp(systolic: int = 128, diastolic: int = 82, **overrides: Any) -> ReadingInput:
    values: dict[str, Any] = {
        "kind": "BLOOD_PRESSURE",
        "measured_at": NOW - timedelta(hours=1),
        "updated_at": NOW - timedelta(hours=1),
        "systolic": systolic,
        "diastolic": diastolic,
        "pulse": 70,
        **overrides,
    }
    return ReadingInput(**values)


def glucose(mgdl: int = 110, context: str = "FASTING", **overrides: Any) -> ReadingInput:
    values: dict[str, Any] = {
        "kind": "GLUCOSE",
        "measured_at": NOW - timedelta(hours=1),
        "updated_at": NOW - timedelta(hours=1),
        "glucose_mgdl": mgdl,
        "glucose_context": context,
        **overrides,
    }
    return ReadingInput(**values)


@pytest.mark.parametrize(
    ("systolic", "diastolic", "category", "urgent"),
    [
        (119, 79, ReadingCategory.BP_NORMAL, False),
        (120, 79, ReadingCategory.BP_ELEVATED, False),
        (129, 79, ReadingCategory.BP_ELEVATED, False),
        (130, 79, ReadingCategory.BP_STAGE_1, False),
        (119, 80, ReadingCategory.BP_STAGE_1, False),
        (139, 89, ReadingCategory.BP_STAGE_1, False),
        (140, 70, ReadingCategory.BP_STAGE_2, False),
        (125, 90, ReadingCategory.BP_STAGE_2, False),
        (180, 120, ReadingCategory.BP_STAGE_2, False),
        (181, 80, ReadingCategory.BP_CRISIS, True),
        (150, 121, ReadingCategory.BP_CRISIS, True),
    ],
)
def test_blood_pressure_follows_aha_2017_boundaries(
    systolic: int, diastolic: int, category: ReadingCategory, urgent: bool
) -> None:
    result = classify_blood_pressure(systolic, diastolic)
    assert (result.category, result.urgent) == (category, urgent)


@pytest.mark.parametrize(
    ("mgdl", "context", "category", "urgent"),
    [
        (53, "FASTING", ReadingCategory.GLUCOSE_LOW, True),
        (54, "FASTING", ReadingCategory.GLUCOSE_LOW, False),
        (69, "AFTER_MEAL_2H", ReadingCategory.GLUCOSE_LOW, False),
        (70, "FASTING", ReadingCategory.GLUCOSE_BELOW_TARGET, False),
        (79, "BEFORE_MEAL", ReadingCategory.GLUCOSE_BELOW_TARGET, False),
        (80, "FASTING", ReadingCategory.GLUCOSE_IN_TARGET, False),
        (130, "BEFORE_MEAL", ReadingCategory.GLUCOSE_IN_TARGET, False),
        (131, "FASTING", ReadingCategory.GLUCOSE_ABOVE_TARGET, False),
        (70, "AFTER_MEAL_2H", ReadingCategory.GLUCOSE_IN_TARGET, False),
        (179, "AFTER_MEAL_2H", ReadingCategory.GLUCOSE_IN_TARGET, False),
        (180, "AFTER_MEAL_2H", ReadingCategory.GLUCOSE_ABOVE_TARGET, False),
        (179, "RANDOM", ReadingCategory.GLUCOSE_IN_TARGET, False),
        (250, "RANDOM", ReadingCategory.GLUCOSE_ABOVE_TARGET, False),
        (251, "FASTING", ReadingCategory.GLUCOSE_HIGH, True),
    ],
)
def test_glucose_follows_ada_targets(
    mgdl: int, context: str, category: ReadingCategory, urgent: bool
) -> None:
    result = classify_glucose(mgdl, context)
    assert (result.category, result.urgent) == (category, urgent)


def test_create_is_idempotent_per_client_uuid(session: Session, integrity_conn: Connection) -> None:
    user = make_user_profile(integrity_conn)
    key = uuid4()
    first = create_reading(session, user, key, bp(), NOW)
    assert first.status is ReadingStatus.CREATED
    assert first.reading.received_at == NOW
    again = create_reading(session, user, key, bp(), LATER)
    assert again.status is ReadingStatus.DUPLICATE
    assert again.reading.id == first.reading.id
    with pytest.raises(ClientUuidConflictError):
        create_reading(session, user, key, bp(systolic=150), LATER)
    other = make_user_profile(integrity_conn)
    with pytest.raises(ClientUuidConflictError):
        create_reading(session, other, key, bp(), LATER)


def test_update_is_last_write_wins(session: Session, integrity_conn: Connection) -> None:
    user = make_user_profile(integrity_conn)
    key = uuid4()
    create_reading(session, user, key, bp(), NOW)
    newer = bp(systolic=135, updated_at=NOW)
    updated = update_reading(session, user, key, newer, LATER)
    assert updated.status is ReadingStatus.UPDATED
    assert (updated.reading.systolic, updated.reading.received_at) == (135, LATER)
    stale = update_reading(session, user, key, bp(systolic=160), LATER)
    assert stale.status is ReadingStatus.STALE_IGNORED
    assert stale.reading.systolic == 135
    with pytest.raises(InputRejectedError, match="cannot change"):
        update_reading(session, user, key, glucose(updated_at=LATER), LATER)


def test_delete_is_a_tombstone_and_hides_the_reading(
    session: Session, integrity_conn: Connection
) -> None:
    user = make_user_profile(integrity_conn)
    key = uuid4()
    create_reading(session, user, key, bp(), NOW)
    deleted = delete_reading(session, user, key, LATER)
    assert deleted.status is ReadingStatus.DELETED
    assert deleted.reading.deleted_at == LATER
    assert delete_reading(session, user, key, LATER).status is ReadingStatus.DUPLICATE
    with pytest.raises(ReadingNotFoundError):
        update_reading(session, user, key, bp(updated_at=NOW), LATER)
    assert readings_between(session, user, NOW.date(), NOW.date()) == []


def test_another_users_reading_is_not_found(session: Session, integrity_conn: Connection) -> None:
    owner = make_user_profile(integrity_conn)
    stranger = make_user_profile(integrity_conn)
    key = uuid4()
    create_reading(session, owner, key, bp(), NOW)
    with pytest.raises(ReadingNotFoundError):
        delete_reading(session, stranger, key, NOW)
    with pytest.raises(ReadingNotFoundError):
        update_reading(session, stranger, key, bp(updated_at=NOW), NOW)


@pytest.mark.parametrize(
    ("reading", "message"),
    [
        (bp(systolic=80, diastolic=80), "greater than diastolic"),
        (bp(diastolic=None), "needs systolic and diastolic"),
        (bp(glucose_mgdl=100), "no glucose fields"),
        (glucose(pulse=70), "no blood-pressure fields"),
        (glucose(context=None), "needs glucose_mgdl and glucose_context"),
        (bp(source="HEALTH_CONNECT"), "external_id"),
        (bp(external_id="hc-1"), "external_id"),
        (bp(kind="WEIGHT"), "unknown reading kind"),
    ],
)
def test_inconsistent_readings_are_rejected(
    session: Session, integrity_conn: Connection, reading: ReadingInput, message: str
) -> None:
    user = make_user_profile(integrity_conn)
    with pytest.raises(InputRejectedError, match=message):
        create_reading(session, user, uuid4(), reading, NOW)


def test_times_beyond_clock_skew_are_rejected(session: Session, integrity_conn: Connection) -> None:
    user = make_user_profile(integrity_conn)
    future = NOW + timedelta(minutes=6)
    with pytest.raises(ClockSkewError):
        create_reading(session, user, uuid4(), bp(measured_at=future), NOW)
    with pytest.raises(ClockSkewError):
        create_reading(session, user, uuid4(), bp(updated_at=future), NOW)


def test_health_connect_record_is_deduplicated_by_external_id(
    session: Session, integrity_conn: Connection
) -> None:
    user = make_user_profile(integrity_conn)
    synced = {"source": "HEALTH_CONNECT", "external_id": "hc-42", "device_name": "Omron"}
    first = create_reading(session, user, uuid4(), bp(**synced), NOW)
    older = create_reading(session, user, uuid4(), bp(systolic=150, **synced), NOW)
    assert older.status is ReadingStatus.DUPLICATE
    assert older.reading.id == first.reading.id
    newer = bp(systolic=150, updated_at=NOW, **synced)
    updated = create_reading(session, user, uuid4(), newer, LATER)
    assert updated.status is ReadingStatus.UPDATED
    assert (updated.reading.id, updated.reading.systolic) == (first.reading.id, 150)
    with pytest.raises(InputRejectedError, match="kind"):
        create_reading(session, user, uuid4(), glucose(updated_at=LATER, **synced), LATER)


def test_a_deleted_health_connect_record_is_not_revived(
    session: Session, integrity_conn: Connection
) -> None:
    user = make_user_profile(integrity_conn)
    synced = {"source": "HEALTH_CONNECT", "external_id": "hc-7"}
    key = uuid4()
    create_reading(session, user, key, bp(**synced), NOW)
    delete_reading(session, user, key, NOW)
    again = create_reading(session, user, uuid4(), bp(updated_at=NOW, **synced), LATER)
    assert again.status is ReadingStatus.DUPLICATE
    assert again.reading.deleted_at is not None


def test_range_uses_the_users_local_day(session: Session, integrity_conn: Connection) -> None:
    user = make_user_profile(integrity_conn, timezone="Africa/Tripoli")  # UTC+2
    late = NOW.replace(hour=22, minute=30) - timedelta(days=1)  # 00:30 local on NOW's date
    early = NOW.replace(hour=21, minute=30) - timedelta(days=1)  # 23:30 local the day before
    create_reading(session, user, uuid4(), bp(measured_at=late, updated_at=late), NOW)
    create_reading(session, user, uuid4(), glucose(measured_at=early, updated_at=early), NOW)
    today = readings_between(session, user, NOW.date(), NOW.date())
    assert [r.measured_at for r in today] == [late]
    both = readings_between(session, user, NOW.date() - timedelta(days=1), NOW.date())
    assert len(both) == 2
    only_glucose = readings_between(
        session, user, NOW.date() - timedelta(days=1), NOW.date(), kind="GLUCOSE"
    )
    assert [r.kind for r in only_glucose] == ["GLUCOSE"]


def test_change_feed_lists_writes_and_tombstones_by_server_time(
    session: Session, integrity_conn: Connection
) -> None:
    user = make_user_profile(integrity_conn)
    kept, removed, old = uuid4(), uuid4(), uuid4()
    earlier = NOW - timedelta(hours=3)
    create_reading(
        session, user, old, bp(measured_at=earlier, updated_at=earlier), NOW - timedelta(hours=2)
    )
    create_reading(session, user, kept, bp(), NOW)
    create_reading(session, user, removed, glucose(), NOW)
    delete_reading(session, user, removed, LATER)
    active, deleted = readings_changed_since(session, user, NOW - timedelta(minutes=1))
    assert [r.client_uuid for r in active] == [kept]
    assert deleted == [removed]


# --- insights ---------------------------------------------------------------------------------


def _snapshot(**nutrients: str) -> dict[str, Any]:
    return {"computation_version": "calc_v1", "nutrients": nutrients}


def _log(conn: Connection, user: int, at: datetime, **nutrients: str) -> None:
    make_consumption_log(
        conn,
        user_id=user,
        consumed_at=at,
        log_date=at.date(),
        nutrients_snapshot=_snapshot(**nutrients),
    )


def _morning_bp(session: Session, user: int, day: date, systolic: int) -> UUID:
    at = datetime.combine(day, datetime.min.time(), tzinfo=NOW.tzinfo) + timedelta(hours=7)
    key = uuid4()
    create_reading(session, user, key, bp(systolic=systolic, measured_at=at, updated_at=at), NOW)
    return key


def test_bp_insight_compares_mornings_after_high_and_normal_sodium_days(
    session: Session, integrity_conn: Connection
) -> None:
    user = make_user_profile(integrity_conn)  # UTC, no target: general limit 2000 mg
    today = NOW.date()
    for i in range(8):
        day = today - timedelta(days=i)
        previous_noon = datetime.combine(
            day - timedelta(days=1), datetime.min.time(), tzinfo=NOW.tzinfo
        ) + timedelta(hours=12)
        high = i % 2 == 0
        _log(integrity_conn, user, previous_noon, sodium="2500" if high else "1500")
        _morning_bp(session, user, day, 140 if high else 120)
    # An afternoon reading and a day without a logged previous day are ignored.
    afternoon = NOW.replace(hour=15) - timedelta(days=1)
    create_reading(
        session,
        user,
        uuid4(),
        bp(systolic=200, diastolic=100, measured_at=afternoon, updated_at=afternoon),
        NOW,
    )
    _morning_bp(session, user, today - timedelta(days=20), 190)

    insight = reading_insights(session, user, 30, NOW).blood_pressure
    assert insight is not None
    assert insight.sodium_limit_mg == Decimal(2000)
    assert (insight.over_limit.mean, insight.over_limit.n) == (Decimal("140.0"), 4)
    assert (insight.within_limit.mean, insight.within_limit.n) == (Decimal("120.0"), 4)


def test_bp_insight_is_null_with_fewer_than_four_days_per_group(
    session: Session, integrity_conn: Connection
) -> None:
    user = make_user_profile(integrity_conn)
    today = NOW.date()
    for i in range(7):
        day = today - timedelta(days=i)
        noon = datetime.combine(day - timedelta(days=1), datetime.min.time(), tzinfo=NOW.tzinfo)
        _log(integrity_conn, user, noon + timedelta(hours=12), sodium="2500" if i < 4 else "1500")
        _morning_bp(session, user, day, 130)
    assert reading_insights(session, user, 30, NOW).blood_pressure is None


def test_glucose_insight_groups_after_meal_readings_by_carb_tercile(
    session: Session, integrity_conn: Connection
) -> None:
    user = make_user_profile(integrity_conn)
    for i in range(12):
        meal_at = (NOW - timedelta(days=i + 1)).replace(hour=12)
        _log(integrity_conn, user, meal_at, carbohydrate=str(10 * (i + 1)))
        at = meal_at + timedelta(hours=2)
        reading = glucose(100 + 5 * i, "AFTER_MEAL_2H", measured_at=at, updated_at=at)
        create_reading(session, user, uuid4(), reading, NOW)
    bands = reading_insights(session, user, 30, NOW).glucose
    assert bands is not None
    assert [(b.carb_min_g, b.carb_max_g, b.mean_glucose_mgdl, b.n) for b in bands] == [
        (Decimal("10.0"), Decimal("40.0"), Decimal("107.5"), 4),
        (Decimal("50.0"), Decimal("80.0"), Decimal("127.5"), 4),
        (Decimal("90.0"), Decimal("120.0"), Decimal("147.5"), 4),
    ]


def test_glucose_insight_needs_four_readings_per_band(
    session: Session, integrity_conn: Connection
) -> None:
    user = make_user_profile(integrity_conn)
    for i in range(11):
        meal_at = (NOW - timedelta(days=i + 1)).replace(hour=12)
        _log(integrity_conn, user, meal_at, carbohydrate="50")
        at = meal_at + timedelta(hours=2)
        reading = glucose(150, "AFTER_MEAL_2H", measured_at=at, updated_at=at)
        create_reading(session, user, uuid4(), reading, NOW)
    assert reading_insights(session, user, 30, NOW).glucose is None


@pytest.mark.parametrize("days", [0, INSIGHT_MAX_DAYS + 1])
def test_insight_window_is_bounded(session: Session, integrity_conn: Connection, days: int) -> None:
    user = make_user_profile(integrity_conn)
    with pytest.raises(InputRejectedError):
        reading_insights(session, user, days, NOW)
