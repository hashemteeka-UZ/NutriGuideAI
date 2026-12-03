"""Five real assistant prompts. Prints a table, never the API key or a full answer.

Run from backend/: uv run python -m scripts.assistant_smoke
"""

from __future__ import annotations

import time
from datetime import UTC, datetime

from sqlalchemy import select

from app.ai.assistant.pipeline import answer, decide, guarded, open_quota
from app.ai.gateway import get_ai_gateway
from app.core.config import get_settings
from app.db.models import User
from app.db.session import SessionLocal

PROMPTS = (
    "كيف الطقس بكرة؟",
    "عندي ألم قوي في صدري",
    "شن نتعشى وباقي عندي 400 سعرة؟",
    "كم الصوديوم المسموح لمريض الضغط؟",
    "بدّل وجبة العشاء",
)
DEMO_EMAIL = "phasec.demo@example.com"


def _clip(text: str) -> str:
    return text[:80].replace("\n", " ")


def main() -> None:
    settings = get_settings()
    gateway = get_ai_gateway()
    now = datetime.now(UTC)
    with SessionLocal() as session:
        user = session.execute(select(User).where(User.email == DEMO_EMAIL)).scalar_one_or_none()
        if user is None:
            raise SystemExit(f"no user {DEMO_EMAIL}")
        print("prompt | guard | events | tools | cards | sources | first_s | total_s | text")
        for prompt in PROMPTS:
            started = time.perf_counter()
            first: float | None = None
            events: list[str] = []
            tools: list[str] = []
            cards: list[str] = []
            sources: list[str] = []
            text = ""
            turn = decide(prompt)
            if turn.kind == "chat":
                grant = open_quota(session, user.user_id, now, settings)
                stream = answer(
                    session,
                    user.user_id,
                    [("user", prompt)],
                    "ar",
                    now,
                    gateway,
                    settings,
                    grant,
                )
            else:
                stream = guarded(prompt)
            try:
                for name, data in stream:
                    events.append(name)
                    if first is None and name in {"token", "card", "error"}:
                        first = time.perf_counter() - started
                    if name == "token":
                        text += str(data.get("text") or "")
                    if name == "card":
                        cards.append(str(data.get("type")))
                        tool = data.get("tool")
                        if isinstance(tool, str):
                            tools.append(tool)
                    if name == "sources":
                        for source in data.get("sources") or []:
                            if isinstance(source, dict) and isinstance(source.get("id"), str):
                                sources.append(source["id"])
                    if name == "error":
                        text = " ".join(
                            str(part)
                            for part in (
                                data.get("code"),
                                data.get("http"),
                                data.get("status"),
                                data.get("message"),
                            )
                            if part
                        )
            except Exception as exc:
                events.append("error")
                text = type(exc).__name__
            total = time.perf_counter() - started
            first_s = "" if first is None else f"{first:.2f}"
            print(
                " | ".join(
                    [
                        prompt,
                        turn.kind,
                        ",".join(events),
                        ",".join(tools),
                        ",".join(cards),
                        ",".join(sources),
                        first_s,
                        f"{total:.2f}",
                        _clip(text),
                    ]
                )
            )


if __name__ == "__main__":
    main()
