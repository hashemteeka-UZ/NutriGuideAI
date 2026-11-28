"""AI consent and quota status (v2 smart assistant)."""

from datetime import datetime

from pydantic import BaseModel

from app.api.schemas.common import with_example


class AiQuota(BaseModel):
    limit: int
    remaining: int

    model_config = with_example({"limit": 30, "remaining": 27})


class AiStatusOut(BaseModel):
    """`enabled` is false when the server has AI turned off or no Gemini key."""

    enabled: bool
    consent_at: datetime | None = None
    age_ok: bool
    chat: AiQuota
    vision: AiQuota
    resets_at: datetime

    model_config = with_example(
        {
            "enabled": True,
            "consent_at": "2026-10-20T08:15:00Z",
            "age_ok": True,
            "chat": {"limit": 30, "remaining": 27},
            "vision": {"limit": 10, "remaining": 10},
            "resets_at": "2026-10-20T22:00:00Z",
        }
    )


class AiConsentOut(BaseModel):
    consent_at: datetime

    model_config = with_example({"consent_at": "2026-10-20T08:15:00Z"})
