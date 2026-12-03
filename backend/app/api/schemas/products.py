"""Packaged products by barcode and their personal evaluation (v2)."""

from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

from app.api.schemas.common import with_example

LightName = Literal["LOW", "MEDIUM", "HIGH", "UNKNOWN"]
BasisName = Literal["PER_100", "PER_PORTION"]

PER100_EXAMPLE = {
    "energy_kcal": 539.0,
    "protein_g": 6.3,
    "carbs_g": 57.5,
    "sugars_g": 56.3,
    "fat_g": 30.9,
    "sat_fat_g": 10.6,
    "fiber_g": 0.0,
    "salt_g": 0.107,
    "sodium_mg": 42.8,
    "cholesterol_mg": None,
    "potassium_mg": None,
}
LIGHTS_EXAMPLE = {"fat": "HIGH", "saturates": "HIGH", "sugars": "HIGH", "salt": "LOW"}
BASIS_EXAMPLE = {"fat": "PER_100", "saturates": "PER_100", "sugars": "PER_100", "salt": "PER_100"}
REASON_EXAMPLE = {
    "code": "SUGARS_HIGH",
    "nutrient": "sugars",
    "level": "HIGH",
    "condition": "DIABETES_T2",
    "per100": 56.3,
    "basis": "PER_100",
    "per_portion": None,
}
EVALUATION_EXAMPLE = {
    "grade": "D",
    "score": 0.8,
    "lights": LIGHTS_EXAMPLE,
    "reasons": [
        REASON_EXAMPLE,
        {
            "code": "FAT_HIGH",
            "nutrient": "fat",
            "level": "HIGH",
            "condition": None,
            "per100": 30.9,
            "basis": "PER_100",
            "per_portion": None,
        },
        {
            "code": "SATURATES_HIGH",
            "nutrient": "saturates",
            "level": "HIGH",
            "condition": None,
            "per100": 10.6,
            "basis": "PER_100",
            "per_portion": None,
        },
    ],
    "allergen_conflicts": ["MILK"],
    "criteria": "FOOD",
    "light_basis": BASIS_EXAMPLE,
    "grade_reason": None,
    "grade_capped_by": None,
}


class Per100(BaseModel):
    """Per 100 g (100 ml counted as 100 g). None means the label does not say."""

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

    model_config = with_example(PER100_EXAMPLE)


class TrafficLights(BaseModel):
    fat: LightName
    saturates: LightName
    sugars: LightName
    salt: LightName

    model_config = with_example(LIGHTS_EXAMPLE)


class TrafficLightBasis(BaseModel):
    """PER_PORTION: the light is HIGH because of the amount in one large serving."""

    fat: BasisName
    saturates: BasisName
    sugars: BasisName
    salt: BasisName

    model_config = with_example(BASIS_EXAMPLE)


class EvaluationReason(BaseModel):
    """`code` is a text key the app translates; `condition` names why it weighs more."""

    code: str
    nutrient: Literal["fat", "saturates", "sugars", "salt"]
    level: LightName
    condition: str | None = None
    per100: float
    basis: BasisName = "PER_100"
    per_portion: float | None = None

    model_config = with_example(REASON_EXAMPLE)


class ProductEvaluation(BaseModel):
    grade: Literal["A", "B", "C", "D"] | None = None
    score: float | None = None
    lights: TrafficLights
    reasons: list[EvaluationReason]
    allergen_conflicts: list[str]
    criteria: Literal["FOOD", "DRINK"] = "FOOD"
    light_basis: TrafficLightBasis | None = None
    grade_reason: Literal["INSUFFICIENT_DATA"] | None = None
    grade_capped_by: (
        Literal[
            "HIGH_LIGHT",
            "HIGH_CONDITION_NUTRIENT",
            "MEDIUM_CONDITION_NUTRIENT",
            "DRINK_SUGARS_MEDIUM",
        ]
        | None
    ) = None

    model_config = with_example(EVALUATION_EXAMPLE)


class ProductOut(BaseModel):
    barcode: str
    source: Literal["OPEN_FOOD_FACTS", "LABEL_SCAN"]
    name: str | None = None
    name_ar: str | None = None
    brand: str | None = None
    image_url: str | None = None
    serving_g: float | None = None
    per100: Per100
    allergens: list[str]
    nutriscore: Literal["A", "B", "C", "D", "E"] | None = None
    is_drink: bool = False
    fetched_at: datetime
    evaluation: ProductEvaluation

    model_config = with_example(
        {
            "barcode": "3017620422003",
            "source": "OPEN_FOOD_FACTS",
            "name": "Nutella",
            "name_ar": "نوتيلا",
            "brand": "Ferrero",
            "image_url": "https://images.openfoodfacts.org/images/products/301/762/042/2003/front_en.633.400.jpg",
            "serving_g": None,
            "per100": PER100_EXAMPLE,
            "allergens": ["MILK", "SOY", "TREE_NUTS"],
            "nutriscore": "E",
            "is_drink": False,
            "fetched_at": "2026-10-20T08:15:00Z",
            "evaluation": EVALUATION_EXAMPLE,
        }
    )


class Per100In(BaseModel):
    model_config = ConfigDict(extra="forbid")

    energy_kcal: float = Field(ge=0, le=900)
    protein_g: float | None = Field(default=None, ge=0, le=100)
    carbs_g: float | None = Field(default=None, ge=0, le=100)
    sugars_g: float | None = Field(default=None, ge=0, le=100)
    fat_g: float | None = Field(default=None, ge=0, le=100)
    sat_fat_g: float | None = Field(default=None, ge=0, le=100)
    fiber_g: float | None = Field(default=None, ge=0, le=100)
    salt_g: float | None = Field(default=None, ge=0, le=100)
    sodium_mg: float | None = Field(default=None, ge=0, le=40000)
    cholesterol_mg: float | None = Field(default=None, ge=0, le=5000)
    potassium_mg: float | None = Field(default=None, ge=0, le=20000)


class ProductLabel(BaseModel):
    """Values the user confirmed from the package label (read on the phone)."""

    model_config = ConfigDict(extra="forbid")

    name: str | None = Field(default=None, min_length=1, max_length=200)
    brand: str | None = Field(default=None, min_length=1, max_length=200)
    serving_g: float | None = Field(default=None, gt=0, le=2000)
    per100: Per100In
    is_drink: bool = False
