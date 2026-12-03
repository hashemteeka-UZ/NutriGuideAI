"""Health Connect daily totals (v2)."""

from datetime import date
from typing import Literal

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field

from app.api.schemas.common import with_example

ACTIVITY_EXAMPLE = {
    "day": "2026-10-20",
    "steps": 6400,
    "sleep_minutes": 430,
    "resting_hr": 62,
    "source": "HEALTH_CONNECT",
    "status": "UPDATED",
    "updated_at": "2026-10-20T21:00:00Z",
}


class ActivityPut(BaseModel):
    """Replace that day's totals. Null leaves a metric unknown, not zero."""

    model_config = ConfigDict(extra="forbid")

    steps: int | None = Field(default=None, ge=0)
    sleep_minutes: int | None = Field(default=None, ge=0, le=1440)
    resting_hr: int | None = Field(default=None, ge=20, le=220)
    updated_at: AwareDatetime
    source: Literal["HEALTH_CONNECT"] = "HEALTH_CONNECT"


class ActivityOut(BaseModel):
    day: date
    steps: int | None
    sleep_minutes: int | None
    resting_hr: int | None
    source: Literal["HEALTH_CONNECT"]
    status: Literal["CREATED", "UPDATED", "STALE_IGNORED"]
    updated_at: AwareDatetime

    model_config = with_example(ACTIVITY_EXAMPLE)
