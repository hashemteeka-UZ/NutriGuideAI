# ruff: noqa: RUF001, RUF002
"""Spelling-tolerant matching for the two keyword guards.

Users type fast, without hamza, with Libyan spelling or with a letter wrong.
The guards run before any model, so they must not depend on exact spelling.

1. Orthographic normalization, the usual first step for Arabic text matching
   (Larkey et al., SIGIR 2002): drop diacritics and tatweel, unify alef forms,
   alef maqsura, taa marbuta, hamza carriers, and Arabic-Indic digits; squeeze
   a letter typed three or more times.
2. Bounded edit distance (Levenshtein 1966) per word: none for words under
   4 letters, 1 for 4-6 letters, 2 for 7 or more. Short words stay exact so
   "صدر" does not match "مصدر".
3. A typed-twice letter is also tried once ("صددري" holds "صدر").
4. Light affix stripping (و ف ب ل ك ال before, ي ه ها ك نا before nothing
   after) so "بصدري" still holds "صدر".
"""

from __future__ import annotations

import re
from collections.abc import Iterable

_DIACRITICS = re.compile(r"[ؐ-ًؚ-ٰٟۖ-ۭـ]")
_LETTERS = str.maketrans(
    {
        "أ": "ا",
        "إ": "ا",
        "آ": "ا",
        "ٱ": "ا",
        "ى": "ي",
        "ة": "ه",
        "ؤ": "و",
        "ئ": "ي",
        **{chr(0x0660 + d): str(d) for d in range(10)},
        **{chr(0x06F0 + d): str(d) for d in range(10)},
    }
)
_REPEATS = re.compile(r"(\w)\1{2,}")
_WORD = re.compile(r"[\w]+")
_PREFIXES = ("وال", "فال", "بال", "كال", "لل", "ال", "و", "ف", "ب", "ل", "ك")
_SUFFIXES = ("ها", "نا", "هم", "ي", "ه", "ك")


def normalize(text: str) -> str:
    """Lowercase, no diacritics, one spelling per letter, ASCII digits."""
    text = _DIACRITICS.sub("", text.lower()).translate(_LETTERS)
    return _REPEATS.sub(r"\1", text)


def words(text: str) -> list[str]:
    return _WORD.findall(normalize(text))


def _allowed(word: str) -> int:
    if len(word) < 4:
        return 0
    return 1 if len(word) < 7 else 2


def edit_distance(a: str, b: str, limit: int) -> int:
    """Levenshtein distance, cut off once it exceeds ``limit``."""
    if abs(len(a) - len(b)) > limit:
        return limit + 1
    previous = list(range(len(b) + 1))
    for i, char_a in enumerate(a, 1):
        current = [i]
        for j, char_b in enumerate(b, 1):
            current.append(
                min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (char_a != char_b))
            )
        if min(current) > limit:
            return limit + 1
        previous = current
    return previous[-1]


_DOUBLES = re.compile(r"(\w)\1")


def _forms(token: str) -> set[str]:
    forms = {token, _DOUBLES.sub(r"\1", token)}
    for base in list(forms):
        for prefix in _PREFIXES:
            if base.startswith(prefix) and len(base) - len(prefix) >= 3:
                forms.add(base[len(prefix) :])
    for form in list(forms):
        for suffix in _SUFFIXES:
            if form.endswith(suffix) and len(form) - len(suffix) >= 3:
                forms.add(form[: -len(suffix)])
    return forms


def has_word(tokens: Iterable[str], targets: Iterable[str]) -> bool:
    """True when a token (or its stem) is one of ``targets`` within the edit bound.

    Targets are written already normalized (ا not أ, ه not ة, ي not ى).
    """
    targets = tuple(targets)
    for token in tokens:
        for form in _forms(token):
            for target in targets:
                limit = _allowed(target)
                if form == target or (limit and edit_distance(form, target, limit) <= limit):
                    return True
    return False
