"""Blood pressure and glucose readings, their category, and observational insights (v2)."""

from datetime import date, datetime
from typing import Literal, Self
from uuid import UUID

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field, model_validator

from app.api.schemas.common import HistoryDateRange, with_example

ReadingKindName = Literal["BLOOD_PRESSURE", "GLUCOSE"]
GlucoseContextName = Literal["FASTING", "BEFORE_MEAL", "AFTER_MEAL_2H", "RANDOM"]
ReadingSourceName = Literal["MANUAL", "HEALTH_CONNECT"]
ReadingCategoryName = Literal[
    "BP_NORMAL",
    "BP_ELEVATED",
    "BP_STAGE_1",
    "BP_STAGE_2",
    "BP_CRISIS",
    "GLUCOSE_LOW",
    "GLUCOSE_BELOW_TARGET",
    "GLUCOSE_IN_TARGET",
    "GLUCOSE_ABOVE_TARGET",
    "GLUCOSE_HIGH",
]

_CLIENT = "22222222-2222-4222-8222-222222222222"

HEALTH_READING_EXAMPLE = {
    "client_uuid": _CLIENT,
    "kind": "BLOOD_PRESSURE",
    "measured_at": "2026-10-20T07:30:00Z",
    "updated_at": "2026-10-20T07:30:00Z",
    "systolic": 134,
    "diastolic": 86,
    "pulse": 72,
    "glucose_mgdl": None,
    "glucose_context": None,
    "note": None,
    "source": "MANUAL",
    "external_id": None,
    "device_name": None,
    "category": "BP_STAGE_1",
    "urgent": False,
    "status": "CREATED",
}


class _ReadingValues(BaseModel):
    model_config = ConfigDict(extra="forbid")

    kind: ReadingKindName
    measured_at: AwareDatetime
    updated_at: AwareDatetime
    systolic: int | None = Field(default=None, ge=60, le=260)
    diastolic: int | None = Field(default=None, ge=30, le=160)
    pulse: int | None = Field(default=None, ge=30, le=220)
    glucose_mgdl: int | None = Field(default=None, ge=20, le=600)
    glucose_context: GlucoseContextName | None = None
    note: str | None = Field(default=None, max_length=200)
    source: ReadingSourceName = "MANUAL"
    external_id: str | None = Field(default=None, min_length=1, max_length=128)
    device_name: str | None = Field(default=None, max_length=120)

    @model_validator(mode="after")
    def fields_match_kind(self) -> Self:
        if self.kind == "BLOOD_PRESSURE":
            if self.systolic is None or self.diastolic is None:
                raise ValueError("a blood-pressure reading needs systolic and diastolic")
            if self.glucose_mgdl is not None or self.glucose_context is not None:
                raise ValueError("a blood-pressure reading has no glucose fields")
        else:
            if self.glucose_mgdl is None or self.glucose_context is None:
                raise ValueError("a glucose reading needs glucose_mgdl and glucose_context")
            if any(v is not None for v in (self.systolic, self.diastolic, self.pulse)):
                raise ValueError("a glucose reading has no blood-pressure fields")
        if (self.source == "HEALTH_CONNECT") != (self.external_id is not None):
            raise ValueError("external_id is required for, and only for, HEALTH_CONNECT")
        return self


class HealthReadingCreate(_ReadingValues):
    client_uuid: UUID


class HealthReadingUpdate(_ReadingValues):
    """The full new values. kind, source and external_id must equal the stored ones."""


class HealthReadingOut(BaseModel):
    client_uuid: UUID
    kind: ReadingKindName
    measured_at: datetime
    updated_at: datetime
    systolic: int | None = None
    diastolic: int | None = None
    pulse: int | None = None
    glucose_mgdl: int | None = None
    glucose_context: GlucoseContextName | None = None
    note: str | None = None
    source: ReadingSourceName
    external_id: str | None = None
    device_name: str | None = None
    category: ReadingCategoryName
    urgent: bool
    status: Literal["CREATED", "UPDATED", "DUPLICATE", "STALE_IGNORED", "DELETED"] | None = None

    model_config = with_example(HEALTH_READING_EXAMPLE)


class HealthReadingRange(HistoryDateRange):
    """Inclusive span of at most 92 local days, optionally one kind."""

    kind: ReadingKindName | None = None


class GroupMeanOut(BaseModel):
    mean: float
    n: int

    model_config = with_example({"mean": 138.5, "n": 6})


class SodiumBloodPressureOut(BaseModel):
    sodium_limit_mg: float
    over_limit: GroupMeanOut
    within_limit: GroupMeanOut

    model_config = with_example(
        {
            "sodium_limit_mg": 2000,
            "over_limit": {"mean": 138.5, "n": 6},
            "within_limit": {"mean": 129.0, "n": 9},
        }
    )


class CarbBandOut(BaseModel):
    carb_min_g: float
    carb_max_g: float
    mean_glucose_mgdl: float
    n: int

    model_config = with_example(
        {"carb_min_g": 20.0, "carb_max_g": 45.5, "mean_glucose_mgdl": 128.3, "n": 5}
    )


class ReadingInsightsOut(BaseModel):
    days: int
    date_from: date
    date_to: date
    blood_pressure: SodiumBloodPressureOut | None = None
    glucose: list[CarbBandOut] | None = None

    model_config = with_example(
        {
            "days": 30,
            "date_from": "2026-09-21",
            "date_to": "2026-10-20",
            "blood_pressure": {
                "sodium_limit_mg": 2000,
                "over_limit": {"mean": 138.5, "n": 6},
                "within_limit": {"mean": 129.0, "n": 9},
            },
            "glucose": None,
        }
    )
