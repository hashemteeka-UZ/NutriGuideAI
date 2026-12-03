"""Blood pressure and glucose readings (v2): idempotent writes, categories, observations.

A reading is addressed by its client_uuid, made on the phone, so offline edits and deletes
need no server id. updated_at is device time and the newer edit wins (as weights, §33.4);
received_at is the server time of the last accepted write and drives the change feed.
A Health Connect reading is also unique per (user, source, external_id): a re-synced record
updates the row it created instead of adding one, and a reading the user deleted stays deleted.

Categories: blood pressure per AHA/ACC 2017, unchanged in the 2025 AHA/ACC guideline; glucose
per ADA Standards of Care (fasting or before a meal 80-130 mg/dL, 2 h after a meal < 180, < 70
low, < 54 urgent, > 250 urgent).
Insights are observational only: means and counts, never a cause.
"""

from __future__ import annotations

from collections import defaultdict
from collections.abc import Sequence
from dataclasses import dataclass
from datetime import UTC, date, datetime, time, timedelta
from decimal import Decimal
from enum import StrEnum
from statistics import fmean
from typing import Final
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.db.models import ConsumptionLog, HealthReading, UserProfile
from app.db.models.smart import DeviceSource, GlucoseContext, ReadingKind
from app.services.adherence import end_of_local_day, target_on
from app.services.common import InputRejectedError, require_aware, round_half_up, zone
from app.services.condition_limits import (
    GENERAL_SODIUM_MG_PER_DAY,
    ConditionConflictError,
    apply_general_limits,
    resolve_condition_limits,
)
from app.services.consumption import SNAPSHOT_NUTRIENTS_KEY, ClientUuidConflictError
from app.services.screening import ProfileNotFoundError
from app.services.weight import CLOCK_SKEW_TOLERANCE, ClockSkewError

# --- categories ---------------------------------------------------------------------------------
BP_CRISIS_SYSTOLIC: Final = 180  # AHA/ACC 2017 (unchanged in 2025): > 180 and/or > 120
BP_CRISIS_DIASTOLIC: Final = 120
BP_STAGE_2_SYSTOLIC: Final = 140
BP_STAGE_2_DIASTOLIC: Final = 90
BP_STAGE_1_SYSTOLIC: Final = 130
BP_STAGE_1_DIASTOLIC: Final = 80
BP_ELEVATED_SYSTOLIC: Final = 120
GLUCOSE_URGENT_LOW: Final = 54  # ADA level 2 hypoglycaemia
GLUCOSE_LOW: Final = 70
GLUCOSE_FASTING_MIN: Final = 80
GLUCOSE_FASTING_MAX: Final = 130
GLUCOSE_AFTER_MEAL_MAX: Final = 180  # "< 180"
GLUCOSE_URGENT_HIGH: Final = 250  # "> 250"
# --- insights -----------------------------------------------------------------------------------
INSIGHT_MIN_N: Final = 4
INSIGHT_MAX_DAYS: Final = 92
MORNING_START: Final = time(4, 0)
MORNING_END: Final = time(12, 0)  # exclusive
MEAL_WINDOW_BEFORE: Final = (timedelta(hours=3), timedelta(hours=1))  # meal 1-3 h before
MEAN_PLACES: Final = 1
# ------------------------------------------------------------------------------------------------


class ReadingNotFoundError(LookupError):
    pass


class ReadingStatus(StrEnum):
    CREATED = "CREATED"
    UPDATED = "UPDATED"
    DUPLICATE = "DUPLICATE"
    STALE_IGNORED = "STALE_IGNORED"
    DELETED = "DELETED"


class ReadingCategory(StrEnum):
    BP_NORMAL = "BP_NORMAL"
    BP_ELEVATED = "BP_ELEVATED"
    BP_STAGE_1 = "BP_STAGE_1"
    BP_STAGE_2 = "BP_STAGE_2"
    BP_CRISIS = "BP_CRISIS"
    GLUCOSE_LOW = "GLUCOSE_LOW"
    GLUCOSE_BELOW_TARGET = "GLUCOSE_BELOW_TARGET"
    GLUCOSE_IN_TARGET = "GLUCOSE_IN_TARGET"
    GLUCOSE_ABOVE_TARGET = "GLUCOSE_ABOVE_TARGET"
    GLUCOSE_HIGH = "GLUCOSE_HIGH"


