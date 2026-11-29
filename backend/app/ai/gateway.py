"""The one place that talks to Gemini (google-genai SDK), so tests can replace it.

Gemini identifies and phrases; it never supplies numbers we show as facts. Callers build
their input with app.ai.privacy and pass only that. Errors are typed: AiDisabled (no key or
AI_ENABLED false), AiQuotaExceeded (Gemini 429 after the retries), AiUnavailable (timeout,
5xx, malformed output), AiBlocked (the model refused the input or its answer).
"""

from __future__ import annotations

import json
import logging
import time
from collections.abc import Callable, Iterator, Mapping, Sequence
from dataclasses import dataclass, field
from functools import lru_cache
from typing import Any, Final, Literal, Protocol

import httpx
from google import genai
from google.genai import errors as genai_errors
from google.genai import types

from app.core.config import Settings, get_settings

logger = logging.getLogger("nutriguide.ai")

RETRY_STATUSES: Final = frozenset({429, 500, 502, 503, 504})
BACKOFF_SECONDS: Final = 1.0  # doubled after each failed attempt
_BLOCK_FINISH_REASONS: Final = frozenset(
    {
        "SAFETY",
        "PROHIBITED_CONTENT",
        "BLOCKLIST",
        "SPII",
        "IMAGE_SAFETY",
        "IMAGE_PROHIBITED_CONTENT",
        "MODEL_ARMOR",
    }
)


class AiError(Exception):
    pass


class AiDisabled(AiError):  # noqa: N818 - names fixed by the v2 spec
    """AI_ENABLED is false or GEMINI_API_KEY is missing."""


class AiUnavailable(AiError):  # noqa: N818 - names fixed by the v2 spec
    """Timeout, network failure, a 5xx after the retries, or output we cannot use."""


class AiQuotaExceeded(AiError):  # noqa: N818 - names fixed by the v2 spec
    """Gemini kept answering 429 (the project's upstream quota, not the user's daily one)."""


class AiBlocked(AiError):  # noqa: N818 - names fixed by the v2 spec
    """The model refused the prompt or stopped its answer for safety."""


@dataclass(frozen=True)
class MediaPart:
    """Image or audio bytes; callers strip metadata (EXIF) before building one."""

    data: bytes
    mime_type: str


Part = str | MediaPart


@dataclass(frozen=True)
class ToolCall:
    name: str
    args: Mapping[str, Any]
    call_id: str | None = None


@dataclass(frozen=True)
class ToolResult:
    name: str
    result: Mapping[str, Any]
    call_id: str | None = None


@dataclass(frozen=True)
class ChatMessage:
    role: Literal["user", "model"]
    parts: Sequence[Part | ToolCall | ToolResult]


@dataclass(frozen=True)
class ToolSpec:
    name: str
    description: str
    parameters: Mapping[str, Any] = field(default_factory=dict)  # JSON schema


@dataclass(frozen=True)
class TextDelta:
    text: str


ChatEvent = TextDelta | ToolCall


class AiGateway(Protocol):
    def generate_json(
        self,
        model: str,
        system: str,
        parts: Sequence[Part],
        response_schema: Mapping[str, Any],
    ) -> dict[str, Any]: ...

    def stream_chat(
        self,
        model: str,
        system: str,
        history: Sequence[ChatMessage],
        tools: Sequence[ToolSpec],
    ) -> Iterator[ChatEvent]: ...


def _sdk_part(part: Part | ToolCall | ToolResult) -> types.Part:
    if isinstance(part, str):
        return types.Part(text=part)
    if isinstance(part, MediaPart):
        return types.Part.from_bytes(data=part.data, mime_type=part.mime_type)
    if isinstance(part, ToolCall):
        return types.Part(
            function_call=types.FunctionCall(id=part.call_id, name=part.name, args=dict(part.args))
        )
    return types.Part(
        function_response=types.FunctionResponse(
            id=part.call_id, name=part.name, response=dict(part.result)
        )
    )


def _contents(history: Sequence[ChatMessage]) -> list[types.Content]:
    return [
        types.Content(role=message.role, parts=[_sdk_part(part) for part in message.parts])
        for message in history
    ]


def _tools(specs: Sequence[ToolSpec]) -> list[types.Tool] | None:
    if not specs:
        return None
    declarations = [
        types.FunctionDeclaration(
            name=spec.name,
            description=spec.description,
            parameters_json_schema=dict(spec.parameters) or None,
        )
        for spec in specs
    ]
    return [types.Tool(function_declarations=declarations)]


def _raise_if_blocked(response: Any) -> None:
    feedback = getattr(response, "prompt_feedback", None)
    if feedback is not None and getattr(feedback, "block_reason", None):
        raise AiBlocked(f"prompt blocked: {feedback.block_reason}")
    for candidate in getattr(response, "candidates", None) or []:
        reason = getattr(candidate, "finish_reason", None)
        name = getattr(reason, "value", reason)
        if isinstance(name, str) and name in _BLOCK_FINISH_REASONS:
            raise AiBlocked(f"answer stopped: {name}")


