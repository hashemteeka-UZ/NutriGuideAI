"""Dish photo and nutrition-label photo responses (v2 phase C)."""

from typing import Any, Literal, cast

from pydantic import BaseModel, ConfigDict, Field

from app.api.schemas.common import with_example

Confidence = Literal["low", "medium", "high"]
SlotName = Literal["BREAKFAST", "LUNCH", "DINNER", "SNACK"]

NUTRITION_EXAMPLE = {
    "energy_kcal": 320.0,
    "protein_g": 18.0,
    "carbs_g": 22.0,
    "fat_g": 16.0,
    "sodium_mg": 410.0,
    "complete": True,
}
SAFETY_EXAMPLE = {"eligible": True, "codes": []}
ITEM_EXAMPLE = {
    "name_en": "egg",
    "name_ar": "بيض",
    "grams": 100.0,
    "confidence": "medium",
    "ingredient_id": 7,
    "ingredient_label": "بيض",
    "alternatives": [{"ingredient_id": 8, "label": "بياض البيض"}],
}
CANDIDATE_EXAMPLE = {
    "meal_id": 42,
    "name": "شكشوكة",
    "score": 0.82,
    "nutrition": NUTRITION_EXAMPLE,
    "safety": SAFETY_EXAMPLE,
}
MEAL_EXAMPLE = {
    "is_food": True,
    "dish_name_ar": "شكشوكة",
    "dish_name_en": "shakshuka",
    "confidence": "high",
    "items": [ITEM_EXAMPLE],
    "candidates": [CANDIDATE_EXAMPLE],
    "nutrition": NUTRITION_EXAMPLE,
    "safety": SAFETY_EXAMPLE,
    "slot": "LUNCH",
    "model": "gemini-3.8-flash",
}
LABEL_PER100_EXAMPLE: dict[str, float | None] = {
    "energy_kcal": 539.0,
    "protein_g": 6.3,
    "carbs_g": 57.5,
    "sugars_g": 56.3,
    "fat_g": 30.9,
    "sat_fat_g": 10.6,
    "fiber_g": None,
    "salt_g": 0.107,
    "sodium_mg": 42.8,
    "cholesterol_mg": None,
    "potassium_mg": None,
}
LABEL_EXAMPLE = {
    "name": "نوتيلا",
    "is_drink": False,
    "per100": LABEL_PER100_EXAMPLE,
    "model": "gemini-3.8-flash",
}


class NutritionPreview(BaseModel):
    """Totals for the plate. A missing nutrient is null, never zero."""

    model_config = with_example(NUTRITION_EXAMPLE)

    energy_kcal: float | None = None
    protein_g: float | None = None
    carbs_g: float | None = None
    fat_g: float | None = None
    sodium_mg: float | None = None
    complete: bool = False


class SafetyVerdict(BaseModel):
    """Layer 1 rules for this plate or catalog meal. `codes` is empty when it passes."""

    model_config = with_example(SAFETY_EXAMPLE)

    eligible: bool
    codes: list[str]


class IngredientAlternative(BaseModel):
    model_config = with_example({"ingredient_id": 8, "label": "بياض البيض"})

    ingredient_id: int
    label: str


class VisionItem(BaseModel):
    model_config = with_example(ITEM_EXAMPLE)

    name_en: str
    name_ar: str
    grams: float
    confidence: Confidence
    ingredient_id: int | None = None
    ingredient_label: str | None = None
    alternatives: list[IngredientAlternative] = Field(default_factory=list)


class CatalogCandidate(BaseModel):
    model_config = with_example(CANDIDATE_EXAMPLE)

    meal_id: int
    name: str
    score: float
    nutrition: NutritionPreview
    safety: SafetyVerdict


class MealVisionOut(BaseModel):
    """What the photo shows, the catalog matches, and a nutrition preview. `model` answered."""

    model_config = with_example(MEAL_EXAMPLE)

    is_food: bool
    dish_name_ar: str
    dish_name_en: str
    confidence: Confidence
    items: list[VisionItem]
    candidates: list[CatalogCandidate]
    nutrition: NutritionPreview
    safety: SafetyVerdict
    slot: SlotName
    model: str


class LabelPer100(BaseModel):
    """Per 100 g as read from a label. Null means the label did not print it."""

    model_config = ConfigDict(
        extra="ignore",
        json_schema_extra={"example": cast("dict[str, Any]", LABEL_PER100_EXAMPLE)},
    )

    energy_kcal: float | None = None
    protein_g: float | None = None
    carbs_g: float | None = None
    sugars_g: float | None = None
    fat_g: float | None = None
    sat_fat_g: float | None = None
    fiber_g: float | None = None
    salt_g: float | None = None
    sodium_mg: float | None = None
    cholesterol_mg: float | None = None
    potassium_mg: float | None = None


class LabelVisionOut(BaseModel):
    """A label reading for the user to confirm. Saving is a separate call."""

    model_config = with_example(LABEL_EXAMPLE)

    name: str | None = None
    is_drink: bool = False
    per100: LabelPer100
    model: str