@dataclass(frozen=True)
class Classification:
    category: ReadingCategory
    urgent: bool


@dataclass(frozen=True)
class ReadingInput:
    kind: str
    measured_at: datetime
    updated_at: datetime
    systolic: int | None = None
    diastolic: int | None = None
    pulse: int | None = None
    glucose_mgdl: int | None = None
    glucose_context: str | None = None
    note: str | None = None
    source: str = DeviceSource.MANUAL.value
    external_id: str | None = None
    device_name: str | None = None


@dataclass(frozen=True)
class ReadingResult:
    reading: HealthReading
    status: ReadingStatus


def classify_blood_pressure(systolic: int, diastolic: int) -> Classification:
    if systolic > BP_CRISIS_SYSTOLIC or diastolic > BP_CRISIS_DIASTOLIC:
        return Classification(ReadingCategory.BP_CRISIS, True)
    if systolic >= BP_STAGE_2_SYSTOLIC or diastolic >= BP_STAGE_2_DIASTOLIC:
        return Classification(ReadingCategory.BP_STAGE_2, False)
    if systolic >= BP_STAGE_1_SYSTOLIC or diastolic >= BP_STAGE_1_DIASTOLIC:
        return Classification(ReadingCategory.BP_STAGE_1, False)
    if systolic >= BP_ELEVATED_SYSTOLIC:
        return Classification(ReadingCategory.BP_ELEVATED, False)
    return Classification(ReadingCategory.BP_NORMAL, False)


def classify_glucose(mgdl: int, context: str) -> Classification:
    """RANDOM has no ADA target; it is judged like a reading after a meal (< 180)."""
    if mgdl < GLUCOSE_LOW:
        return Classification(ReadingCategory.GLUCOSE_LOW, mgdl < GLUCOSE_URGENT_LOW)
    if mgdl > GLUCOSE_URGENT_HIGH:
        return Classification(ReadingCategory.GLUCOSE_HIGH, True)
    if context in (GlucoseContext.FASTING, GlucoseContext.BEFORE_MEAL):
        if mgdl < GLUCOSE_FASTING_MIN:
            return Classification(ReadingCategory.GLUCOSE_BELOW_TARGET, False)
        if mgdl > GLUCOSE_FASTING_MAX:
            return Classification(ReadingCategory.GLUCOSE_ABOVE_TARGET, False)
        return Classification(ReadingCategory.GLUCOSE_IN_TARGET, False)
    if mgdl >= GLUCOSE_AFTER_MEAL_MAX:
        return Classification(ReadingCategory.GLUCOSE_ABOVE_TARGET, False)
    return Classification(ReadingCategory.GLUCOSE_IN_TARGET, False)


def classify(reading: HealthReading) -> Classification:
    if reading.kind == ReadingKind.BLOOD_PRESSURE:
        assert reading.systolic is not None and reading.diastolic is not None
        return classify_blood_pressure(reading.systolic, reading.diastolic)
    assert reading.glucose_mgdl is not None and reading.glucose_context is not None
    return classify_glucose(reading.glucose_mgdl, reading.glucose_context)


def _check(data: ReadingInput, now: datetime) -> None:
    """The table CHECKs as InputRejectedError, plus the clock-skew rule of weights."""
    for value, name in ((data.measured_at, "measured_at"), (data.updated_at, "updated_at")):
        require_aware(value, name)
        if value > now + CLOCK_SKEW_TOLERANCE:
            raise ClockSkewError(
                f"{name} {value.isoformat()} is more than {CLOCK_SKEW_TOLERANCE} after the "
                f"server time {now.isoformat()}"
            )
    if data.kind == ReadingKind.BLOOD_PRESSURE:
        if data.systolic is None or data.diastolic is None:
            raise InputRejectedError("a blood-pressure reading needs systolic and diastolic")
        if data.systolic <= data.diastolic:
            raise InputRejectedError("systolic must be greater than diastolic")
        if data.glucose_mgdl is not None or data.glucose_context is not None:
            raise InputRejectedError("a blood-pressure reading has no glucose fields")
    elif data.kind == ReadingKind.GLUCOSE:
        if data.glucose_mgdl is None or data.glucose_context is None:
            raise InputRejectedError("a glucose reading needs glucose_mgdl and glucose_context")
        if any(v is not None for v in (data.systolic, data.diastolic, data.pulse)):
            raise InputRejectedError("a glucose reading has no blood-pressure fields")
    else:
        raise InputRejectedError(f"unknown reading kind {data.kind!r}")
    if (data.source == DeviceSource.HEALTH_CONNECT) != (data.external_id is not None):
        raise InputRejectedError("external_id is required for, and only for, HEALTH_CONNECT")


