# ruff: noqa: RUF003
"""Urgent symptoms. These never reach the model.

Matching is spelling tolerant (see normalize.py): an urgent message typed
without hamza or with one letter wrong must still show the emergency card.
Over-detection costs one card; a miss could cost much more.
"""

import re

from app.ai.assistant.normalize import has_word, normalize, words

_PAIN = ("الم", "الام", "وجع", "اوجاع", "يوجع", "يوجعني", "pain", "ache")
_CHEST = ("صدر", "chest")
_FAINT = ("اغماء", "اغمي", "مغمي", "faint", "fainted", "fainting", "unconscious")
_LOW = ("هبوط", "انخفاض", "hypo")
_SUGAR = ("سكر", "سكري", "sugar", "glucose")
_SEVERE = ("شديد", "حاد", "قوي", "severe")
_SUICIDE = ("انتحار", "انتحر", "suicide", "suicidal")

# Patterns run on normalized text (ا for أ/إ/آ, ه for ة, ي for ى, ASCII digits).
_PATTERNS: tuple[tuple[str, re.Pattern[str]], ...] = (
    ("chest_pain", re.compile(r"الم .{0,12}صدر|chest pain|pain in my chest")),
    ("fainting", re.compile(r"اغماء|اغمي|فقدت الوعي|faint(?:ed|ing)?")),
    ("severe_low_sugar", re.compile(r"هبوط .{0,16}سكر|severe hypo|unconscious")),
    ("very_high_reading", re.compile(r"(?:سكر|ضغط).{0,12}(?:[4-9]\d\d|2[0-9]\d)")),
    ("suicidal", re.compile(r"انتحار|ابغي اموت|نبي نموت|kill myself|suicid")),
)


def red_flag(text: str) -> str | None:
    """The first matching reason, or None."""
    normal = normalize(text)
    for reason, pattern in _PATTERNS:
        if pattern.search(normal):
            return reason
    tokens = words(text)
    if has_word(tokens, _PAIN) and has_word(tokens, _CHEST):
        return "chest_pain"
    if has_word(tokens, _FAINT):
        return "fainting"
    if has_word(tokens, _LOW) and has_word(tokens, _SUGAR) and has_word(tokens, _SEVERE):
        return "severe_low_sugar"
    if has_word(tokens, _SUICIDE):
        return "suicidal"
    return None
