"""Products by barcode (v2): OFF parsing, cache, label scans, FSA-based personal evaluation."""

from __future__ import annotations

from datetime import timedelta
from decimal import Decimal

import httpx
import pytest
from sqlalchemy import func, select
from sqlalchemy.engine import Connection
from sqlalchemy.orm import Session

from app.core.config import Settings
from app.db.models import Allergen, ProductCache
from app.services.common import InputRejectedError
from app.services.off_client import (
    OFF_FIELDS,
    HttpOffClient,
    ProductLookupBusyError,
    ProductLookupUnavailableError,
    TokenBucket,
)
from app.services.products import (
    INSUFFICIENT_DATA,
    Basis,
    Criteria,
    InvalidBarcodeError,
    LabelInput,
    Light,
    ProductNotFoundError,
    evaluate_product,
    lookup_product,
    normalise_nutrition,
    product_for_log,
    save_label,
    validate_barcode,
)
from tests.builders import (
    make_allergen,
    make_health_condition,
    make_user_allergen_pref,
    make_user_health_condition,
    make_user_profile,
)
from tests.off_fixtures import (
    ARABIC_SPREAD,
    COLA,
    MUESLI,
    NO_NUTRITION,
    NOT_FOUND,
    NUTELLA,
    FixtureOffClient,
    response,
)
from tests.services.conftest import NOW

CACHE_DAYS = 30


def per100(
    fat: float | None, sat: float | None, sugars: float | None, salt: float | None
) -> dict[str, float | None]:
    return {"fat_g": fat, "sat_fat_g": sat, "sugars_g": sugars, "salt_g": salt}


# --- barcode ----------------------------------------------------------------------------------


@pytest.mark.parametrize(
    "barcode", [NUTELLA, "96385074", "036000291452", "12345670", "00000000000000"]
)
def test_valid_ean_and_upc_barcodes_pass(barcode: str) -> None:
    assert validate_barcode(barcode) == barcode


@pytest.mark.parametrize(
    "barcode", ["3017620422004", "1234567", "123456789012345", "30176204220a3", "٣٠١٧٦٢٠٤٢٢٠٠٣", ""]
)
def test_invalid_barcodes_are_rejected(barcode: str) -> None:
    with pytest.raises(InvalidBarcodeError):
        validate_barcode(barcode)


# --- OFF v3.6 normalisation -------------------------------------------------------------------


def test_nutella_is_normalised_per_100_g_without_estimates() -> None:
    values = normalise_nutrition(response("found_nutella.json")["product"])
    assert values == {
        "energy_kcal": 539.0,
        "protein_g": 6.3,
        "carbs_g": 57.5,
        "sugars_g": 56.3,
        "fat_g": 30.9,
        "sat_fat_g": 10.6,
        "fiber_g": 0.0,
        "salt_g": 0.107,
        "sodium_mg": 42.8,
    }  # cholesterol and potassium are OFF estimates and are dropped


def test_missing_values_stay_missing_and_salt_follows_sodium() -> None:
    muesli = normalise_nutrition(response("found_partial_muesli.json")["product"])
    assert "salt_g" not in muesli and "sodium_mg" not in muesli
    only_sodium = {
        "nutrition": {
            "aggregated_set": {
                "nutrients": {
                    "energy": {"unit": "kJ", "value": 418.4, "source_per": "100g"},
                    "sodium": {"unit": "mg", "value": 400, "source_per": "100g"},
                    "sugars": {"unit": "g", "value": 6, "source_per": "serving"},
                }
            }
        },
        "serving_quantity": 30,
    }
    assert normalise_nutrition(only_sodium) == {
        "energy_kcal": 100.0,
        "sodium_mg": 400.0,
        "salt_g": 1.0,
        "sugars_g": 20.0,
    }


# --- FSA evaluation ---------------------------------------------------------------------------


