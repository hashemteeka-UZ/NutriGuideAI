"""Daily lessons (v2): one short lesson a day for the user's conditions, a quiz and a task.

The text is in data/lessons/*.yaml (drafts the team reviews). This module picks the lesson
of the day, records progress in user_lessons, and checks the task from the user's own data:
no number in a task check comes from anywhere but our services.
"""

from __future__ import annotations

from collections.abc import Mapping, Sequence
from dataclasses import dataclass
from datetime import date, datetime, time, timedelta
from decimal import Decimal
from enum import StrEnum
from functools import lru_cache
from pathlib import Path
from typing import Any, Final

import yaml
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.db.models import HealthCondition, UserHealthCondition, UserProfile
from app.db.models.smart import GlucoseContext, HealthReading, ReadingKind, UserLesson
from app.services.adherence import daily_adherence
from app.services.common import zone
from app.services.screening import ProfileNotFoundError
from app.services.water import water_day

LESSONS_DIR: Final = Path(__file__).resolve().parents[2] / "data" / "lessons"

# Spaced repetition: a lesson whose quiz was answered wrong comes back after 3 days.
REVIEW_AFTER_DAYS: Final = 3
# A triggered lesson is not shown again for a week after it was finished.
TRIGGER_QUIET_DAYS: Final = 7
# Triggers. WHO 2012: under 2 g (2,000 mg) sodium a day. ADA: after a meal under 180 mg/dL.
WHO_SODIUM_MG: Final = Decimal(2000)
ADA_AFTER_MEAL_MGDL: Final = 180
GLUCOSE_TRIGGER_DAYS: Final = 3
MORNING_ENDS: Final = time(12, 0)
SODIUM_NUTRIENT: Final = "sodium"


class Track(StrEnum):
    DIABETES = "DIABETES"
    HYPERTENSION = "HYPERTENSION"
    HEART = "HEART"
    GENERAL = "GENERAL"


class TaskType(StrEnum):
    LOG_READING_MORNING = "LOG_READING_MORNING"
    SODIUM_UNDER = "SODIUM_UNDER"
    LOG_ALL_MEALS = "LOG_ALL_MEALS"
    WATER_GOAL = "WATER_GOAL"
    POST_MEAL_GLUCOSE = "POST_MEAL_GLUCOSE"


class Trigger(StrEnum):
    SODIUM_OVER_YESTERDAY = "SODIUM_OVER_YESTERDAY"
    HIGH_POST_MEAL_GLUCOSE = "HIGH_POST_MEAL_GLUCOSE"


class PickReason(StrEnum):
    TODAY = "TODAY"  # already picked earlier today
    TRIGGER = "TRIGGER"
    REVIEW = "REVIEW"
    NEXT = "NEXT"
    ALL_DONE = "ALL_DONE"


TRACK_ORDER: Final = (Track.DIABETES, Track.HYPERTENSION, Track.HEART, Track.GENERAL)


@dataclass(frozen=True)
class LessonCard:
    text_ar: str
    text_en: str
    icon: str


@dataclass(frozen=True)
class Quiz:
    question_ar: str
    question_en: str
    options_ar: tuple[str, ...]
    options_en: tuple[str, ...]
    correct: int
    explain_ar: str
    explain_en: str


@dataclass(frozen=True)
class Lesson:
    id: str
    track: Track
    order: int
    title_ar: str
    title_en: str
    cards: tuple[LessonCard, ...]
    takeaway_ar: str
    takeaway_en: str
    quiz: Quiz
    task_type: TaskType
    task_params: Mapping[str, Any]
    triggers: tuple[Trigger, ...]
    source_name: str
    source_url: str
    status: str


class LessonNotFoundError(LookupError):
    pass


class LessonContentError(ValueError):
    pass


def _lesson(raw: Mapping[str, Any]) -> Lesson:
    cards = tuple(
        LessonCard(card["text_ar"], card["text_en"], card["icon"]) for card in raw["cards"]
    )
    quiz_raw = raw["quiz"]
    quiz = Quiz(
        question_ar=quiz_raw["question_ar"],
        question_en=quiz_raw["question_en"],
        options_ar=tuple(str(option) for option in quiz_raw["options_ar"]),
        options_en=tuple(str(option) for option in quiz_raw["options_en"]),
        correct=int(quiz_raw["correct"]),
        explain_ar=quiz_raw["explain_ar"],
        explain_en=quiz_raw["explain_en"],
    )
    lesson = Lesson(
        id=raw["id"],
        track=Track(raw["track"]),
        order=int(raw["order"]),
        title_ar=raw["title_ar"],
        title_en=raw["title_en"],
        cards=cards,
        takeaway_ar=raw["takeaway_ar"],
        takeaway_en=raw["takeaway_en"],
        quiz=quiz,
        task_type=TaskType(raw["task"]["type"]),
        task_params=dict(raw["task"].get("params") or {}),
        triggers=tuple(Trigger(code) for code in raw.get("triggers") or ()),
        source_name=raw["source_name"],
        source_url=raw["source_url"],
        status=raw["status"],
    )
    if not 3 <= len(cards) <= 5:
        raise LessonContentError(f"{lesson.id}: 3 to 5 cards")
    if not (len(quiz.options_ar) == len(quiz.options_en) == 3 and 0 <= quiz.correct < 3):
        raise LessonContentError(f"{lesson.id}: 3 options and a valid answer")
    return lesson