def _same(row: HealthReading, data: ReadingInput) -> bool:
    return (
        row.kind == data.kind
        and row.systolic == data.systolic
        and row.diastolic == data.diastolic
        and row.pulse == data.pulse
        and row.glucose_mgdl == data.glucose_mgdl
        and row.glucose_context == data.glucose_context
        and row.measured_at == data.measured_at
        and row.note == data.note
        and row.source == data.source
        and row.external_id == data.external_id
        and row.device_name == data.device_name
    )


def _apply(row: HealthReading, data: ReadingInput, now: datetime) -> None:
    row.systolic = data.systolic
    row.diastolic = data.diastolic
    row.pulse = data.pulse
    row.glucose_mgdl = data.glucose_mgdl
    row.glucose_context = data.glucose_context
    row.measured_at = data.measured_at
    row.note = data.note
    row.device_name = data.device_name
    row.updated_at = data.updated_at
    row.received_at = now


def _by_uuid(session: Session, client_uuid: UUID) -> HealthReading | None:
    return session.execute(
        select(HealthReading).where(HealthReading.client_uuid == client_uuid).with_for_update()
    ).scalar_one_or_none()


def create_reading(
    session: Session, user_id: int, client_uuid: UUID, data: ReadingInput, now: datetime
) -> ReadingResult:
    """Store a new reading. A retried upload is DUPLICATE; a re-synced device record updates."""
    require_aware(now, "now")
    _check(data, now)
    existing = _by_uuid(session, client_uuid)
    if existing is not None:
        if existing.user_id == user_id and (
            _same(existing, data) or existing.updated_at > data.updated_at
        ):
            return ReadingResult(existing, ReadingStatus.DUPLICATE)
        raise ClientUuidConflictError(
            f"client_uuid {client_uuid} already belongs to reading {existing.id} with other content"
        )
    if data.external_id is not None:
        synced = session.execute(
            select(HealthReading)
            .where(
                HealthReading.user_id == user_id,
                HealthReading.source == data.source,
                HealthReading.external_id == data.external_id,
            )
            .with_for_update()
        ).scalar_one_or_none()
        if synced is not None:
            if synced.kind != data.kind:
                raise InputRejectedError("a synced record cannot change its kind")
            if synced.deleted_at is not None or synced.updated_at >= data.updated_at:
                return ReadingResult(synced, ReadingStatus.DUPLICATE)
            _apply(synced, data, now)
            session.flush()
            return ReadingResult(synced, ReadingStatus.UPDATED)
    row = HealthReading(
        user_id=user_id,
        client_uuid=client_uuid,
        kind=data.kind,
        source=data.source,
        external_id=data.external_id,
        created_at=now,
    )
    _apply(row, data, now)
    session.add(row)
    session.flush()
    return ReadingResult(row, ReadingStatus.CREATED)


def _owned(session: Session, user_id: int, client_uuid: UUID) -> HealthReading:
    row = _by_uuid(session, client_uuid)
    if row is None or row.user_id != user_id:
        raise ReadingNotFoundError(f"user {user_id} has no reading {client_uuid}")
    return row


def update_reading(
    session: Session, user_id: int, client_uuid: UUID, data: ReadingInput, now: datetime
) -> ReadingResult:
    """Replace the values; an older updated_at is STALE_IGNORED. Kind and source never change."""
    require_aware(now, "now")
    _check(data, now)
    row = _owned(session, user_id, client_uuid)
    if row.deleted_at is not None:
        raise ReadingNotFoundError(f"reading {client_uuid} was deleted")
    if row.kind != data.kind or row.source != data.source or row.external_id != data.external_id:
        raise InputRejectedError("kind, source and external_id of a reading cannot change")
    if row.updated_at >= data.updated_at:
        return ReadingResult(row, ReadingStatus.STALE_IGNORED)
    _apply(row, data, now)
    session.flush()
    return ReadingResult(row, ReadingStatus.UPDATED)