@pytest.mark.parametrize(
    ("is_drink", "nutrient", "key", "low", "high"),
    [
        (False, "fat", "fat_g", 3, 17.5),
        (False, "saturates", "sat_fat_g", 1.5, 5),
        (False, "sugars", "sugars_g", 5, 22.5),
        (False, "salt", "salt_g", 0.3, 1.5),
        (True, "fat", "fat_g", 1.5, 8.75),
        (True, "saturates", "sat_fat_g", 0.75, 2.5),
        (True, "sugars", "sugars_g", 2.5, 11.25),
        (True, "salt", "salt_g", 0.3, 0.75),
    ],
)
def test_fsa_traffic_light_boundaries(
    is_drink: bool, nutrient: str, key: str, low: float, high: float
) -> None:
    def light(value: float) -> Light:
        return evaluate_product({key: value}, [], [], [], is_drink=is_drink).lights[nutrient]

    assert light(low) is Light.LOW
    assert light(low + 0.001) is Light.MEDIUM
    assert light(high) is Light.MEDIUM
    assert light(high + 0.001) is Light.HIGH
    assert evaluate_product({}, [], [], []).lights[nutrient] is Light.UNKNOWN


def test_grade_bands_follow_the_weighted_score() -> None:
    def grade(
        fat: float, sat: float, sugars: float, salt: float
    ) -> tuple[str | None, Decimal | None]:
        result = evaluate_product(per100(fat, sat, sugars, salt), [], [], [])
        return result.grade, result.score

    assert grade(1, 1, 1, 0.1) == ("A", Decimal("0.000"))
    assert grade(10, 1, 1, 0.1) == ("A", Decimal("0.125"))  # 1 of 8 points, still < 0.2
    assert grade(10, 3, 1, 0.1) == ("B", Decimal("0.250"))
    assert grade(20, 3, 10, 0.1) == ("C", Decimal("0.500"))
    assert grade(20, 6, 10, 0.1) == ("D", Decimal("0.625"))
    assert evaluate_product({}, [], [], []).grade is None


def test_grade_caps_never_look_better_than_the_worst_light() -> None:
    """WHO 2015: sugars in fruit juice are free sugars, so a sugary drink is not an A."""
    juice = per100(0, 0, 10.5, 0.02)
    plain = evaluate_product(juice, [], [], [], is_drink=True)
    assert (plain.grade, plain.grade_capped_by) == ("B", "DRINK_SUGARS_MEDIUM")
    diabetic = evaluate_product(juice, ["DIABETES_T2"], [], [], is_drink=True)
    assert diabetic.grade == "B"

    cola = evaluate_product(per100(0, 0, 9, 0), [], [], [], is_drink=True, serving_g=330)
    assert (cola.lights["sugars"], cola.grade, cola.grade_capped_by) == (
        Light.HIGH,
        "C",
        "HIGH_LIGHT",
    )
    cola_diabetic = evaluate_product(
        per100(0, 0, 9, 0), ["DIABETES_T2"], [], [], is_drink=True, serving_g=330
    )
    assert (cola_diabetic.grade, cola_diabetic.grade_capped_by) == ("D", "HIGH_CONDITION_NUTRIENT")

    nutella = evaluate_product(per100(30.9, 10.6, 56.3, 0.107), [], [], [])
    assert (nutella.grade, nutella.grade_capped_by) == ("D", None)
    untouched = evaluate_product(per100(1, 1, 1, 0.1), [], [], [])
    assert (untouched.grade, untouched.grade_capped_by) == ("A", None)


def test_hypertension_doubles_salt() -> None:
    values = per100(1, 1, 1, 1.0)  # only salt is MEDIUM
    plain = evaluate_product(values, [], [], [])
    htn = evaluate_product(values, ["HYPERTENSION"], [], [])
    assert plain.score == Decimal("0.125")
    assert htn.score == Decimal("0.200")  # 2 of 10
    assert htn.grade == "B"
    assert htn.reasons[0].code == "SALT_MEDIUM"
    assert htn.reasons[0].condition == "HYPERTENSION"


def test_diabetes_doubles_sugars() -> None:
    values = per100(1, 1, 30, 0.1)
    result = evaluate_product(values, ["DIABETES_T2"], [], [])
    assert result.score == Decimal("0.400")  # 4 of 10
    assert result.grade == "D"  # HIGH sugars on a weighted nutrient caps C at D
    assert result.grade_capped_by == "HIGH_CONDITION_NUTRIENT"
    assert (result.reasons[0].code, result.reasons[0].condition) == ("SUGARS_HIGH", "DIABETES_T2")


