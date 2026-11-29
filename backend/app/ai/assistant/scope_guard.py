"""Keyword scope check. The system prompt repeats the same boundary to the model."""

import re

_IN = re.compile(
    r"أكل|طعام|وجبة|فطور|غداء|عشاء|خفيفة|سعرة|صوديوم|ملح|سكر|كربوهيدرات|"
    r"ضغط|سكري|وزن|وصفة|طبخ|منتج|باركود|خطة|استبدل|سجّل|"
    r"meal|food|calorie|sodium|sugar|recipe|cook|product|plan|swap|dinner|lunch|breakfast",
    re.IGNORECASE,
)
_OUT = re.compile(
    r"طقس|مباراة|كرة|سياسة|دولار|سعر|weather|football|politics|stock",
    re.IGNORECASE,
)


def classify(text: str) -> tuple[bool, float]:
    """(in_scope, score). A later classifier can replace this without changing callers."""
    if _OUT.search(text) and not _IN.search(text):
        return False, 0.9
    if _IN.search(text):
        return True, 0.8
    return True, 0.4


SUGGESTIONS: tuple[str, ...] = (
    "كم الصوديوم المسموح في اليوم؟",
    "شن ناكل في العشاء؟",
    "كيف أقرأ بطاقة المنتج؟",
)