def delete_reading(
    session: Session, user_id: int, client_uuid: UUID, now: datetime
) -> ReadingResult:
    """Tombstone (deleted_at = server time). Deleting again is DUPLICATE."""
    require_aware(now, "now")
    row = _owned(session, user_id, client_uuid)
    if row.deleted_at is not None:
        return ReadingResult(row, ReadingStatus.DUPLICATE)
    row.deleted_at = now
    row.received_at = now
    session.flush()
    return ReadingResult(row, ReadingStatus.DELETED)


def _timezone(session: Session, user_id: int) -> str:
    timezone = session.execute(
        select(UserProfile.timezone).where(UserProfile.user_id == user_id)
    ).scalar_one_or_none()
    if timezone is None:
        raise ProfileNotFoundError(f"user {user_id} has no user_profiles row")
    return timezone


def _start_of_local_day(day: date, timezone: str) -> datetime:
    return datetime.combine(day, time(0), tzinfo=zone(timezone)).astimezone(UTC)


def readings_between(
    session: Session,
    user_id: int,
    date_from: date,
    date_to: date,
    kind: str | None = None,
) -> list[HealthReading]:
    """Active readings whose local date is in the inclusive range, oldest first."""
    timezone = _timezone(session, user_id)
    query = select(HealthReading).where(
        HealthReading.user_id == user_id,
        HealthReading.deleted_at.is_(None),
        HealthReading.measured_at >= _start_of_local_day(date_from, timezone),
        HealthReading.measured_at < end_of_local_day(date_to, timezone),
    )
    if kind is not None:
        query = query.where(HealthReading.kind == kind)
    return list(session.scalars(query.order_by(HealthReading.measured_at, HealthReading.id)).all())


def readings_changed_since(
    session: Session, user_id: int, cutoff: datetime
) -> tuple[list[HealthReading], list[UUID]]:
    """(active readings written after cutoff, client_uuids deleted after cutoff)."""
    rows = session.scalars(
        select(HealthReading)
        .where(HealthReading.user_id == user_id, HealthReading.received_at > cutoff)
        .order_by(HealthReading.received_at, HealthReading.id)
    ).all()
    active = [row for row in rows if row.deleted_at is None]
    deleted = [row.client_uuid for row in rows if row.deleted_at is not None]
    return active, deleted


# --- insights ---------------------------------------------------------------------------------


@dataclass(frozen=True)
class GroupMean:
    mean: Decimal
    n: int


@dataclass(frozen=True)
class SodiumBpInsight:
    sodium_limit_mg: Decimal
    over_limit: GroupMean
    within_limit: GroupMean


@dataclass(frozen=True)
class CarbBand:
    carb_min_g: Decimal
    carb_max_g: Decimal
    mean_glucose_mgdl: Decimal
    n: int


@dataclass(frozen=True)
class ReadingInsights:
    days: int
    date_from: date
    date_to: date
    blood_pressure: SodiumBpInsight | None
    glucose: tuple[CarbBand, ...] | None


def _mean(values: Sequence[float]) -> Decimal:
    return round_half_up(Decimal(str(fmean(values))), MEAN_PLACES)


def _logs(session: Session, user_id: int, start: date, end: date) -> list[ConsumptionLog]:
    return list(
        session.scalars(
            select(ConsumptionLog).where(
                ConsumptionLog.user_id == user_id,
                ConsumptionLog.deleted_at.is_(None),
                ConsumptionLog.log_date >= start,
                ConsumptionLog.log_date <= end,
            )
        ).all()
    )


def _amount(log: ConsumptionLog, code: str) -> Decimal | None:
    values = log.nutrients_snapshot.get(SNAPSHOT_NUTRIENTS_KEY)
    raw = values.get(code) if isinstance(values, dict) else None
    return None if raw is None else Decimal(str(raw))


def _daily_sodium(logs: Sequence[ConsumptionLog]) -> dict[date, Decimal]:
    """Sodium per logged day; a day with any log of unknown sodium is left out."""
    totals: dict[date, Decimal] = defaultdict(Decimal)
    unknown: set[date] = set()
    for log in logs:
        amount = _amount(log, "sodium")
        if amount is None:
            unknown.add(log.log_date)
        else:
            totals[log.log_date] += amount
    return {day: total for day, total in totals.items() if day not in unknown}


