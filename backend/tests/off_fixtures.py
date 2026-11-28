"""Recorded Open Food Facts v3.6 responses and a fake client that serves them (no network).

found_*.json and not_found.json are real responses (fetched 2026-11-28 with the fields the
app requests). derived_no_nutrition.json is the muesli response with `nutrition` removed,
because no live product without nutrition could be found while OFF search was down.
found_drink_cola.json is a real response fetched 2026-11-28 with `categories_tags` added to the
requested fields (the other files predate that field, so they read as food).
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any, Final

FIXTURES: Final = Path(__file__).parent / "fixtures" / "off"

NUTELLA: Final = "3017620422003"
ARABIC_SPREAD: Final = "6191402902420"
MUESLI: Final = "6194003804810"
NOT_FOUND: Final = "5000000000005"
COLA: Final = "5449000000996"
NO_NUTRITION: Final = "6194003804827"  # valid check digit; served by derived_no_nutrition.json

_FILES: Final = {
    NUTELLA: "found_nutella.json",
    ARABIC_SPREAD: "found_arabic_spread.json",
    MUESLI: "found_partial_muesli.json",
    NOT_FOUND: "not_found.json",
    COLA: "found_drink_cola.json",
    NO_NUTRITION: "derived_no_nutrition.json",
}


def response(name: str) -> dict[str, Any]:
    body: dict[str, Any] = json.loads((FIXTURES / name).read_text(encoding="utf-8"))
    return body


class FixtureOffClient:
    """OffClient over the recorded files; `errors` makes a barcode raise instead."""

    def __init__(self, errors: dict[str, Exception] | None = None) -> None:
        self.calls: list[str] = []
        self.errors = errors or {}

    def fetch(self, barcode: str) -> dict[str, Any] | None:
        self.calls.append(barcode)
        if barcode in self.errors:
            raise self.errors[barcode]
        name = _FILES.get(barcode, "not_found.json")
        body = response(name)
        if body.get("status") == "failure":
            return None
        product: dict[str, Any] = body["product"]
        return product