class GeminiGateway:
    """google-genai client with a timeout, retries with backoff on 429/5xx, typed errors."""

    def __init__(
        self,
        client: Any,
        *,
        max_retries: int,
        sleep: Callable[[float], None] = time.sleep,
    ) -> None:
        self._client = client
        self._max_retries = max_retries
        self._sleep = sleep

    @classmethod
    def from_settings(cls, settings: Settings) -> GeminiGateway:
        if not settings.AI_ENABLED or settings.GEMINI_API_KEY is None:
            raise AiDisabled("AI is turned off or GEMINI_API_KEY is not set")
        key = settings.GEMINI_API_KEY.get_secret_value()
        if not key:
            raise AiDisabled("GEMINI_API_KEY is empty")
        client = genai.Client(
            api_key=key,
            http_options=types.HttpOptions(timeout=int(settings.GEMINI_TIMEOUT_SECONDS * 1000)),
        )
        return cls(client, max_retries=settings.GEMINI_MAX_RETRIES)

    def _with_retries[T](self, call: Callable[[], T]) -> T:
        attempt = 0
        while True:
            try:
                return call()
            except genai_errors.APIError as exc:
                retryable = exc.code in RETRY_STATUSES
                if not retryable or attempt >= self._max_retries:
                    if exc.code == 429:
                        raise AiQuotaExceeded("Gemini rate limit") from exc
                    raise AiUnavailable(f"Gemini error {exc.code}") from exc
            except (httpx.TimeoutException, httpx.TransportError) as exc:
                if attempt >= self._max_retries:
                    raise AiUnavailable(f"Gemini unreachable: {type(exc).__name__}") from exc
            self._sleep(BACKOFF_SECONDS * (2**attempt))
            attempt += 1

    def generate_json(
        self,
        model: str,
        system: str,
        parts: Sequence[Part],
        response_schema: Mapping[str, Any],
    ) -> dict[str, Any]:
        """One structured answer that matches response_schema (a JSON schema)."""
        config = types.GenerateContentConfig(
            system_instruction=system,
            response_mime_type="application/json",
            response_json_schema=dict(response_schema),
        )
        contents = [types.Content(role="user", parts=[_sdk_part(part) for part in parts])]
        started = time.perf_counter()
        response = self._with_retries(
            lambda: self._client.models.generate_content(
                model=model, contents=contents, config=config
            )
        )
        logger.info("gemini json model=%s seconds=%.3f", model, time.perf_counter() - started)
        _raise_if_blocked(response)
        try:
            parsed = json.loads(response.text or "")
        except (TypeError, ValueError) as exc:
            raise AiUnavailable("Gemini returned no valid JSON") from exc
        if not isinstance(parsed, dict):
            raise AiUnavailable("Gemini JSON is not an object")
        return parsed

    def stream_chat(
        self,
        model: str,
        system: str,
        history: Sequence[ChatMessage],
        tools: Sequence[ToolSpec],
    ) -> Iterator[ChatEvent]:
        """Text deltas and tool calls as they arrive. Automatic function calling is off."""
        config = types.GenerateContentConfig(
            system_instruction=system,
            tools=_tools(tools),  # type: ignore[arg-type]
            automatic_function_calling=types.AutomaticFunctionCallingConfig(disable=True),
        )
        stream = self._with_retries(
            lambda: self._client.models.generate_content_stream(
                model=model, contents=_contents(history), config=config
            )
        )
        try:
            for chunk in stream:
                _raise_if_blocked(chunk)
                for candidate in chunk.candidates or []:
                    content = candidate.content
                    for part in (content.parts if content is not None else None) or []:
                        if part.function_call is not None and part.function_call.name:
                            yield ToolCall(
                                name=part.function_call.name,
                                args=dict(part.function_call.args or {}),
                                call_id=part.function_call.id,
                            )
                        elif part.text and not part.thought:
                            yield TextDelta(part.text)
        except genai_errors.APIError as exc:
            raise AiUnavailable(f"Gemini stream error {exc.code}") from exc
        except (httpx.TimeoutException, httpx.TransportError) as exc:
            raise AiUnavailable(f"Gemini stream broke: {type(exc).__name__}") from exc


_OVERLOAD_STATUSES: Final = frozenset({503, 504})


def _overload(exc: AiUnavailable) -> bool:
    cause = exc.__cause__
    return isinstance(cause, genai_errors.APIError) and cause.code in _OVERLOAD_STATUSES


def generate_with_fallback(
    gateway: AiGateway,
    *,
    model: str,
    fallback: str,
    system: str,
    parts: Sequence[Part],
    response_schema: Mapping[str, Any],
) -> tuple[dict[str, Any], str]:
    """The primary model, then `fallback` only after its retries ended in 503 or 504.

    Returns the parsed object and the model id that actually answered.
    """
    try:
        return gateway.generate_json(model, system, parts, response_schema), model
    except AiUnavailable as exc:
        if not fallback or fallback == model or not _overload(exc):
            raise
        logger.info("gemini fallback from=%s to=%s", model, fallback)
        return gateway.generate_json(fallback, system, parts, response_schema), fallback


@lru_cache
def _default_gateway() -> GeminiGateway:
    return GeminiGateway.from_settings(get_settings())


def get_ai_gateway() -> AiGateway:
    """FastAPI dependency; tests override it with a scripted fake. Raises AiDisabled."""
    return _default_gateway()