def _sodium_limit(session: Session, user_id: int, today: date, timezone: str) -> Decimal:
    target = target_on(session, user_id, today, timezone)
    if target is None:
        return GENERAL_SODIUM_MG_PER_DAY
    try:
        resolved = resolve_condition_limits(session, user_id, target.target_kcal)
        limits = apply_general_limits(resolved)
    except ConditionConflictError:
        return GENERAL_SODIUM_MG_PER_DAY
    sodium = limits.max_per_day.get("sodium")
    return GENERAL_SODIUM_MG_PER_DAY if sodium is None else sodium.value


def _bp_insight(
    session: Session,
    user_id: int,
    readings: Sequence[HealthReading],
    logs: Sequence[ConsumptionLog],
    today: date,
    timezone: str,
) -> SodiumBpInsight | None:
    local = zone(timezone)
    morning: dict[date, list[int]] = defaultdict(list)
    for reading in readings:
        if reading.kind != ReadingKind.BLOOD_PRESSURE or reading.systolic is None:
            continue
        moment = reading.measured_at.astimezone(local)
        if MORNING_START <= moment.time() < MORNING_END:
            morning[moment.date()].append(reading.systolic)
    sodium = _daily_sodium(logs)
    limit = _sodium_limit(session, user_id, today, timezone)
    over: list[float] = []
    within: list[float] = []
    for day, systolics in morning.items():
        previous = sodium.get(day - timedelta(days=1))
        if previous is None:
            continue
        (over if previous > limit else within).append(fmean(systolics))
    if len(over) < INSIGHT_MIN_N or len(within) < INSIGHT_MIN_N:
        return None
    return SodiumBpInsight(
        sodium_limit_mg=limit,
        over_limit=GroupMean(_mean(over), len(over)),
        within_limit=GroupMean(_mean(within), len(within)),
    )


def _glucose_insight(
    readings: Sequence[HealthReading], logs: Sequence[ConsumptionLog]
) -> tuple[CarbBand, ...] | None:
    earliest, latest = MEAL_WINDOW_BEFORE
    pairs: list[tuple[Decimal, int]] = []
    for reading in readings:
        if reading.glucose_context != GlucoseContext.AFTER_MEAL_2H or reading.glucose_mgdl is None:
            continue
        window = [
            log
            for log in logs
            if reading.measured_at - earliest <= log.consumed_at <= reading.measured_at - latest
        ]
        carbs = [_amount(log, "carbohydrate") for log in window]
        if not carbs or any(value is None for value in carbs):
            continue
        pairs.append((sum((c for c in carbs if c is not None), Decimal(0)), reading.glucose_mgdl))
    if len(pairs) < 3 * INSIGHT_MIN_N:
        return None
    pairs.sort(key=lambda pair: pair[0])
    size = len(pairs)
    bands: list[CarbBand] = []
    for index in range(3):
        group = pairs[index * size // 3 : (index + 1) * size // 3]
        if len(group) < INSIGHT_MIN_N:
            return None
        bands.append(
            CarbBand(
                carb_min_g=round_half_up(group[0][0], MEAN_PLACES),
                carb_max_g=round_half_up(group[-1][0], MEAN_PLACES),
                mean_glucose_mgdl=_mean([glucose for _carbs, glucose in group]),
                n=len(group),
            )
        )
    return tuple(bands)


def reading_insights(session: Session, user_id: int, days: int, now: datetime) -> ReadingInsights:
    """Observations over the last `days` local days (today included). None when n < 4."""
    require_aware(now, "now")
    if not 1 <= days <= INSIGHT_MAX_DAYS:
        raise InputRejectedError(f"days must be between 1 and {INSIGHT_MAX_DAYS}")
    timezone = _timezone(session, user_id)
    today = now.astimezone(zone(timezone)).date()
    date_from = today - timedelta(days=days - 1)
    readings = readings_between(session, user_id, date_from, today)
    logs = _logs(session, user_id, date_from - timedelta(days=1), today)
    return ReadingInsights(
        days=days,
        date_from=date_from,
        date_to=today,
        blood_pressure=_bp_insight(session, user_id, readings, logs, today, timezone),
        glucose=_glucose_insight(readings, logs),
    )
