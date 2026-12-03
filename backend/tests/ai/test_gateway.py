"""Gemini gateway: retries with backoff, typed errors, JSON answers, streamed text and tool calls.

The SDK client is replaced by a fake that replays JSON fixtures in tests/fixtures/gemini/
(error_503/error_504 are real bodies returned by Gemini on 2026-11-28; vision_plate.json and
vision_not_food.json are real GenerateContent responses from 2026-11-29).
"""

from __future__ import annotations

import json
from collections.abc import Iterator
from pathlib import Path
from typing import Any

import httpx
import pytest
from google.genai import errors as genai_errors
from google.genai import types
from pydantic import SecretStr

from app.ai.gateway import (
    AiBlocked,
    AiBusy,
    AiDisabled,
    AiQuotaExceeded,
    AiUnavailable,
    ChatMessage,
    GeminiGateway,
    MediaPart,
    ModelContent,
    TextDelta,
    ToolCall,
    ToolResult,
    ToolSpec,
    generate_with_fallback,
)
from app.core.config import Settings

FIXTURES = Path(__file__).parents[1] / "fixtures" / "gemini"
SCHEMA = {"type": "object", "properties": {"dish": {"type": "string"}}}


def _load(name: str) -> Any:
    return json.loads((FIXTURES / name).read_text(encoding="utf-8"))


def response(name: str) -> types.GenerateContentResponse:
    return types.GenerateContentResponse.model_validate(_load(name))


def stream(name: str) -> Iterator[types.GenerateContentResponse]:
    return iter([types.GenerateContentResponse.model_validate(c) for c in _load(name)])


def api_error(code: int) -> genai_errors.APIError:
    body = _load(f"error_{code}.json") if code in (503, 504) else {"error": {"code": code}}
    return genai_errors.APIError(code, body)


class FakeModels:
    def __init__(self, outcomes: list[Any]) -> None:
        self.outcomes = outcomes
        self.calls: list[dict[str, Any]] = []

    def _next(self, **kwargs: Any) -> Any:
        self.calls.append(kwargs)
        outcome = self.outcomes.pop(0)
        if isinstance(outcome, Exception):
            raise outcome
        return outcome

    def generate_content(self, **kwargs: Any) -> Any:
        return self._next(**kwargs)

    def generate_content_stream(self, **kwargs: Any) -> Any:
        return self._next(**kwargs)


class FakeClient:
    def __init__(self, *outcomes: Any) -> None:
        self.models = FakeModels(list(outcomes))


def gateway(*outcomes: Any) -> tuple[GeminiGateway, FakeClient, list[float]]:
    client = FakeClient(*outcomes)
    sleeps: list[float] = []
    return GeminiGateway(client, max_retries=2, sleep=sleeps.append), client, sleeps


def test_generate_json_returns_the_parsed_object_and_sends_the_schema() -> None:
    gw, client, sleeps = gateway(response("json_ok.json"))
    photo = MediaPart(b"\xff\xd8jpeg", "image/jpeg")
    result = gw.generate_json("gemini-3.8-flash", "Identify food.", ["a plate", photo], SCHEMA)
    assert result["dish"] == "Couscous with chickpeas and lamb"
    assert [item["grams"] for item in result["items"]] == [180, 90, 50, 30]
    call = client.models.calls[0]
    config: types.GenerateContentConfig = call["config"]
    assert call["model"] == "gemini-3.8-flash"
    assert config.response_mime_type == "application/json"
    assert config.response_json_schema == SCHEMA
    assert config.system_instruction == "Identify food."
    parts = call["contents"][0].parts
    assert parts[0].text == "a plate"
    assert parts[1].inline_data.data == b"\xff\xd8jpeg"
    assert parts[1].inline_data.mime_type == "image/jpeg"
    assert sleeps == []


def test_generate_json_parses_a_recorded_vision_response() -> None:
    gw, _client, _sleeps = gateway(response("vision_plate.json"))
    result = gw.generate_json("gemini-3.1-flash-lite", "Identify food.", ["photo"], SCHEMA)
    assert result["is_food"] is True
    assert result["dish_name_en"] == "Breakfast burrito"

    gw, _client, _sleeps = gateway(response("vision_not_food.json"))
    result = gw.generate_json("gemini-3.5-flash", "Identify food.", ["photo"], SCHEMA)
    assert result["is_food"] is False


def test_5xx_is_retried_with_exponential_backoff() -> None:
    gw, client, sleeps = gateway(api_error(503), api_error(504), response("json_ok.json"))
    assert gw.generate_json("m", "s", ["x"], SCHEMA)["dish"]
    assert sleeps == [1.0, 2.0]
    assert len(client.models.calls) == 3