@lru_cache(maxsize=1)
def load_lessons() -> tuple[Lesson, ...]:
    """Every lesson, in track order then lesson order. Ids are unique."""
    lessons: list[Lesson] = []
    for path in sorted(LESSONS_DIR.glob("*.yaml")):
        for raw in yaml.safe_load(path.read_text(encoding="utf-8")) or ():
            lessons.append(_lesson(raw))
    ids = [lesson.id for lesson in lessons]
    if len(ids) != len(set(ids)):
        raise LessonContentError("duplicate lesson id")
    return tuple(sorted(lessons, key=lambda item: (TRACK_ORDER.index(item.track), item.order)))


def lesson_by_id(lesson_id: str) -> Lesson:
    for lesson in load_lessons():
        if lesson.id == lesson_id:
            return lesson
    raise LessonNotFoundError(lesson_id)


def tracks_for(condition_codes: Sequence[str]) -> tuple[Track, ...]:
    """The user's tracks in TRACK_ORDER, always ending with GENERAL."""
    found: set[Track] = {Track.GENERAL}
    for code in condition_codes:
        if code.startswith("DIABETES"):
            found.add(Track.DIABETES)
        elif code == "HYPERTENSION":
            found.add(Track.HYPERTENSION)
        elif code.startswith("HEART"):
            found.add(Track.HEART)
    return tuple(track for track in TRACK_ORDER if track in found)


# --- task and trigger checks on the user's data --------------------------------------------


def _local_day_bounds(day: date, timezone: str) -> tuple[datetime, datetime]:
    tz = zone(timezone)
    start = datetime.combine(day, time.min, tzinfo=tz)
    return start, start + timedelta(days=1)


def _readings(
    session: Session, user_id: int, start: datetime, end: datetime, kind: ReadingKind
) -> list[HealthReading]:
    return list(
        session.scalars(
            select(HealthReading).where(
                HealthReading.user_id == user_id,
                HealthReading.kind == kind,
                HealthReading.measured_at >= start,
                HealthReading.measured_at < end,
                HealthReading.deleted_at.is_(None),
            )
        ).all()
    )


def task_done(session: Session, user_id: int, lesson: Lesson, day: date, timezone: str) -> bool:
    """Whether the lesson's task is met by the user's own data on that local day."""
    start, end = _local_day_bounds(day, timezone)
    if lesson.task_type is TaskType.LOG_READING_MORNING:
        noon = datetime.combine(day, MORNING_ENDS, tzinfo=zone(timezone))
        return bool(_readings(session, user_id, start, noon, ReadingKind.BLOOD_PRESSURE))
    if lesson.task_type is TaskType.POST_MEAL_GLUCOSE:
        return any(
            reading.glucose_context == GlucoseContext.AFTER_MEAL_2H
            for reading in _readings(session, user_id, start, end, ReadingKind.GLUCOSE)
        )
    if lesson.task_type is TaskType.WATER_GOAL:
        total, goal, _logs = water_day(session, user_id, day)
        return goal.goal_ml is not None and total >= goal.goal_ml
    adherence = daily_adherence(session, user_id, day)
    if lesson.task_type is TaskType.SODIUM_UNDER:
        sodium = adherence.totals.get(SODIUM_NUTRIENT)
        limit = Decimal(str(lesson.task_params["max_mg"]))
        # Unknown sodium on any log leaves the total unknown: never counted as met.
        return adherence.log_count > 0 and sodium is not None and sodium <= limit
    # LOG_ALL_MEALS: every planned item of the day has a log.
    return 0 < adherence.plan_items_total == adherence.plan_items_consumed


def active_triggers(
    session: Session, user_id: int, today: date, timezone: str
) -> frozenset[Trigger]:
    found: set[Trigger] = set()
    yesterday = daily_adherence(session, user_id, today - timedelta(days=1))
    sodium = yesterday.totals.get(SODIUM_NUTRIENT)
    if yesterday.log_count and sodium is not None and sodium > WHO_SODIUM_MG:
        found.add(Trigger.SODIUM_OVER_YESTERDAY)
    start, _ = _local_day_bounds(today - timedelta(days=GLUCOSE_TRIGGER_DAYS), timezone)
    _, end = _local_day_bounds(today, timezone)
    if any(
        reading.glucose_context == GlucoseContext.AFTER_MEAL_2H
        and reading.glucose_mgdl is not None
        and reading.glucose_mgdl >= ADA_AFTER_MEAL_MGDL
        for reading in _readings(session, user_id, start, end, ReadingKind.GLUCOSE)
    ):
        found.add(Trigger.HIGH_POST_MEAL_GLUCOSE)
    return frozenset(found)


