"""List the flash models this key can use, then call GEMINI_VISION_MODEL once.

Run from backend/:  uv run python -m scripts.gemini_smoke [--record PATH] [--image PATH]

Prints model names that contain "flash", then the model id that answered, the outcome and
the latency. Never the key. With --image, the call is a vision read of that file and the
print includes is_food. With --record, a successful raw response is saved.
"""

from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path
from typing import Any

from google.genai import errors as genai_errors

from app.ai.gateway import AiError, GeminiGateway, MediaPart, generate_with_fallback
from app.core.config import get_settings
from app.services.vision import MEAL_SCHEMA, MEAL_SYSTEM, prepare_image

PROMPT = "Reply with the single word OK"
SCHEMA = {
    "type": "object",
    "properties": {"reply": {"type": "string"}},
    "required": ["reply"],
}


class _RecordingModels:
    def __init__(self, models: Any) -> None:
        self._models = models
        self.responses: list[Any] = []

    def generate_content(self, **kwargs: Any) -> Any:
        response = self._models.generate_content(**kwargs)
        self.responses.append(response)
        return response

    def list(self, **kwargs: Any) -> Any:
        return self._models.list(**kwargs)


class _RecordingClient:
    def __init__(self, client: Any) -> None:
        self.models = _RecordingModels(client.models)


def _wire_json(response: Any) -> dict[str, Any]:
    dumped: dict[str, Any] = response.model_dump(
        mode="json", by_alias=True, exclude_none=True, exclude={"sdk_http_response"}
    )
    return dumped


def _status(exc: BaseException) -> str:
    cause: BaseException | None = exc
    while cause is not None:
        if isinstance(cause, genai_errors.APIError):
            return f"HTTP {cause.code} {cause.status or ''}".strip()
        cause = cause.__cause__
    return type(exc).__name__


def _flash_names(client: Any) -> list[str]:
    names: list[str] = []
    for model in client.models.list():
        name = str(getattr(model, "name", "") or "")
        if "flash" in name:
            names.append(name)
    return names


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--record", type=Path, help="save the raw response here on success")
    parser.add_argument("--image", type=Path, help="send this image to the vision schema")
    args = parser.parse_args(argv)

    settings = get_settings()
    model = settings.GEMINI_VISION_MODEL
    try:
        real = GeminiGateway.from_settings(settings)
    except AiError as exc:
        print(f"model={model} outcome=disabled ({exc})")
        return 2
    try:
        for name in _flash_names(real._client):
            print(f"flash {name}")
    except Exception as exc:
        print(f"list outcome={_status(exc)}")

    recorder = _RecordingClient(real._client)
    gateway = GeminiGateway(recorder, max_retries=settings.GEMINI_MAX_RETRIES)
    if args.image is not None:
        raw = args.image.read_bytes()
        image = prepare_image(raw, "image/jpeg" if raw[:2] == b"\xff\xd8" else "image/png")
        parts: list[Any] = [MediaPart(image, "image/jpeg")]
        system, schema = MEAL_SYSTEM, MEAL_SCHEMA
    else:
        parts = [PROMPT]
        system, schema = "You are a test probe.", SCHEMA

    started = time.perf_counter()
    try:
        answer, answered = generate_with_fallback(
            gateway,
            model=model,
            fallback=settings.GEMINI_FALLBACK_MODEL.strip(),
            system=system,
            parts=parts,
            response_schema=schema,
        )
    except AiError as exc:
        seconds = time.perf_counter() - started
        print(f"model={model} outcome={_status(exc)} seconds={seconds:.2f}")
        return 1
    seconds = time.perf_counter() - started
    extra = ""
    if args.image is not None:
        extra = f" is_food={answer.get('is_food')!r}"
    else:
        extra = f" reply={answer.get('reply')!r}"
    print(f"model={answered} outcome=HTTP 200 seconds={seconds:.2f}{extra}")
    if args.record is not None and recorder.models.responses:
        wire = _wire_json(recorder.models.responses[-1])
        args.record.write_text(json.dumps(wire, ensure_ascii=False, indent=2) + "\n")
        print(f"recorded {args.record}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