def test_5xx_after_the_retries_is_unavailable() -> None:
    gw, client, sleeps = gateway(api_error(503), api_error(503), api_error(503))
    with pytest.raises(AiUnavailable, match="503"):
        gw.generate_json("m", "s", ["x"], SCHEMA)
    assert sleeps == [1.0, 2.0]
    assert len(client.models.calls) == 3


def test_429_after_the_retries_is_quota_exceeded() -> None:
    gw, _client, sleeps = gateway(api_error(429), api_error(429), api_error(429))
    with pytest.raises(AiQuotaExceeded):
        gw.generate_json("m", "s", ["x"], SCHEMA)
    assert len(sleeps) == 2


def test_4xx_other_than_429_is_not_retried() -> None:
    gw, client, sleeps = gateway(api_error(400))
    with pytest.raises(AiUnavailable, match="400"):
        gw.generate_json("m", "s", ["x"], SCHEMA)
    assert (sleeps, len(client.models.calls)) == ([], 1)


def test_timeouts_are_retried_then_unavailable() -> None:
    timeout = httpx.ReadTimeout("slow")
    gw, _client, sleeps = gateway(timeout, timeout, timeout)
    with pytest.raises(AiUnavailable, match="ReadTimeout"):
        gw.generate_json("m", "s", ["x"], SCHEMA)
    assert sleeps == [1.0, 2.0]


@pytest.mark.parametrize("fixture", ["blocked_prompt.json", "safety_stop.json"])
def test_blocked_prompts_and_safety_stops_raise_blocked(fixture: str) -> None:
    gw, _client, _sleeps = gateway(response(fixture))
    with pytest.raises(AiBlocked):
        gw.generate_json("m", "s", ["x"], SCHEMA)


def test_json_that_is_not_an_object_is_unavailable() -> None:
    gw, _client, _sleeps = gateway(response("json_not_object.json"))
    with pytest.raises(AiUnavailable, match="not an object"):
        gw.generate_json("m", "s", ["x"], SCHEMA)


def test_stream_yields_text_and_skips_thoughts() -> None:
    gw, client, _sleeps = gateway(stream("stream_text.json"))
    history = [ChatMessage("user", ["Why does salt matter?"])]
    events = list(gw.stream_chat("m", "Be brief.", history, []))
    assert [event for event in events if isinstance(event, TextDelta)] == [
        TextDelta("Salt makes the body hold more water, "),
        TextDelta("which raises the pressure inside blood vessels."),
    ]
    config: types.GenerateContentConfig = client.models.calls[0]["config"]
    assert config.tools is None
    assert config.automatic_function_calling is not None
    assert config.automatic_function_calling.disable is True


def test_stream_yields_tool_calls_and_sends_tool_results_back() -> None:
    gw, client, _sleeps = gateway(stream("stream_tool_call.json"))
    spec = ToolSpec("get_remaining_targets", "Remaining targets today.", {"type": "object"})
    history = [
        ChatMessage("user", ["How much sodium is left?"]),
        ChatMessage("model", [ToolCall("get_remaining_targets", {}, "call-0")]),
        ChatMessage("user", [ToolResult("get_remaining_targets", {"sodium_mg": 900}, "call-0")]),
    ]
    events = list(gw.stream_chat("m", "s", history, [spec]))
    assert [event for event in events if isinstance(event, ToolCall)] == [
        ToolCall("get_remaining_targets", {}, "call-1")
    ]
    call = client.models.calls[0]
    declaration = call["config"].tools[0].function_declarations[0]
    assert (declaration.name, declaration.parameters_json_schema) == (
        "get_remaining_targets",
        {"type": "object"},
    )
    contents: list[types.Content] = call["contents"]
    assert [c.role for c in contents] == ["user", "model", "user"]
    assert contents[1].parts[0].function_call.id == "call-0"
    assert contents[2].parts[0].function_response.response == {"sodium_mg": 900}


def test_thought_signature_is_sent_back_unchanged() -> None:
    signature = b"opaque-signature"
    part = types.Part(
        function_call=types.FunctionCall(name="find_meals", args={"slot": "DINNER"}, id="c1"),
        thought_signature=signature,
    )
    first = types.GenerateContentResponse(
        candidates=[types.Candidate(content=types.Content(role="model", parts=[part]))]
    )
    follow_up = types.Content(role="model", parts=[types.Part(text="ok")])
    second = types.GenerateContentResponse(candidates=[types.Candidate(content=follow_up)])
    gw, client, _sleeps = gateway(iter([first]), iter([second]))
    events = list(gw.stream_chat("m", "s", [ChatMessage("user", ["what for dinner"])], []))
    echoed = next(event for event in events if isinstance(event, ModelContent))
    assert echoed.content.parts[0].thought_signature == signature
    history = [
        ChatMessage("user", ["what for dinner"]),
        ChatMessage("model", content=echoed.content),
        ChatMessage("user", [ToolResult("find_meals", {"meals": []}, "c1")]),
    ]
    list(gw.stream_chat("m", "s", history, []))
    sent: list[types.Content] = client.models.calls[1]["contents"]
    assert sent[1].parts[0] is part
    assert sent[1].parts[0].thought_signature == signature