def test_heart_disease_weighs_saturates_and_salt() -> None:
    values = per100(1, 10, 1, 1.0)
    result = evaluate_product(values, ["HEART_DISEASE"], [], [])
    assert result.score == Decimal("0.500")  # (2x2 + 1.5x1) / (2 + 4 + 2 + 3)
    assert [(r.code, r.condition) for r in result.reasons[:2]] == [
        ("SATURATES_HIGH", "HEART_DISEASE"),
        ("SALT_MEDIUM", "HEART_DISEASE"),
    ]


def test_several_conditions_take_the_largest_weight() -> None:
    values = per100(1, 10, 1, 1.0)
    result = evaluate_product(values, ["HEART_DISEASE", "HYPERTENSION"], [], [])
    assert result.score == Decimal("0.500")  # (2x2 + 2x1) / (2 + 4 + 2 + 4)
    salt = next(r for r in result.reasons if r.nutrient == "salt")
    assert salt.condition == "HYPERTENSION"


def test_reasons_are_the_top_three_by_weighted_points() -> None:
    result = evaluate_product(per100(20, 10, 30, 2), ["DIABETES_T2"], [], [])
    assert [r.code for r in result.reasons] == ["SUGARS_HIGH", "FAT_HIGH", "SATURATES_HIGH"]


def test_no_grade_unless_all_four_lights_are_known() -> None:
    partial = evaluate_product(per100(38, 12, None, 0.146), [], [], [])
    assert partial.lights["sugars"] is Light.UNKNOWN
    assert (partial.grade, partial.score, partial.grade_reason) == (None, None, INSUFFICIENT_DATA)
    assert [r.code for r in partial.reasons] == ["FAT_HIGH", "SATURATES_HIGH", "SALT_LOW"]
    only_salt = evaluate_product({"salt_g": 0.1}, [], [], [])
    assert (only_salt.grade, only_salt.grade_reason) == (None, INSUFFICIENT_DATA)
    complete = evaluate_product(per100(38, 12, 1, 0.146), [], [], [])
    assert (complete.grade, complete.score, complete.grade_reason) == ("C", Decimal("0.500"), None)


def test_criteria_follow_the_drink_flag() -> None:
    values = per100(1, 0.5, 10, 0.1)
    food = evaluate_product(values, [], [], [])
    drink = evaluate_product(values, [], [], [], is_drink=True)
    assert (food.criteria, food.lights["sugars"]) == (Criteria.FOOD, Light.MEDIUM)
    assert (drink.criteria, drink.lights["sugars"]) == (Criteria.DRINK, Light.MEDIUM)
    assert drink.lights["fat"] is Light.LOW
    assert (
        evaluate_product(per100(1, 0.5, 12, 0.1), [], [], [], is_drink=True).lights["sugars"]
        is Light.HIGH
    )


@pytest.mark.parametrize(
    ("is_drink", "values", "serving", "nutrient", "light", "basis"),
    [
        # food: the per-portion criteria start above 100 g
        (False, per100(1, 1, 26.9, 0.1), 100, "sugars", Light.HIGH, Basis.PER_100),
        (False, per100(1, 1, 26.9, 0.1), 101, "sugars", Light.HIGH, Basis.PER_PORTION),
        (False, per100(1, 1, 20, 0.1), 135, "sugars", Light.MEDIUM, Basis.PER_100),  # 27.0 g
        (False, per100(1, 1, 20, 0.1), 136, "sugars", Light.HIGH, Basis.PER_PORTION),  # 27.2 g
        (False, per100(15, 1, 1, 0.1), 141, "fat", Light.HIGH, Basis.PER_PORTION),  # 21.15 g
        (False, per100(1, 4.5, 1, 0.1), 134, "saturates", Light.HIGH, Basis.PER_PORTION),
        (False, per100(1, 1, 1, 1.2), 151, "salt", Light.HIGH, Basis.PER_PORTION),  # 1.812 g
        # drinks: above 150 ml
        (True, per100(0, 0, 9, 0), 150, "sugars", Light.MEDIUM, Basis.PER_100),  # 13.5 g
        (True, per100(0, 0, 9, 0), 151, "sugars", Light.HIGH, Basis.PER_PORTION),  # 13.59 g
        (True, per100(6, 0, 0, 0), 176, "fat", Light.HIGH, Basis.PER_PORTION),  # 10.56 g
        (True, per100(0, 2, 0, 0), 151, "saturates", Light.HIGH, Basis.PER_PORTION),  # 3.02 g
        (True, per100(0, 0, 0, 0.6), 151, "salt", Light.HIGH, Basis.PER_PORTION),  # 0.906 g
    ],
)
def test_large_portions_can_make_a_light_high(
    is_drink: bool,
    values: dict[str, float | None],
    serving: float,
    nutrient: str,
    light: Light,
    basis: Basis,
) -> None:
    result = evaluate_product(values, [], [], [], is_drink=is_drink, serving_g=serving)
    assert result.lights[nutrient] is light
    assert result.light_basis is not None and result.light_basis[nutrient] is basis


