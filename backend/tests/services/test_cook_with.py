"""Cook with what I have (v2) on the loaded F.1 slice."""

from __future__ import annotations

from datetime import UTC, datetime

import pytest
from sqlalchemy.engine import Connection
from sqlalchemy.orm import Session

from app.services.cook_with import COOK_WITH_LIMIT, cook_with
from app.services.meal_filter import load_meal_facts
from app.services.planner import MissingTargetError
from tests.builders import make_user_ingredient_pref
from tests.services.conftest import case_1_user, plan_target

NOW = datetime(2026, 10, 7, 9, 0, tzinfo=UTC)


def test_full_matches_come_first_and_list_what_is_missing(
    slice_session: Session, integrity_conn: Connection
) -> None:
    user = case_1_user(integrity_conn)
    plan_target(slice_session, user)
    meals = [meal for meal in load_meal_facts(slice_session) if meal.is_active]
    full = max(meals, key=lambda meal: len(meal.ingredient_ids))
    have = sorted(full.ingredient_ids)

    result = cook_with(slice_session, user, have, NOW, "ar")

    assert 0 < len(result.matches) <= COOK_WITH_LIMIT
    assert result.remaining_kcal == 2364  # nothing logged yet
    shares = [match.have_count / match.total_count for match in result.matches]
    assert shares == sorted(shares, reverse=True)
    assert shares[0] == 1
    assert any(match.meal.meal_id == full.meal_id for match in result.matches)
    for match in result.matches:
        assert match.slots
        assert match.total_count == match.have_count + len(match.missing)
        assert all(item.name for item in match.missing)
        assert not {item.ingredient_id for item in match.missing} & set(have)


def test_an_excluded_ingredient_removes_the_meal(
    slice_session: Session, integrity_conn: Connection
) -> None:
    user = case_1_user(integrity_conn)
    plan_target(slice_session, user)
    meals = [meal for meal in load_meal_facts(slice_session) if meal.is_active]
    full = max(meals, key=lambda meal: len(meal.ingredient_ids))
    banned = min(full.ingredient_ids)
    make_user_ingredient_pref(integrity_conn, user_id=user, ingredient_id=banned, stance="EXCLUDE")

    result = cook_with(slice_session, user, sorted(full.ingredient_ids), NOW, "en")

    assert all(match.meal.meal_id != full.meal_id for match in result.matches)


def test_no_target_is_refused(slice_session: Session, integrity_conn: Connection) -> None:
    user = case_1_user(integrity_conn)
    with pytest.raises(MissingTargetError):
        cook_with(slice_session, user, [1], NOW, "ar")
