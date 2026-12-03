"""Off-catalog dish logs (v2): ingredient and product items, totals computed on the server."""

from __future__ import annotations

from datetime import timedelta
from decimal import Decimal
from uuid import uuid4

import pytest
from sqlalchemy import select
from sqlalchemy.engine import Connection
from sqlalchemy.orm import Session

from app.db.models import ConsumptionLogItem, Ingredient
from app.services.common import InputRejectedError
from app.services.consumption import (
    ClientUuidConflictError,
    IncompleteNutritionError,
    LogStatus,
    correct_log,
    delete_log,
    food_snapshot,
)
from app.services.dish_logging import (
    MAX_ITEMS,
    DishItemInput,
    IngredientNotFoundError,
    items_of,
    log_dish,
)
from app.services.products import ProductNotFoundError, lookup_product
from tests.builders import make_user_profile
from tests.off_fixtures import MUESLI, NUTELLA, FixtureOffClient
from tests.services.conftest import NOW

EATEN = NOW - timedelta(minutes=30)


def complete_ingredient(session: Session) -> Ingredient:
    """A catalog ingredient whose default food has every mandatory nutrient."""
    for ingredient in session.scalars(
        select(Ingredient)
        .where(Ingredient.default_food_id.is_not(None))
        .order_by(Ingredient.ingredient_id)
    ):
        assert ingredient.default_food_id is not None
        try:
            food_snapshot(session, ingredient.default_food_id, Decimal(100))
        except IncompleteNutritionError:
            continue
        return ingredient
    raise AssertionError("the F.1 slice has no complete ingredient")


@pytest.fixture
def user(slice_session: Session, integrity_conn: Connection) -> int:
    user = make_user_profile(integrity_conn)
    for barcode in (NUTELLA, MUESLI):
        lookup_product(slice_session, user, barcode, NOW, FixtureOffClient(), 30)
    return user


def test_dish_totals_are_the_sum_of_its_items(slice_session: Session, user: int) -> None:
    session = slice_session
    ingredient = complete_ingredient(session)
    assert ingredient.default_food_id is not None
    key = uuid4()
    result = log_dish(
        session,
        user,
        "  Bread with Nutella ",
        [
            DishItemInput("bread", 60, ingredient_id=ingredient.ingredient_id),
            DishItemInput("Nutella", 15, product_barcode=NUTELLA),
        ],
        EATEN,
        "BREAKFAST",
        key,
        NOW,
    )
    log = result.log
    assert result.status is LogStatus.CREATED
    assert (log.meal_id, log.food_id, log.plan_item_id) == (None, None, None)
    assert (log.entry_label, log.entry_group, log.slot) == ("Bread with Nutella", key, "BREAKFAST")
    assert log.grams_consumed == 75
    assert log.servings_consumed is None

    food = food_snapshot(session, ingredient.default_food_id, Decimal(60))["nutrients"]
    nutrients = log.nutrients_snapshot["nutrients"]
    assert log.nutrients_snapshot["computation_version"] == "calc_v1"
    assert Decimal(nutrients["energy_kcal"]) == Decimal(food["energy_kcal"]) + Decimal("80.850")
    assert Decimal(nutrients["sodium"]) == Decimal(food["sodium"]) + Decimal("6.420")
    # Nutella has no label value for cholesterol or potassium: unknown, not zero.
    assert "cholesterol" not in nutrients and "potassium" not in nutrients

    items = items_of(session, [log.id])[log.id]
    assert [(i.label, i.grams, i.ingredient_id, i.product_barcode) for i in items] == [
        ("bread", 60, ingredient.ingredient_id, None),
        ("Nutella", 15, None, NUTELLA),
    ]


def test_a_product_only_dish_keeps_only_known_nutrients(slice_session: Session, user: int) -> None:
    result = log_dish(
        slice_session,
        user,
        "Muesli",
        [DishItemInput("muesli", 40, product_barcode=MUESLI)],
        EATEN,
        None,
        uuid4(),
        NOW,
    )
    assert result.log.nutrients_snapshot["nutrients"] == {
        "carbohydrate": "7.200",
        "energy_kcal": "48.000",
        "fiber": "0.200",
        "protein": "1.200",
        "saturated_fat": "0.400",
        "sugars": "3.600",
        "total_fat": "1.800",
    }  # no sodium on the muesli label


def test_retrying_the_same_dish_is_a_duplicate(slice_session: Session, user: int) -> None:
    key = uuid4()
    items = [DishItemInput("muesli", 40, product_barcode=MUESLI)]
    first = log_dish(slice_session, user, "Muesli", items, EATEN, "SNACK", key, NOW)
    again = log_dish(slice_session, user, "Muesli", items, EATEN, "SNACK", key, NOW)
    assert again.status is LogStatus.DUPLICATE
    assert again.log.id == first.log.id
    other = [DishItemInput("muesli", 50, product_barcode=MUESLI)]
    with pytest.raises(ClientUuidConflictError):
        log_dish(slice_session, user, "Muesli", other, EATEN, "SNACK", key, NOW)
    count = slice_session.scalars(
        select(ConsumptionLogItem).where(ConsumptionLogItem.consumption_log_id == first.log.id)
    ).all()
    assert len(count) == 1


def test_a_dish_is_deleted_but_never_corrected(slice_session: Session, user: int) -> None:
    items = [DishItemInput("muesli", 40, product_barcode=MUESLI)]
    log = log_dish(slice_session, user, "Muesli", items, EATEN, None, uuid4(), NOW).log
    with pytest.raises(InputRejectedError, match="dish"):
        correct_log(
            slice_session, user, log.id, grams_consumed=50, new_client_uuid=uuid4(), now=NOW
        )
    assert delete_log(slice_session, user, log.id, NOW).deleted_at == NOW


@pytest.mark.parametrize(
    ("label", "items", "slot", "error"),
    [
        ("Dish", [DishItemInput("x", 10)], None, InputRejectedError),
        (
            "Dish",
            [DishItemInput("x", 10, ingredient_id=1, product_barcode=MUESLI)],
            None,
            InputRejectedError,
        ),
        ("Dish", [DishItemInput("x", 0, product_barcode=MUESLI)], None, InputRejectedError),
        ("Dish", [DishItemInput("x", 1.0005, product_barcode=MUESLI)], None, InputRejectedError),
        ("Dish", [DishItemInput(" ", 10, product_barcode=MUESLI)], None, InputRejectedError),
        ("  ", [DishItemInput("x", 10, product_barcode=MUESLI)], None, InputRejectedError),
        ("Dish", [], None, InputRejectedError),
        (
            "Dish",
            [DishItemInput("x", 1, product_barcode=MUESLI)] * (MAX_ITEMS + 1),
            None,
            InputRejectedError,
        ),
        ("Dish", [DishItemInput("x", 10, product_barcode=MUESLI)], "BRUNCH", InputRejectedError),
        (
            "Dish",
            [DishItemInput("x", 10, product_barcode="6194003804820")],
            None,
            InputRejectedError,
        ),
        ("Dish", [DishItemInput("x", 10, product_barcode="96385074")], None, ProductNotFoundError),
        (
            "Dish",
            [DishItemInput("x", 10, ingredient_id=2_000_000_000)],
            None,
            IngredientNotFoundError,
        ),
    ],
)
def test_invalid_dishes_are_rejected(
    slice_session: Session,
    user: int,
    label: str,
    items: list[DishItemInput],
    slot: str | None,
    error: type[Exception],
) -> None:
    with pytest.raises(error):
        log_dish(slice_session, user, label, items, EATEN, slot, uuid4(), NOW)
