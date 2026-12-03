"""Health Connect daily totals: steps, sleep and resting heart rate. Last write wins."""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date, datetime
from enum import StrEnum

from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.db.models import DailyActivity
from app.db.models.smart import ActivitySource
from app.services.common import InputRejectedError, require_aware
from app.services.weight import CLOCK_SKEW_TOLERANCE, ClockSkewError


class ActivityStatus(StrEnum):
    CREATED = "CREATED"
    UPDATED = "UPDATED"
    STALE_IGNORED = "STALE_IGNORED"


@dataclass(frozen=True)
class ActivityInput:
    steps: int | None
    sleep_minutes: int | None
    resting_hr: int | None
    updated_at: datetime


@dataclass(frozen=True)
class ActivityResult:
    row: DailyActivity
    status: ActivityStatus


def _check(data: ActivityInput) -> None:
    if data.steps is not None and data.steps < 0:
        raise InputRejectedError("steps must be >= 0")
    if data.sleep_minutes is not None and not 0 <= data.sleep_minutes <= 1440:
        raise InputRejectedError("sleep_minutes must be between 0 and 1440")
    if data.resting_hr is not None and not 20 <= data.resting_hr <= 220:
        raise InputRejectedError("resting_hr must be between 20 and 220")


def upsert_activity(
    session: Session,
    user_id: int,
    day: date,
    data: ActivityInput,
    now: datetime,
) -> ActivityResult:
    """Write that local day's totals. An older updated_at leaves the stored row."""
    require_aware(data.updated_at, "updated_at")
    require_aware(now, "now")
    if data.updated_at > now + CLOCK_SKEW_TOLERANCE:
        raise ClockSkewError(
            f"updated_at {data.updated_at.isoformat()} is more than {CLOCK_SKEW_TOLERANCE} after "
            f"the server time {now.isoformat()}"
        )
    _check(data)
    inserted = session.execute(
        insert(DailyActivity)
        .values(
            user_id=user_id,
            day=day,
            steps=data.steps,
            sleep_minutes=data.sleep_minutes,
            resting_hr=data.resting_hr,
            source=ActivitySource.HEALTH_CONNECT.value,
            created_at=now,
            updated_at=data.updated_at,
        )
        .on_conflict_do_nothing(index_elements=[DailyActivity.user_id, DailyActivity.day])
        .returning(DailyActivity.user_id)
    ).scalar_one_or_none()
    row = session.execute(
        select(DailyActivity)
        .where(DailyActivity.user_id == user_id, DailyActivity.day == day)
        .with_for_update()
        .execution_options(populate_existing=True)
    ).scalar_one()
    if inserted is not None:
        return ActivityResult(row, ActivityStatus.CREATED)
    if row.updated_at >= data.updated_at:
        return ActivityResult(row, ActivityStatus.STALE_IGNORED)
    row.steps = data.steps
    row.sleep_minutes = data.sleep_minutes
    row.resting_hr = data.resting_hr
    row.updated_at = data.updated_at
    session.flush()
    return ActivityResult(row, ActivityStatus.UPDATED)
