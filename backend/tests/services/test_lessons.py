"""Daily lessons (v2): content rules, pure selection, then the database checks."""

from __future__ import annotations

from datetime import UTC, date, datetime, timedelta
from pathlib import Path
from types import SimpleNamespace
from typing import Any

import pytest
from sqlalchemy import select
from sqlalchemy.engine import Connection
from sqlalchemy.orm import Session

from app.db.models import HealthCondition
from app.services.consumption import SNAPSHOT_NUTRIENTS_KEY
from app.services.lessons import (
    LessonNotFoundError,
    PickReason,
    TaskType,
    Track,
    Trigger,
    lesson_by_id,
    lesson_of_day,
    load_lessons,
    pick_lesson,
    record_progress,
    tracks_for,
)
from tests.builders import (
    make_consumption_log,
    make_health_condition,
    make_health_reading,
    make_user_health_condition,
    make_user_profile,
)

TODAY = date(2026, 11, 30)
NOW = datetime(2026, 11, 30, 9, 0, tzinfo=UTC)  # 11:00 in Tripoli
EMOJI = Path(__file__).resolve().parents[3] / "mobile" / "assets" / "emoji"
ALLOWED_SOURCES = {
    "WHO guideline on sodium intake for adults and children (2012)",
    "WHO guideline on sugars intake for adults and children (2015)",
    "2017 ACC/AHA Guideline for the Prevention, Detection, Evaluation, and Management of "
    "High Blood Pressure in Adults",
    "American Diabetes Association Standards of Care — glycemic targets",
    "NHLBI DASH Eating Plan",
    "Dietary Guidelines for Americans, 2020\u20132025",
}


# --- content ----------------------------------------------------------------------------


def test_eight_draft_lessons_two_per_track_from_the_allowed_sources() -> None:
    lessons = load_lessons()
    assert len(lessons) == 8
    for track in Track:
        assert len([lesson for lesson in lessons if lesson.track is track]) == 2
    for lesson in lessons:
        assert lesson.status == "draft"
        assert lesson.source_name in ALLOWED_SOURCES, lesson.id
        assert lesson.source_url.startswith("https://")
        assert 3 <= len(lesson.cards) <= 5
        for card in lesson.cards:
            assert (EMOJI / f"{card.icon}.svg").is_file(), card.icon
        if lesson.task_type is TaskType.SODIUM_UNDER:
            assert int(lesson.task_params["max_mg"]) in {2000, 2300}


def test_lesson_by_id_and_unknown_id() -> None:
    assert lesson_by_id("htn_hidden_salt").triggers == (Trigger.SODIUM_OVER_YESTERDAY,)
    with pytest.raises(LessonNotFoundError):
        lesson_by_id("nope")


def test_tracks_follow_the_three_conditions_and_always_end_general() -> None:
    assert tracks_for([]) == (Track.GENERAL,)
    assert tracks_for(["HEART_DISEASE", "DIABETES_T2"]) == (
        Track.DIABETES,
        Track.HEART,
        Track.GENERAL,
    )
    assert tracks_for(["HYPERTENSION"]) == (Track.HYPERTENSION, Track.GENERAL)


# --- pure selection -------------------------------------------------------------------------


def _row(shown: date, completed: date | None = None, correct: bool | None = None) -> Any:
    completed_at = (
        None
        if completed is None
        else datetime(completed.year, completed.month, completed.day, 8, tzinfo=UTC)
    )
    return SimpleNamespace(shown_on=shown, completed_at=completed_at, quiz_correct=correct)


def test_pick_order_today_trigger_review_next_done() -> None:
    lessons = load_lessons()
    tracks = (Track.HYPERTENSION, Track.GENERAL)
    none: frozenset[Trigger] = frozenset()

    first, reason = pick_lesson(lessons, tracks, {}, none, TODAY)
    assert (first.id if first else None, reason) == ("htn_hidden_salt", PickReason.NEXT)

    same, reason = pick_lesson(lessons, tracks, {"htn_know_your_numbers": _row(TODAY)}, none, TODAY)
    assert (same.id if same else None, reason) == ("htn_know_your_numbers", PickReason.TODAY)

    # A diabetes trigger reaches a user without diabetes too.
    trig, reason = pick_lesson(
        lessons, tracks, {}, frozenset({Trigger.HIGH_POST_MEAL_GLUCOSE}), TODAY
    )
    assert (trig.id if trig else None, reason) == ("dm_post_meal_glucose", PickReason.TRIGGER)

    wrong = {"htn_hidden_salt": _row(TODAY - timedelta(days=3), TODAY - timedelta(days=3), False)}
    review, reason = pick_lesson(lessons, tracks, wrong, none, TODAY)
    assert (review.id if review else None, reason) == ("htn_hidden_salt", PickReason.REVIEW)
    early = {"htn_hidden_salt": _row(TODAY - timedelta(days=2), TODAY - timedelta(days=2), False)}
    nxt, reason = pick_lesson(lessons, tracks, early, none, TODAY)
    assert (nxt.id if nxt else None, reason) == ("htn_know_your_numbers", PickReason.NEXT)

    past = TODAY - timedelta(days=1)
    seen = {lesson.id: _row(past, past, True) for lesson in lessons if lesson.track in tracks}
    done, reason = pick_lesson(lessons, tracks, seen, none, TODAY)
    assert (done, reason) == (None, PickReason.ALL_DONE)


