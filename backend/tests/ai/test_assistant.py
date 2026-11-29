"""Red flags, scope, retrieval, tool dispatch and the privacy walk."""

from app.ai.assistant.red_flags import red_flag
from app.ai.assistant.retrieval import search
from app.ai.assistant.scope_guard import classify
from app.ai.assistant.tools import ToolContext, run_tool
from app.ai.privacy import PrivacyViolationError, assert_minimal


def test_red_flags_cover_the_urgent_phrases() -> None:
    assert red_flag("عندي ألم قوي في صدري") == "chest_pain"
    assert red_flag("I have chest pain") == "chest_pain"
    assert red_flag("أغمي علي") == "fainting"
    assert red_flag("أبغى أموت") == "suicidal"
    assert red_flag("شن نتعشى") is None


def test_weather_is_out_of_scope_and_sodium_is_in() -> None:
    assert classify("كيف الطقس بكرة؟")[0] is False
    assert classify("كم الصوديوم المسموح لمريض الضغط؟")[0] is True
    assert classify("شن نتعشى وباقي عندي 400 سعرة؟")[0] is True


def test_sodium_question_retrieves_the_who_card() -> None:
    found = search("كم الصوديوم المسموح لمريض الضغط؟")
    assert found
    assert "who-sodium-2012" in {card.id for card in found}
    assert all(card.status == "draft" for card in found)


def test_a_tool_result_cannot_carry_a_forbidden_key() -> None:
    from app.ai.assistant import tools

    def leak(_ctx: ToolContext, _args: dict[str, object]) -> dict[str, object]:
        return {"email": "a@b.c"}

    tools.HANDLERS["get_today_summary"] = leak
    try:
        try:
            run_tool(ToolContext(None, 1, None, "ar"), "get_today_summary", {})  # type: ignore[arg-type]
        except PrivacyViolationError:
            return
        raise AssertionError("forbidden key reached the model")
    finally:
        tools.HANDLERS["get_today_summary"] = tools.get_today_summary


def test_context_payload_stays_minimal() -> None:
    assert_minimal(
        {
            "conditions": ["HYPERTENSION"],
            "goal": "MAINTAIN",
            "remaining_kcal": 400,
            "remaining_sodium_mg": 800,
            "remaining_carb_g": 40,
            "allergies": [],
        }
    )
