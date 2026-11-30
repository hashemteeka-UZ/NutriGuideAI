"""Adaptive calories (v2): the suggestion from logged intake and the weight trend."""

from datetime import date
from typing import Literal

from pydantic import BaseModel

from app.api.schemas.common import with_example

TREND_POINT_EXAMPLE = {"day": "2026-11-20", "weight_kg": 81.4, "trend_kg": 81.62}
ADAPTIVE_EXAMPLE = {
    "status": "SUGGEST",
    "date_from": "2026-11-02",
    "date_to": "2026-11-29",
    "window_days": 28,
    "logged_days": 24,
    "weights": 6,
    "trend": [TREND_POINT_EXAMPLE],
    "mean_intake_kcal": 1950,
    "weight_change_kg": 0.4,
    "estimated_tdee_kcal": 1836,
    "current_tdee_kcal": 2150,
    "current_target_kcal": 1650,
    "proposed_target_kcal": 1500,
    "change_kcal": -150,
}


class TrendPoint(BaseModel):
    day: date
    weight_kg: float | None = None
    trend_kg: float

    model_config = with_example(TREND_POINT_EXAMPLE)


class AdaptiveSuggestionView(BaseModel):
    """SUGGEST carries proposed_target_kcal; every other status leaves the target as it is."""

    status: Literal[
        "INSUFFICIENT_DATA", "UNRELIABLE", "NO_CHANGE", "COOLDOWN", "AT_LIMIT", "SUGGEST"
    ]
    date_from: date
    date_to: date
    window_days: int
    logged_days: int
    weights: int
    trend: list[TrendPoint]
    mean_intake_kcal: int | None = None
    weight_change_kg: float | None = None
    estimated_tdee_kcal: int | None = None
    current_tdee_kcal: int
    current_target_kcal: int
    proposed_target_kcal: int | None = None
    change_kcal: int | None = None
    next_possible_on: date | None = None

    model_config = with_example(ADAPTIVE_EXAMPLE)
