"""What may be sent to Gemini: only the minimal context, never identifying or raw health data."""

from __future__ import annotations

from decimal import Decimal
from typing import Any

import pytest

from app.ai.privacy import (
    ALLOWED_CONTEXT_KEYS,
    FORBIDDEN_KEYS,
    AiContext,
    PrivacyViolationError,
    _rounded,
    assert_minimal,
)

CONTEXT = AiContext(
    conditions=("HYPERTENSION",),
    goal="LOSE",
    remaining_kcal=600,
    remaining_sodium_mg=1200,
    remaining_carb_g=80,
    allergies=("Milk",),
)


def test_the_prompt_context_has_only_allowed_keys() -> None:
    payload = CONTEXT.to_prompt()
    assert set(payload) == ALLOWED_CONTEXT_KEYS
    assert not set(payload) & FORBIDDEN_KEYS


@pytest.mark.parametrize("key", sorted(FORBIDDEN_KEYS))
def test_every_forbidden_key_is_caught_anywhere(key: str) -> None:
    with pytest.raises(PrivacyViolationError):
        assert_minimal({key: "x"})
    with pytest.raises(PrivacyViolationError):
        assert_minimal({"history": [{"parts": [{key.upper(): 1}]}]})
    with pytest.raises(PrivacyViolationError):
        assert_minimal(({"context": {"nested": {key: None}}},))


@pytest.mark.parametrize(
    "payload",
    [
        {"question": "Is couscous OK tonight?", "context": {"goal": "LOSE"}},
        ["text only", {"meal_names": ["Bazeen", "Shorba"]}],
        "plain text",
    ],
)
def test_minimal_payloads_pass(payload: Any) -> None:
    assert_minimal(payload)


@pytest.mark.parametrize(
    ("value", "step", "expected"),
    [
        (Decimal("588"), 50, 600),
        (Decimal("574"), 50, 550),
        (Decimal("1160"), 100, 1200),
        (Decimal("-130"), 100, -100),
        (None, 50, None),
    ],
)
def test_remaining_targets_are_rounded_to_coarse_steps(
    value: Decimal | None, step: int, expected: int | None
) -> None:
    assert _rounded(value, step) == expected