def test_portion_reason_carries_the_amount_per_serving() -> None:
    result = evaluate_product(per100(0, 0, 9, 0), [], [], [], is_drink=True, serving_g=330)
    sugars = result.reasons[0]
    assert (sugars.code, sugars.basis, sugars.per_portion) == (
        "SUGARS_HIGH",
        Basis.PER_PORTION,
        Decimal("29.700"),
    )
    small = evaluate_product(per100(0, 0, 9, 0), [], [], [], is_drink=True, serving_g=150)
    assert all(r.per_portion is None for r in small.reasons)


def test_allergen_conflicts_are_the_overlap() -> None:
    result = evaluate_product({}, [], ["MILK", "EGG"], ["MILK", "SOY", "TREE_NUTS"])
    assert result.allergen_conflicts == ("MILK",)


# --- lookup and cache -------------------------------------------------------------------------


def _allergen(session: Session, conn: Connection, code: str) -> int:
    found = session.execute(select(Allergen.allergen_id).where(Allergen.code == code)).scalar()
    return found if found is not None else make_allergen(conn, code=code)


def test_lookup_fetches_stores_and_evaluates_for_the_user(
    session: Session, integrity_conn: Connection
) -> None:
    user = make_user_profile(integrity_conn)
    condition = make_health_condition(integrity_conn, code="DIABETES_T2")
    make_user_health_condition(integrity_conn, user_id=user, condition_id=condition)
    make_user_allergen_pref(
        integrity_conn, user_id=user, allergen_id=_allergen(session, integrity_conn, "MILK")
    )
    client = FixtureOffClient()
    view = lookup_product(session, user, NUTELLA, NOW, client, CACHE_DAYS)
    product = view.product
    assert (product.source, product.owner_user_id, product.name) == (
        "OPEN_FOOD_FACTS",
        None,
        "Nutella",
    )
    assert product.name_ar == "نوتيلا"
    assert product.allergens == ["MILK", "SOY", "TREE_NUTS"]
    assert product.nutriscore == "E"
    assert product.fetched_at == NOW
    assert view.evaluation.grade == "D"
    assert view.evaluation.reasons[0].code == "SUGARS_HIGH"
    assert view.evaluation.allergen_conflicts == ("MILK",)
    assert client.calls == [NUTELLA]


def test_beverages_use_the_drink_criteria(session: Session, integrity_conn: Connection) -> None:
    user = make_user_profile(integrity_conn)
    view = lookup_product(session, user, COLA, NOW, FixtureOffClient(), CACHE_DAYS)
    assert (view.product.is_drink, view.product.serving_g) == (True, 330)
    evaluation = view.evaluation
    assert evaluation.criteria is Criteria.DRINK
    assert evaluation.lights["sugars"] is Light.HIGH  # 10.9 g/100 ml is MEDIUM; 36 g per can
    assert evaluation.light_basis is not None
    assert evaluation.light_basis["sugars"] is Basis.PER_PORTION
    nutella = lookup_product(session, user, NUTELLA, NOW, FixtureOffClient(), CACHE_DAYS)
    assert (nutella.product.is_drink, nutella.evaluation.criteria) == (False, Criteria.FOOD)