def test_a_stream_that_breaks_midway_is_unavailable() -> None:
    def broken() -> Iterator[types.GenerateContentResponse]:
        yield from stream("stream_text.json")
        raise httpx.RemoteProtocolError("peer closed")

    gw, _client, _sleeps = gateway(broken())
    with pytest.raises(AiUnavailable, match="RemoteProtocolError"):
        list(gw.stream_chat("m", "s", [ChatMessage("user", ["hi"])], []))


@pytest.mark.parametrize(
    "overrides",
    [
        {"AI_ENABLED": False, "GEMINI_API_KEY": SecretStr("k")},
        {"AI_ENABLED": True, "GEMINI_API_KEY": None},
        {"AI_ENABLED": True, "GEMINI_API_KEY": SecretStr("")},
    ],
)
def test_gateway_is_disabled_without_flag_or_key(overrides: dict[str, Any]) -> None:
    with pytest.raises(AiDisabled):
        GeminiGateway.from_settings(Settings(**overrides))


def _once(*outcomes: Any) -> tuple[GeminiGateway, FakeClient]:
    client = FakeClient(*outcomes)
    return GeminiGateway(client, max_retries=0, sleep=lambda _seconds: None), client


def test_fallback_runs_after_503_504_or_404() -> None:
    gw, client = _once(api_error(503), response("json_ok.json"))
    parsed, model = generate_with_fallback(
        gw, model="primary", fallback="backup", system="s", parts=["x"], response_schema=SCHEMA
    )
    assert model == "backup"
    assert parsed["dish"]
    assert [call["model"] for call in client.models.calls] == ["primary", "backup"]


def test_fallback_is_skipped_for_other_failures_and_when_unset() -> None:
    gw, client = _once(api_error(500))
    with pytest.raises(AiUnavailable):
        generate_with_fallback(
            gw, model="primary", fallback="backup", system="s", parts=["x"], response_schema=SCHEMA
        )
    assert [call["model"] for call in client.models.calls] == ["primary"]

    gw, client = _once(api_error(503))
    with pytest.raises(AiUnavailable):
        generate_with_fallback(
            gw, model="primary", fallback="", system="s", parts=["x"], response_schema=SCHEMA
        )
    assert len(client.models.calls) == 1


def test_404_switches_to_the_fallback() -> None:
    gw, client = _once(api_error(404), response("json_ok.json"))
    _parsed, model = generate_with_fallback(
        gw, model="primary", fallback="backup", system="s", parts=["x"], response_schema=SCHEMA
    )
    assert model == "backup"
    assert [call["model"] for call in client.models.calls] == ["primary", "backup"]


def test_request_budget_stops_retries_and_the_fallback() -> None:
    clock = {"now": 0.0}

    class _Slow(FakeClient):
        def __init__(self) -> None:
            super().__init__(api_error(503), response("json_ok.json"))

        def generate(self) -> None:
            clock["now"] += 30

    client = _Slow()
    original = client.models.generate_content

    def generate_content(**kwargs: Any) -> Any:
        client.generate()
        return original(**kwargs)

    client.models.generate_content = generate_content  # type: ignore[method-assign]
    gateway = GeminiGateway(
        client,
        max_retries=2,
        sleep=lambda seconds: clock.__setitem__("now", clock["now"] + seconds),
        clock=lambda: clock["now"],
    )
    with pytest.raises(AiBusy):
        generate_with_fallback(
            gateway,
            model="primary",
            fallback="backup",
            system="s",
            parts=["x"],
            response_schema=SCHEMA,
            budget_seconds=25,
        )
    assert [call["model"] for call in client.models.calls] == ["primary"]


def test_stream_budget_is_the_wait_for_the_first_token() -> None:
    clock = {"now": 0.0}

    class _Models:
        def generate_content_stream(self, **_kwargs: object) -> Iterator[Any]:
            clock["now"] = 30
            yield types.GenerateContentResponse()

    class _Client:
        models = _Models()

    gateway = GeminiGateway(
        _Client(), max_retries=0, sleep=lambda _seconds: None, clock=lambda: clock["now"]
    )
    with pytest.raises(AiBusy):
        list(
            gateway.stream_chat("primary", "system", [], [], first_token_seconds=25, max_seconds=60)
        )
