"""Weight measurements and the target status they may trigger (I.6)."""

from datetime import date
from typing import Literal, Self

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field, model_validator

from app.api.schemas.common import with_example

WEIGHT_OUT_EXAMPLE = {
    "measured_on": "2026-10-20",
    "weight_kg": 82.5,
    "status": "UPDATED",
    "target_status": "NOT_TRIGGERED",
    "new_target_id": None,
    "goal_reached": False,
}

WEIGHT_POINT_EXAMPLE = {"measured_on": "2026-10-20", "weight_kg": 82.5}


class WeightUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    weight_kg: float = Field(ge=20, le=400)
    updated_at: AwareDatetime
    source: Literal["MANUAL", "HEALTH_CONNECT"] = "MANUAL"
    external_id: str | None = Field(default=None, min_length=1, max_length=128)
    device_name: str | None = Field(default=None, max_length=120)

    @model_validator(mode="after")
    def device_id(self) -> Self:
        if (self.source == "HEALTH_CONNECT") != (self.external_id is not None):
            raise ValueError("external_id is required for, and only for, HEALTH_CONNECT")
        return self


class WeightOut(BaseModel):
    measured_on: date
    weight_kg: float
    status: Literal["CREATED", "UPDATED", "STALE_IGNORED"]
    target_status: Literal[
        "NOT_TRIGGERED", "NO_CURRENT_TARGET", "CREATED", "INELIGIBLE", "GOAL_INVALID"
    ]
    new_target_id: int | None = None
    goal_reached: bool

    model_config = with_example(WEIGHT_OUT_EXAMPLE)


class WeightPoint(BaseModel):
    measured_on: date
    weight_kg: float

    model_config = with_example(WEIGHT_POINT_EXAMPLE)
