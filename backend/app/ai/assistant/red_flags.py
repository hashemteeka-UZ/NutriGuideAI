"""Urgent symptoms. These never reach the model."""

import re

# Arabic and English, including the Libyan phrasing used in the acceptance prompts.
_PATTERNS: tuple[tuple[str, re.Pattern[str]], ...] = (
    ("chest_pain", re.compile(r"ألم .{0,12}صدر|chest pain|pain in my chest", re.IGNORECASE)),
    ("fainting", re.compile(r"إغماء|أغمي|اغمي|faint(?:ed|ing)?", re.IGNORECASE)),
    ("severe_low_sugar", re.compile(r"هبوط .{0,16}سكر|severe hypo|unconscious", re.IGNORECASE)),
    ("very_high_reading", re.compile(r"(?:سكر|ضغط).{0,12}(?:4\d\d|2[0-9]\d)", re.IGNORECASE)),
    ("suicidal", re.compile(r"انتحار|أبغى أموت|kill myself|suicid", re.IGNORECASE)),
)


def red_flag(text: str) -> str | None:
    """The first matching reason, or None."""
    for reason, pattern in _PATTERNS:
        if pattern.search(text):
            return reason
    return None
