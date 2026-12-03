"""Packaged products by barcode (v2): Open Food Facts, label scans, personal grade."""

from typing import Annotated

from fastapi import APIRouter, Depends, Request

from app.api.deps import AppSettings, CurrentUser, DbSession, Now, get_current_user
from app.api.errors import PROBLEM_RESPONSES, error_codes
from app.api.limiting import DEFAULT_RATE_LIMIT, limiter, plan_generation_key
from app.api.schemas.products import ProductLabel, ProductOut
from app.services.off_client import OffClient, get_off_client
from app.services.products import LabelInput, ProductView, lookup_product, save_label

router = APIRouter(tags=["products"], dependencies=[Depends(get_current_user)])

OffClientDep = Annotated[OffClient, Depends(get_off_client)]

_EVALUATION = (
    "evaluation uses the UK FSA front-of-pack thresholds (2016) for fat, saturates, sugars "
    "and salt (LOW 0, MEDIUM 1, HIGH 2 points): criteria is DRINK for Open Food Facts "
    "beverages or a label marked is_drink, else FOOD; a light is HIGH per portion "
    "(light_basis PER_PORTION) when a serving over 100 g (150 ml for drinks) passes the "
    "portion limit. Salt weighs x2 for hypertension, sugars x2 for type 2 diabetes, saturates "
    "x2 and salt x1.5 for heart disease (the largest weight wins). grade is A below 0.2 of the "
    "possible points, B below 0.4, C below 0.6, else D, and only when all four values are "
    "known; otherwise grade is null and grade_reason INSUFFICIENT_DATA. The letter is then "
    "capped so it is never better than the worst relevant light: any HIGH light caps at C "
    "(grade_capped_by HIGH_LIGHT), a HIGH light on a nutrient weighted for a condition caps "
    "at D (HIGH_CONDITION_NUTRIENT), a MEDIUM light on a weighted nutrient caps at B "
    "(MEDIUM_CONDITION_NUTRIENT), and a drink with sugars MEDIUM caps at B for every user "
    "(DRINK_SUGARS_MEDIUM; WHO 2015 counts fruit-juice sugars as free sugars). The reason "
    "names the cap that actually lowered the letter. reasons are the top 3 "
    "by weighted points; allergen_conflicts are the user's avoided allergens on the label. "
)


def product_out(view: ProductView) -> ProductOut:
    product, evaluation = view.product, view.evaluation
    return ProductOut.model_validate(
        {
            "barcode": product.barcode,
            "source": product.source,
            "name": product.name,
            "name_ar": product.name_ar,
            "brand": product.brand,
            "image_url": product.image_url,
            "serving_g": product.serving_g,
            "per100": product.per100,
            "allergens": product.allergens,
            "nutriscore": product.nutriscore,
            "is_drink": product.is_drink,
            "fetched_at": product.fetched_at,
            "evaluation": {
                "grade": evaluation.grade,
                "score": None if evaluation.score is None else float(evaluation.score),
                "lights": {name: light.value for name, light in evaluation.lights.items()},
                "reasons": [
                    {
                        "code": reason.code,
                        "nutrient": reason.nutrient,
                        "level": reason.level.value,
                        "condition": reason.condition,
                        "per100": float(reason.per100),
                        "basis": reason.basis.value,
                        "per_portion": (
                            None if reason.per_portion is None else float(reason.per_portion)
                        ),
                    }
                    for reason in evaluation.reasons
                ],
                "allergen_conflicts": list(evaluation.allergen_conflicts),
                "criteria": evaluation.criteria.value,
                "light_basis": (
                    None
                    if evaluation.light_basis is None
                    else {name: basis.value for name, basis in evaluation.light_basis.items()}
                ),
                "grade_reason": evaluation.grade_reason,
                "grade_capped_by": evaluation.grade_capped_by,
            },
        }
    )


@router.get(
    "/products/{barcode}",
    response_model=ProductOut,
    responses=PROBLEM_RESPONSES,
    description=(
        "A packaged product by EAN/UPC barcode (8 to 14 digits with a valid check digit). The "
        "user's own label scan wins; otherwise the cached Open Food Facts product, refreshed "
        "after 30 days (a stale copy is served when Open Food Facts fails). Nutrition is the "
        "label's per 100 g; salt = sodium x 2.5 when only one is given. PRODUCT_NOT_FOUND when "
        "Open Food Facts has no product or no usable nutrition: scan the label instead. "
        "PRODUCT_LOOKUP_BUSY when this server's share of the Open Food Facts limit "
        "(15 per minute) is used up. "
        + _EVALUATION
        + "\n"
        + error_codes(
            "UNAUTHORIZED",
            "VALIDATION_ERROR",
            "PRODUCT_NOT_FOUND",
            "PRODUCT_LOOKUP_BUSY",
            "PRODUCT_LOOKUP_UNAVAILABLE",
        )
    ),
)
@limiter.limit(DEFAULT_RATE_LIMIT, key_func=plan_generation_key)
def get_product(
    request: Request,
    barcode: str,
    session: DbSession,
    user_id: CurrentUser,
    now: Now,
    client: OffClientDep,
    settings: AppSettings,
) -> ProductOut:
    del request
    view = lookup_product(session, user_id, barcode, now, client, settings.PRODUCT_CACHE_DAYS)
    session.commit()
    return product_out(view)


@router.post(
    "/products/{barcode}/label",
    response_model=ProductOut,
    responses=PROBLEM_RESPONSES,
    description=(
        "Store the label values the user confirmed (read on the phone), for this user only. "
        "Sending it again replaces them. energy_kcal is required. "
        + _EVALUATION
        + "\n"
        + error_codes("UNAUTHORIZED", "VALIDATION_ERROR")
    ),
)
@limiter.limit(DEFAULT_RATE_LIMIT, key_func=plan_generation_key)
def save_product_label(
    request: Request,
    barcode: str,
    body: ProductLabel,
    session: DbSession,
    user_id: CurrentUser,
    now: Now,
) -> ProductOut:
    del request
    label = LabelInput(
        per100=body.per100.model_dump(),
        name=body.name,
        brand=body.brand,
        serving_g=body.serving_g,
        is_drink=body.is_drink,
    )
    view = save_label(session, user_id, barcode, label, now)
    session.commit()
    return product_out(view)
