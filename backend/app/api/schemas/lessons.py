"""Daily lessons (v2): today's lesson in one language, its quiz and its task state."""

from datetime import date
from typing import Literal

from pydantic import BaseModel, Field

from app.api.schemas.common import with_example

LESSON_CARD_EXAMPLE = {
    "text": "توصي منظمة الصحة العالمية البالغين بأقل من 2 غرام صوديوم في اليوم.",
    "icon": "salt",
}
LESSON_QUIZ_EXAMPLE = {
    "question": "كم غرام ملح يقابل حد الصوديوم عند منظمة الصحة العالمية؟",
    "options": ["أقل من 5 غرام", "أقل من 10 غرام", "أقل من 2 غرام"],
    "correct": 0,
    "explain": "أقل من 2 غرام صوديوم تساوي أقل من 5 غرام ملح.",
}
LESSON_TASK_EXAMPLE = {"type": "SODIUM_UNDER", "max_mg": 2000, "done": False}
LESSON_EXAMPLE = {
    "id": "htn_hidden_salt",
    "track": "HYPERTENSION",
    "title": "الملح الذي لا تراه",
    "cards": [LESSON_CARD_EXAMPLE],
    "takeaway": "اجعل صوديوم اليوم أقل من 2,000 mg.",
    "quiz": LESSON_QUIZ_EXAMPLE,
    "task": LESSON_TASK_EXAMPLE,
    "source_name": "WHO guideline on sodium intake for adults and children (2012)",
    "source_url": "https://www.who.int/publications/i/item/9789241504836",
    "status": "draft",
    "completed": False,
}
LESSON_TODAY_EXAMPLE = {"day": "2026-11-30", "reason": "NEXT", "lesson": LESSON_EXAMPLE}


class LessonCardView(BaseModel):
    text: str
    icon: str

    model_config = with_example(LESSON_CARD_EXAMPLE)


class LessonQuizView(BaseModel):
    """The answer is sent so the app can explain at once; nothing depends on hiding it."""

    question: str
    options: list[str]
    correct: int
    explain: str

    model_config = with_example(LESSON_QUIZ_EXAMPLE)


class LessonTaskView(BaseModel):
    type: Literal[
        "LOG_READING_MORNING", "SODIUM_UNDER", "LOG_ALL_MEALS", "WATER_GOAL", "POST_MEAL_GLUCOSE"
    ]
    max_mg: int | None = None
    done: bool

    model_config = with_example(LESSON_TASK_EXAMPLE)


class LessonView(BaseModel):
    id: str
    track: Literal["DIABETES", "HYPERTENSION", "HEART", "GENERAL"]
    title: str
    cards: list[LessonCardView]
    takeaway: str
    quiz: LessonQuizView
    task: LessonTaskView
    source_name: str
    source_url: str
    status: str
    completed: bool
    quiz_correct: bool | None = None

    model_config = with_example(LESSON_EXAMPLE)


class LessonToday(BaseModel):
    """ALL_DONE has no lesson. TODAY means the same lesson was already picked today."""

    day: date
    reason: Literal["TODAY", "TRIGGER", "REVIEW", "NEXT", "ALL_DONE"]
    lesson: LessonView | None = None

    model_config = with_example(LESSON_TODAY_EXAMPLE)


class LessonProgress(BaseModel):
    quiz_answer: int | None = Field(default=None, ge=0, le=2)

    model_config = with_example({"quiz_answer": 0}, forbid_extra=True)
