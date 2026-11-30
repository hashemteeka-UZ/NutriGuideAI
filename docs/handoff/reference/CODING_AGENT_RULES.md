# AGENTS.md — rules for any coding agent working on NutriGuideAI

Applies to Codex, Cursor, Claude Code or any other coding agent. Read this file first.

## Project
NutriGuideAI: smart healthy meal-planning app using machine learning (graduation project).
- backend/: FastAPI (Python 3.12, uv), SQLAlchemy 2.0, Alembic, PostgreSQL 16, OR-Tools CP-SAT,
  numpy/scikit-learn ML (Hybrid LinUCB, Logistic Regression tag classifier), google-genai gateway.
- mobile/: Flutter 3.47.x, Riverpod 3, go_router, dio, Drift (offline-first, outbox sync),
  feature-first folders under lib/features, shared kit under lib/core.
- Contract: docs/api/openapi.json (API 1.3.x) + docs/api/API_GUIDE.md. Dart client is generated.
- History and decisions: docs/project/DEV_LOG_V2.md (latest), docs/project/DEV_JOURNAL.md,
  docs/PROJECT_CONTEXT_v4_21.md. Handoff summary: docs/handoff/.

## Read first (before writing code)
1. docs/handoff/05_FEATURES_STATUS.md and docs/handoff/09_ROADMAP_OPEN_TASKS.md
2. docs/project/DEV_LOG_V2.md
3. The files the task names. Reuse existing services and UI kit; never rebuild what exists.

## Non-negotiable rules
1. Fixed scope: health conditions ONLY type 2 diabetes, hypertension, heart disease; goals ONLY
   lose / maintain / gain. Never add other conditions, goals or muscle-building.
2. Numbers shown to users (kcal, nutrients, limits) come from our USDA-based data and services,
   never from an LLM.
3. Safety layer (rule-based Layer 1 + CP-SAT hard limits) is never weakened by ML or by the LLM.
4. Schema changes only through a new Alembic migration; register new tables/CHECKs/FKs in the
   integrity test registries and the migration hash file.
5. API changes are additive (1.3.x). Regenerate docs/api/openapi.json
   (uv run python -m scripts.export_openapi) and the Dart client (mobile/tool/regenerate_api.sh).
   Never hand-edit generated clients.
6. Layering: backend routers -> services -> db; no business logic in routers. Mobile: data ->
   state (Riverpod) -> UI inside each feature; respect the architecture import test.
7. Security: OWASP ASVS (backend) / MASVS (mobile). No secrets in git or logs (GEMINI_API_KEY,
   JWT_SECRET, DB URLs, signing key). Tokens in flutter_secure_storage. Release builds refuse http.
8. Arabic-first ARB strings, RTL layouts, existing design tokens (app_colors.dart, kit.dart,
   motion.dart). Visual richness (illustrations, icons, motion) in a wellness tone.
9. Every in-app health tip/advice needs a source listed in mobile/docs/advice_sources.md.
10. Emergency number constant is 191 (mobile/lib/core/emergency.dart).

## Speed and test economy
- Small passes: one or two features. Pick the safest option for small issues, note it, do not stop.
- No emulator, APK build or adb during development; verify UI with widget tests
  (320x640, Arabic + English, light + dark).
- Run only affected tests locally. Before each push run what CI runs for touched parts:
  backend: uv run ruff check . && uv run ruff format --check . && uv run mypy app
  (+ integrity/migration tests when a migration or model changes);
  mobile: dart format --output=none --set-exit-if-changed <changed files> && flutter analyze.
- Push after each logical step; GitHub Actions (ci.yml, mobile.yml) runs the full suites.
  Do not re-run unchanged suites. Never skip, disable or delete a test to get green.
- Never force-push shared branches. Commit messages: conventional style (feat/fix/docs(scope): ...).

## End of every phase: report + docs
Append to docs/project/DEV_LOG_V2.md: what was built (commits), why and alternatives rejected,
problems and solutions, commands and test counts, measured numbers, sources. Facts only.
Then print this report and STOP:
- Phase, branch, commits
- What was built / deviations from the brief
- Tests run locally (counts) and CI result per workflow
- Open questions for the supervisor
