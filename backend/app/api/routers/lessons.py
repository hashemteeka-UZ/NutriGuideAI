"""Daily lessons (v2): today's lesson and the user's progress on it."""

from typing import Annotated, Literal

from fastapi import APIRouter, Depends, Query

from app.api.deps import CurrentUser, DbSession, Now, get_current_user
from app.api.errors import PROBLEM_RESPONSES, error_codes
from app.api.schemas.lessons import (
    LessonCardView,
    LessonProgress,
    LessonQuizView,
    LessonTaskView,
    LessonToday,
    LessonView,
)
from app.services.lessons import LessonOfDay, lesson_of_day, record_progress

router = APIRouter(tags=["lessons"], dependencies=[Depends(get_current_user)])

Lang = Annotated[Literal["ar", "en"], Query()]


def _view(result: LessonOfDay, lang: str) -> LessonToday:
    lesson = result.lesson
    if lesson is None:
        return LessonToday(day=result.day, reason=result.reason.value)
    ar = lang == "ar"
    quiz = lesson.quiz
    row = result.progress
    max_mg = lesson.task_params.get("max_mg")
    return LessonToday(
        day=result.day,
        reason=result.reason.value,
        lesson=LessonView(
            id=lesson.id,
            track=lesson.track.value,
            title=lesson.title_ar if ar else lesson.title_en,
            cards=[
                LessonCardView(text=card.text_ar if ar else card.text_en, icon=card.icon)
                for card in lesson.cards
            ],
            takeaway=lesson.takeaway_ar if ar else lesson.takeaway_en,
            quiz=LessonQuizView(
                question=quiz.question_ar if ar else quiz.question_en,
                options=list(quiz.options_ar if ar else quiz.options_en),
                correct=quiz.correct,
                explain=quiz.explain_ar if ar else quiz.explain_en,
            ),
            task=LessonTaskView(
                type=lesson.task_type.value,
                max_mg=None if max_mg is None else int(max_mg),
                done=result.task_done,
            ),
            source_name=lesson.source_name,
            source_url=lesson.source_url,
            status=lesson.status,
            completed=row is not None and row.completed_at is not None,
            quiz_correct=None if row is None else row.quiz_correct,
        ),
    )


@router.get(
    "/lessons/today",
    response_model=LessonToday,
    responses=PROBLEM_RESPONSES,
    description=(
        "Today's lesson for the user's conditions (GENERAL for none): a data trigger first "
        "(yesterday's sodium over 2,000 mg, or an after-meal glucose of 180 mg/dL or more in "
        "the last 3 days), then a lesson whose quiz was wrong 3 or more days ago, then the next "
        "unread lesson. The same lesson is returned all day. task.done is checked from the "
        "user's own logs and readings.\n" + error_codes("UNAUTHORIZED", "PROFILE_NOT_FOUND")
    ),
)
def get_lesson_today(
    user_id: CurrentUser, session: DbSession, now: Now, lang: Lang = "ar"
) -> LessonToday:
    view = _view(lesson_of_day(session, user_id, now), lang)
    session.commit()
    return view


@router.post(
    "/lessons/{lesson_id}/progress",
    response_model=LessonToday,
    responses=PROBLEM_RESPONSES,
    description=(
        "Marks the lesson finished. quiz_answer (0-2), when given, records whether it was "
        "right; a wrong answer brings the lesson back after 3 days.\n"
        + error_codes("UNAUTHORIZED", "VALIDATION_ERROR", "PROFILE_NOT_FOUND", "LESSON_NOT_FOUND")
    ),
)
def post_lesson_progress(
    lesson_id: str,
    body: LessonProgress,
    user_id: CurrentUser,
    session: DbSession,
    now: Now,
    lang: Lang = "ar",
) -> LessonToday:
    view = _view(record_progress(session, user_id, lesson_id, body.quiz_answer, now), lang)
    session.commit()
    return view
