"""Daily activity upsert: one row per user and day, last write wins."""

from __future__ import annotations

from datetime import date, timedelta

import pytest
from sqlalchemy import func, select
from sqlalchemy.engine import Connection
from sqlalchemy.orm import Session

from app.db.models import DailyActivity
from app.services.daily_activity import ActivityInput, ActivityStatus, upsert_activity
from app.services.weight import ClockSkewError
from tests.builders import make_user_profile
from tests.services.conftest import NOW

DAY = date(2026, 10, 6)
LATER = NOW + timedelta(hours=1)


def test_a_repeated_day_is_idempotent_until_a_newer_write(
    session: Session, integrity_conn: Connection
) -> None:
    user = make_user_profile(integrity_conn)
    first = upsert_activity(session, user, DAY, ActivityInput(4000, 420, 60, NOW), NOW)
    assert first.status is ActivityStatus.CREATED
    same = upsert_activity(session, user, DAY, ActivityInput(4000, 420, 60, NOW), NOW)
    assert same.status is ActivityStatus.STALE_IGNORED
    assert same.row.steps == 4000
    newer = upsert_activity(session, user, DAY, ActivityInput(8100, None, 58, LATER), LATER)
    assert newer.status is ActivityStatus.UPDATED
    assert (newer.row.steps, newer.row.sleep_minutes, newer.row.resting_hr) == (8100, None, 58)
    assert session.execute(select(func.count()).select_from(DailyActivity)).scalar_one() == 1


def test_a_future_device_clock_is_rejected(session: Session, integrity_conn: Connection) -> None:
    user = make_user_profile(integrity_conn)
    ahead = NOW + timedelta(hours=2)
    with pytest.raises(ClockSkewError):
        upsert_activity(session, user, DAY, ActivityInput(1, None, None, ahead), NOW)
    assert session.execute(select(func.count()).select_from(DailyActivity)).scalar_one() == 0