def test_arabic_only_product_keeps_its_arabic_name(
    session: Session, integrity_conn: Connection
) -> None:
    user = make_user_profile(integrity_conn)
    view = lookup_product(session, user, ARABIC_SPREAD, NOW, FixtureOffClient(), CACHE_DAYS)
    assert view.product.name_ar == "كريمة بالبوفريوة و الكاكاو"
    assert view.product.nutriscore is None  # OFF "unknown"
    assert view.product.serving_g == 100
    assert view.evaluation.lights["saturates"] is Light.UNKNOWN  # not on this label
    assert (view.evaluation.grade, view.evaluation.grade_reason) == (None, INSUFFICIENT_DATA)


def test_fresh_cache_is_served_without_a_request(
    session: Session, integrity_conn: Connection
) -> None:
    user = make_user_profile(integrity_conn)
    client = FixtureOffClient()
    lookup_product(session, user, MUESLI, NOW, client, CACHE_DAYS)
    lookup_product(session, user, MUESLI, NOW + timedelta(days=CACHE_DAYS - 1), client, CACHE_DAYS)
    assert client.calls == [MUESLI]
    later = NOW + timedelta(days=CACHE_DAYS + 1)
    refreshed = lookup_product(session, user, MUESLI, later, client, CACHE_DAYS)
    assert client.calls == [MUESLI, MUESLI]
    assert refreshed.product.fetched_at == later
    count = session.execute(select(func.count()).select_from(ProductCache)).scalar_one()
    assert count == 1


@pytest.mark.parametrize(
    "error", [ProductLookupBusyError("busy"), ProductLookupUnavailableError("down")]
)
def test_stale_cache_is_served_when_off_fails(
    session: Session, integrity_conn: Connection, error: Exception
) -> None:
    user = make_user_profile(integrity_conn)
    lookup_product(session, user, MUESLI, NOW, FixtureOffClient(), CACHE_DAYS)
    failing = FixtureOffClient(errors={MUESLI: error})
    later = NOW + timedelta(days=CACHE_DAYS + 1)
    view = lookup_product(session, user, MUESLI, later, failing, CACHE_DAYS)
    assert view.product.fetched_at == NOW


def test_off_failure_without_cache_is_raised(session: Session, integrity_conn: Connection) -> None:
    user = make_user_profile(integrity_conn)
    failing = FixtureOffClient(errors={NUTELLA: ProductLookupBusyError("busy")})
    with pytest.raises(ProductLookupBusyError):
        lookup_product(session, user, NUTELLA, NOW, failing, CACHE_DAYS)


@pytest.mark.parametrize("barcode", [NOT_FOUND, NO_NUTRITION])
def test_unknown_or_empty_products_are_not_found(
    session: Session, integrity_conn: Connection, barcode: str
) -> None:
    user = make_user_profile(integrity_conn)
    with pytest.raises(ProductNotFoundError):
        lookup_product(session, user, barcode, NOW, FixtureOffClient(), CACHE_DAYS)
    assert session.execute(select(func.count()).select_from(ProductCache)).scalar_one() == 0


def test_invalid_barcode_never_reaches_off(session: Session, integrity_conn: Connection) -> None:
    user = make_user_profile(integrity_conn)
    client = FixtureOffClient()
    with pytest.raises(InvalidBarcodeError):
        lookup_product(session, user, "3017620422004", NOW, client, CACHE_DAYS)
    assert client.calls == []


def test_a_label_scan_is_private_and_wins_over_off(
    session: Session, integrity_conn: Connection
) -> None:
    user = make_user_profile(integrity_conn)
    other = make_user_profile(integrity_conn)
    client = FixtureOffClient()
    lookup_product(session, user, MUESLI, NOW, client, CACHE_DAYS)
    label = LabelInput(
        per100={"energy_kcal": 380, "fat_g": 6, "sugars_g": 24, "sodium_mg": 200}, serving_g=40
    )
    saved = save_label(session, user, MUESLI, label, NOW)
    assert (saved.product.source, saved.product.owner_user_id) == ("LABEL_SCAN", user)
    assert saved.product.name_ar == "موسلي"  # carried over from the OFF row
    assert saved.product.per100["salt_g"] == 0.5
    assert (
        lookup_product(session, user, MUESLI, NOW, client, CACHE_DAYS).product.source
        == "LABEL_SCAN"
    )
    assert (
        lookup_product(session, other, MUESLI, NOW, client, CACHE_DAYS).product.source
        == "OPEN_FOOD_FACTS"
    )
    assert product_for_log(session, user, MUESLI).source == "LABEL_SCAN"
    again = save_label(session, user, MUESLI, LabelInput(per100={"energy_kcal": 390}), NOW)
    assert again.product.product_id == saved.product.product_id
    assert again.product.per100 == {"energy_kcal": 390.0}
    assert again.product.is_drink is False
    drink = save_label(
        session, user, MUESLI, LabelInput(per100={"energy_kcal": 40}, is_drink=True), NOW
    )
    assert (drink.product.is_drink, drink.evaluation.criteria) == (True, Criteria.DRINK)