def test_a_finished_trigger_lesson_waits_a_week() -> None:
    lessons = load_lessons()
    trigger = frozenset({Trigger.SODIUM_OVER_YESTERDAY})
    recent = {"htn_hidden_salt": _row(TODAY - timedelta(days=2), TODAY - timedelta(days=2), True)}
    lesson, reason = pick_lesson(lessons, (Track.GENERAL,), recent, trigger, TODAY)
    assert (lesson.id if lesson else None, reason) == ("gen_water_first", PickReason.NEXT)
    old = {"htn_hidden_salt": _row(TODAY - timedelta(days=7), TODAY - timedelta(days=7), True)}
    lesson, reason = pick_lesson(lessons, (Track.GENERAL,), old, trigger, TODAY)
    assert (lesson.id if lesson else None, reason) == ("htn_hidden_salt", PickReason.TRIGGER)


# --- database ---------------------------------------------------------------------------


def _user(conn: Connection, session: Session, *codes: str) -> int:
    user = make_user_profile(conn, timezone="Africa/Tripoli")
    for code in codes:
        found = session.scalar(
            select(HealthCondition.condition_id).where(HealthCondition.code == code)
        )
        condition = found if found is not None else make_health_condition(conn, code=code)
        make_user_health_condition(conn, user_id=user, condition_id=condition)
    return user


def _sodium_log(conn: Connection, user: int, day: date, mg: int) -> None:
    make_consumption_log(
        conn,
        user_id=user,
        log_date=day,
        consumed_at=datetime(day.year, day.month, day.day, 10, tzinfo=UTC),
        nutrients_snapshot={SNAPSHOT_NUTRIENTS_KEY: {"sodium": str(mg)}},
    )


def test_the_lesson_stays_the_same_all_day(
    slice_session: Session, integrity_conn: Connection
) -> None:
    user = _user(integrity_conn, slice_session, "HYPERTENSION")
    first = lesson_of_day(slice_session, user, NOW)
    again = lesson_of_day(slice_session, user, NOW + timedelta(hours=3))
    assert first.lesson is not None and again.lesson is not None
    assert (first.lesson.id, first.reason) == ("htn_hidden_salt", PickReason.NEXT)
    assert (again.lesson.id, again.reason) == ("htn_hidden_salt", PickReason.TODAY)


def test_salty_yesterday_triggers_the_hidden_salt_lesson_and_its_task(
    slice_session: Session, integrity_conn: Connection
) -> None:
    user = _user(integrity_conn, slice_session)  # no condition: GENERAL track
    _sodium_log(integrity_conn, user, TODAY - timedelta(days=1), 2600)
    result = lesson_of_day(slice_session, user, NOW)
    assert result.lesson is not None
    assert (result.lesson.id, result.reason) == ("htn_hidden_salt", PickReason.TRIGGER)
    assert result.task_done is False

    _sodium_log(integrity_conn, user, TODAY, 1500)
    assert lesson_of_day(slice_session, user, NOW).task_done is True  # 1,500 <= 2,000

    over = record_progress(slice_session, user, "htn_hidden_salt", 0, NOW)
    assert over.progress is not None and over.progress.quiz_correct is True


def test_a_wrong_quiz_comes_back_after_three_days(
    slice_session: Session, integrity_conn: Connection
) -> None:
    user = _user(integrity_conn, slice_session, "HYPERTENSION")
    lesson_of_day(slice_session, user, NOW)
    record_progress(slice_session, user, "htn_hidden_salt", 2, NOW)  # wrong

    tomorrow = lesson_of_day(slice_session, user, NOW + timedelta(days=1))
    assert tomorrow.lesson is not None and tomorrow.lesson.id == "htn_know_your_numbers"
    record_progress(slice_session, user, "htn_know_your_numbers", 1, NOW + timedelta(days=1))

    later = lesson_of_day(slice_session, user, NOW + timedelta(days=3))
    assert later.lesson is not None
    assert (later.lesson.id, later.reason) == ("htn_hidden_salt", PickReason.REVIEW)


def test_a_morning_blood_pressure_reading_completes_the_task(
    slice_session: Session, integrity_conn: Connection
) -> None:
    user = _user(integrity_conn, slice_session, "HYPERTENSION")
    lesson_of_day(slice_session, user, NOW)
    record_progress(slice_session, user, "htn_hidden_salt", 0, NOW)
    day2 = NOW + timedelta(days=1)
    assert lesson_of_day(slice_session, user, day2).task_done is False

    # 14:00 in Tripoli is not morning.
    make_health_reading(integrity_conn, user_id=user, measured_at=day2 + timedelta(hours=3))
    assert lesson_of_day(slice_session, user, day2 + timedelta(hours=4)).task_done is False
    make_health_reading(integrity_conn, user_id=user, measured_at=day2 - timedelta(hours=2))
    result = lesson_of_day(slice_session, user, day2 + timedelta(hours=4))
    assert result.lesson is not None and result.lesson.id == "htn_know_your_numbers"
    assert result.task_done is True
