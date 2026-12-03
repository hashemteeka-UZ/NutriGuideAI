"""Assistant chat, feedback and transcription (v2 phase D)."""

from typing import Literal

from pydantic import BaseModel, Field

from app.api.schemas.common import with_example


class ChatMessageIn(BaseModel):
    role: Literal["user", "model"]
    text: str = Field(min_length=1, max_length=2000)


class ChatIn(BaseModel):
    model_config = with_example(
        {"messages": [{"role": "user", "text": "كم الصوديوم المسموح؟"}], "locale": "ar"}
    )
    messages: list[ChatMessageIn] = Field(min_length=1, max_length=8)
    locale: str = "ar"


class FeedbackIn(BaseModel):
    model_config = with_example({"message_id": "m1", "rating": "up"})
    message_id: str = Field(min_length=1, max_length=64)
    rating: Literal["up", "down"]
    reason: str | None = Field(default=None, max_length=64)


class FeedbackOut(BaseModel):
    model_config = with_example({"stored": True})
    stored: bool


class TranscriptOut(BaseModel):
    model_config = with_example({"text": "شن نتعشى"})
    text: str