def test_a_label_scan_needs_energy_and_known_keys(
    session: Session, integrity_conn: Connection
) -> None:
    user = make_user_profile(integrity_conn)
    with pytest.raises(InputRejectedError, match="energy_kcal"):
        save_label(session, user, MUESLI, LabelInput(per100={"fat_g": 1}), NOW)
    with pytest.raises(InputRejectedError, match="unknown"):
        save_label(session, user, MUESLI, LabelInput(per100={"energy_kcal": 1, "caffeine": 2}), NOW)


def test_product_for_log_needs_a_cached_product(
    session: Session, integrity_conn: Connection
) -> None:
    user = make_user_profile(integrity_conn)
    with pytest.raises(ProductNotFoundError):
        product_for_log(session, user, NUTELLA)


# --- HTTP client ------------------------------------------------------------------------------


def _http_client(handler: httpx.MockTransport, per_minute: int = 15) -> HttpOffClient:
    settings = Settings(OFF_BASE_URL="https://off.test", OFF_CONTACT="team@example.org")
    return HttpOffClient(settings, TokenBucket(per_minute), httpx.Client(transport=handler))


def test_http_client_requests_v3_6_fields_with_our_user_agent() -> None:
    seen: list[httpx.Request] = []

    def handler(request: httpx.Request) -> httpx.Response:
        seen.append(request)
        return httpx.Response(200, json=response("found_nutella.json"))

    product = _http_client(httpx.MockTransport(handler)).fetch(NUTELLA)
    assert product is not None and product["product_name"] == "Nutella"
    request = seen[0]
    assert request.url.path == f"/api/v3.6/product/{NUTELLA}.json"
    assert request.url.params["fields"] == ",".join(OFF_FIELDS)
    assert request.headers["User-Agent"] == (
        "NutriGuideAI/1.3 (graduation project; contact team@example.org)"
    )


def test_http_client_maps_404_and_failures() -> None:
    def not_found(_request: httpx.Request) -> httpx.Response:
        return httpx.Response(404, json=response("not_found.json"))

    def broken(_request: httpx.Request) -> httpx.Response:
        return httpx.Response(502, text="bad gateway")

    def timeout(request: httpx.Request) -> httpx.Response:
        raise httpx.ReadTimeout("slow", request=request)

    assert _http_client(httpx.MockTransport(not_found)).fetch(NOT_FOUND) is None
    with pytest.raises(ProductLookupUnavailableError):
        _http_client(httpx.MockTransport(broken)).fetch(NUTELLA)
    with pytest.raises(ProductLookupUnavailableError):
        _http_client(httpx.MockTransport(timeout)).fetch(NUTELLA)


def test_http_client_refuses_when_the_bucket_is_empty() -> None:
    calls: list[str] = []

    def handler(request: httpx.Request) -> httpx.Response:
        calls.append(str(request.url))
        return httpx.Response(200, json=response("found_nutella.json"))

    client = _http_client(httpx.MockTransport(handler), per_minute=1)
    client.fetch(NUTELLA)
    with pytest.raises(ProductLookupBusyError):
        client.fetch(NUTELLA)
    assert len(calls) == 1


def test_token_bucket_refills_evenly_over_a_minute() -> None:
    clock = [0.0]
    bucket = TokenBucket(15, clock=lambda: clock[0])
    assert all(bucket.take() for _ in range(15))
    assert not bucket.take()
    clock[0] += 3.9
    assert not bucket.take()
    clock[0] += 0.1  # 4 s = one token at 15 per minute
    assert bucket.take()
    assert not bucket.take()