# --- selection and progress ----------------------------------------------------------------


@dataclass(frozen=True)
class LessonOfDay:
    lesson: Lesson | None
    reason: PickReason
    day: date
    progress: UserLesson | None
    task_done: bool


def _profile(session: Session, user_id: int) -> UserProfile:
    profile = session.get(UserProfile, user_id)
    if profile is None:
        raise ProfileNotFoundError(f"user {user_id} has no user_profiles row")
    return profile


def _condition_codes(session: Session, user_id: int) -> list[str]:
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


def pick_lesson(
    lessons: Sequence[Lesson],
    tracks: Sequence[Track],
    rows: Mapping[str, UserLesson],
    triggers: frozenset[Trigger],
    today: date,
) -> tuple[Lesson | None, PickReason]:
    """Pure selection: today's pick, a trigger, a due review, then the next unread lesson."""
    for lesson in lessons:
        row = rows.get(lesson.id)
        if row is not None and row.shown_on == today:
            return lesson, PickReason.TODAY
    for lesson in lessons:
        if not set(lesson.triggers) & triggers:
            continue
        row = rows.get(lesson.id)
        if row is None or row.completed_at is None:
            return lesson, PickReason.TRIGGER
        if row.completed_at.date() + timedelta(days=TRIGGER_QUIET_DAYS) <= today:
            return lesson, PickReason.TRIGGER
    mine = [lesson for lesson in lessons if lesson.track in tracks]
    for lesson in mine:
        row = rows.get(lesson.id)
        if (
            row is not None
            and row.quiz_correct is False
            and row.completed_at is not None
            and row.completed_at.date() + timedelta(days=REVIEW_AFTER_DAYS) <= today
        ):
            return lesson, PickReason.REVIEW
    for lesson in mine:
        if lesson.id not in rows:
            return lesson, PickReason.NEXT
    return None, PickReason.ALL_DONE


def _rows(session: Session, user_id: int) -> dict[str, UserLesson]:
    return {
        row.lesson_id: row
        for row in session.scalars(select(UserLesson).where(UserLesson.user_id == user_id)).all()
    }


def lesson_of_day(session: Session, user_id: int, now: datetime) -> LessonOfDay:
    """Picks (and records as shown) today's lesson, and marks its task when it is met."""
    profile = _profile(session, user_id)
    today = now.astimezone(zone(profile.timezone)).date()
    rows = _rows(session, user_id)
    tracks = tracks_for(_condition_codes(session, user_id))
    triggers = active_triggers(session, user_id, today, profile.timezone)
    lesson, reason = pick_lesson(load_lessons(), tracks, rows, triggers, today)
    if lesson is None:
        return LessonOfDay(None, reason, today, None, False)
    row = rows.get(lesson.id)
    if row is None:
        row = UserLesson(user_id=user_id, lesson_id=lesson.id, shown_on=today)
        session.add(row)
    elif row.shown_on != today:
        # Shown again (a review or a trigger): today's task starts fresh.
        row.shown_on = today
        row.task_done_at = None
    done = row.task_done_at is not None
    if not done and task_done(session, user_id, lesson, today, profile.timezone):
        row.task_done_at = now
        done = True
    session.flush()
    return LessonOfDay(lesson, reason, today, row, done)


def record_progress(
    session: Session, user_id: int, lesson_id: str, quiz_answer: int | None, now: datetime
) -> LessonOfDay:
    """Marks the lesson finished; the quiz answer, when given, sets quiz_correct."""
    lesson = lesson_by_id(lesson_id)
    profile = _profile(session, user_id)
    today = now.astimezone(zone(profile.timezone)).date()
    row = session.get(UserLesson, (user_id, lesson_id), with_for_update=True)
    if row is None:
        row = UserLesson(user_id=user_id, lesson_id=lesson_id, shown_on=today)
        session.add(row)
    row.completed_at = now
    if quiz_answer is not None:
        row.quiz_correct = quiz_answer == lesson.quiz.correct
    done = row.task_done_at is not None
    if (
        not done
        and row.shown_on == today
        and task_done(session, user_id, lesson, today, profile.timezone)
    ):
        row.task_done_at = now
        done = True
    session.flush()
    return LessonOfDay(lesson, PickReason.TODAY, today, row, done)
