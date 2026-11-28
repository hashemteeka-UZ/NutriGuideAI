"""One Gemini call through app.ai.gateway to check that the key and the model id work.

Run from backend/:  uv run python -m scripts.gemini_smoke [--record PATH]

Prints the model id, the outcome (HTTP status) and the latency, never the key. With --record,
a successful raw response is saved in the REST wire format the gateway tests load.
"""

from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path
from typing import Any

from google.genai import errors as genai_errors

from app.ai.gateway import AiError, GeminiGateway
from app.core.config import get_settings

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


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--record", type=Path, help="save the raw response here on success")
    args = parser.parse_args(argv)

    settings = get_settings()
    model = settings.GEMINI_CHAT_MODEL
    try:
        real = GeminiGateway.from_settings(settings)
    except AiError as exc:
        print(f"model={model} outcome=disabled ({exc})")
        return 2
    recorder = _RecordingClient(real._client)
    gateway = GeminiGateway(recorder, max_retries=0)

    started = time.perf_counter()
    try:
        answer = gateway.generate_json(model, "You are a test probe.", [PROMPT], SCHEMA)
    except AiError as exc:
        seconds = time.perf_counter() - started
        print(f"model={model} outcome={_status(exc)} seconds={seconds:.2f}")
        return 1
    seconds = time.perf_counter() - started
    print(f"model={model} outcome=HTTP 200 seconds={seconds:.2f} reply={answer.get('reply')!r}")
    if args.record is not None and recorder.models.responses:
        wire = _wire_json(recorder.models.responses[-1])
        args.record.write_text(json.dumps(wire, ensure_ascii=False, indent=2) + "\n")
        print(f"recorded {args.record}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
