# NutriGuideAI v2 — development log (Smart Assistant)

One entry per phase of the v2 master prompt. Facts only: what was built, why, what was rejected, problems met, exact commands and counts.

## Phase A — Backend foundation (2026-11-28)

Branch `feature/smart-assistant` from `main` (contains `e63ff88`). API `1.2.0` to `1.3.0`, additive.

### What was built

- **Migration 0007** (`e1d08a5`, `373d409`, `ef2943d`): tables `health_readings`, `product_cache`, `ai_usage`, `daily_activity`, `consumption_log_items`; `user_profiles.ai_consent_at`; `weight_logs` accepts `source = HEALTH_CONNECT` with `external_id` and `device_name`; `consumption_logs` accepts an off-catalog dish row (no meal, no food, `entry_label` set, total grams).
- **AI gateway** (`backend/app/ai/gateway.py`, `445860d`): the only place that calls Gemini, through the official `google-genai` SDK. Model ids, timeout (30 s) and retries (2) are settings. Retries on 429/5xx/timeouts with 1 s then 2 s backoff; a 400 is not retried. Typed errors `AiDisabled`, `AiQuotaExceeded`, `AiUnavailable`, `AiBlocked`. JSON mode and streaming (text and tool calls).
- **Privacy filter** (`backend/app/ai/privacy.py`): builds the only context that may be sent: condition codes, the goal, today's remaining kcal (step 50), sodium (step 100 mg) and carbohydrate (step 10 g), and allergy names. `assert_minimal` rejects any payload containing a forbidden key (user id, e-mail, name, birth date, age, sex, height, weight, blood-pressure and glucose values, time zone, EXIF, location, phone). Readings are not sent. Photo EXIF stripping belongs to the vision route (Phase C).
- **Consent, age gate, quotas** (`backend/app/services/ai_access.py`): consent timestamp, age at least 18 from the birth date, `ai_usage` counters per user and user-local day (chat 30, vision 10), `remaining` and `resets_at` (next local midnight).
- **Health readings** (`95d9632`): blood pressure (AHA 2017 categories, crisis above 180 and/or 120) and glucose (ADA targets; urgent below 54 or above 250); last-write-wins updates by device time; tombstone deletes; Health Connect upsert by `external_id`; insights that compare morning systolic after high-sodium days with other days, and after-meal glucose by carbohydrate tercile, only with at least 4 values per group.
- **Products** (`4f6fe57`): barcode validation (8 to 14 digits, GS1 check digit), Open Food Facts v3.6 client with a token bucket (15 reads per minute) and a contact User-Agent, 30-day cache with stale fallback, private label scans, and a personal evaluation: FSA traffic lights, grade A–D weighted by the user's conditions, up to 3 reasons, allergen conflicts.
- **Dish logging** (`825c8e8`): `kind: DISH` logs of up to 20 items (ingredients or scanned products); the server sums the nutrients; a nutrient is summed only when every item has it.
- **API** (`c2db178`, `216af6e`, `9e74864`): `/health-readings` (5 operations), `/products/{barcode}` and `/products/{barcode}/label`, `/ai/status`, `POST`/`DELETE /ai/consent`; DISH in `POST /consumption-logs` and in the sync batch; `READING_CREATE`/`READING_UPDATE`/`READING_DELETE` sync operations; readings in `GET /sync/changes`; 12 new error codes; `docs/api/openapi.json` regenerated; `API_GUIDE.md` section "Smart assistant (1.3.0)".

### Why, and alternatives rejected

- **`product_cache` has a surrogate key**, a partial unique index on `barcode` for shared Open Food Facts rows (`owner_user_id IS NULL`), and a unique `(owner_user_id, barcode)` for label scans. Rejected: `barcode` as primary key, because a user's label scan of the same barcode must not overwrite the shared row or another user's scan.
- **`name_ar` in `product_cache`** (`373d409`): Open Food Facts has `product_name_ar` for many Gulf products; the app is Arabic-first.
- **`health_readings` is addressed by `client_uuid`**, like logs and water, so an offline create, update and delete can be queued before the server id is known. `received_at` (server time) drives the change feed, because `updated_at` is device time and can be behind the feed cursor.
- **The gateway owns retries.** In `google-genai` 3.6.1 the sync client does no retries when `HttpOptions.retry_options` is unset (its tenacity policy is `stop_after_attempt(1)`), so the gateway retries itself with 1 s and 2 s backoff. Rejected: SDK retry options, because they would hide the attempt count from our tests and logs.
- **Coarse rounding of the remaining targets**: enough for "you have about 600 kcal left", while the exact intake of the day cannot be rebuilt from what Gemini receives.
- **Two quota errors**: `AI_QUOTA_EXCEEDED` (429) is the user's own daily quota; `AI_BUSY` (503) is Gemini's rate limit. The app shows different messages.
- **Open Food Facts v3.6 `nutrition`** (aggregated set) instead of the legacy `nutriments`; values whose `source` is `estimate` are ignored, because numbers must come from the label. Per 100 ml is treated as per 100 g, and the food FSA thresholds are used for drinks (simplification, see deviations).
- **DISH as a new log kind** rather than many FOOD rows sharing an `entry_group`: one row means one adherence entry, one delete and one sync operation, and the items keep their grams and source. A dish log cannot be corrected (422); the app deletes it and logs it again. Rejected: editing items in place, because a correction must stay an append-only new row.
- **`POST /ai/consent` returns 503 `AI_DISABLED` when AI is off**, while `GET /ai/status` always answers (with `enabled: false`), so the app can hide the AI features without an error path. `DELETE /ai/consent` added so consent can be withdrawn.

### Problems and solutions

- **Gemini returned 503, 504, 503** on the three recording attempts on 2026-11-28 (`gemini-3.8-flash`). The error fixtures `error_503.json` and `error_504.json` are those real bodies. The success fixtures (`json_ok`, `json_not_object`, `blocked_prompt`, `safety_stop`, `stream_text`, `stream_tool_call`) are **hand-written** in the REST wire format and validated by parsing them with the SDK's own `GenerateContentResponse.model_validate`. They should be replaced by recorded responses once Gemini answers.
- **Open Food Facts fixtures**: four are real responses (`found_nutella`, `found_arabic_spread`, `found_partial_muesli`, `not_found`); `derived_no_nutrition.json` is the muesli response with `nutrition` removed, because no live product without nutrition could be found while Open Food Facts search was down.
- **Pre-commit mypy checks the whole `app/`, including untracked files**, so a commit whose files depended on unstaged changes failed. Solution: commit in dependency order and stash unrelated paths during each commit.
- **First full-suite run failed: 54 of 1,936** (`tests/integrity`, plus `test_health` expecting `1.2.0`). The integrity registries (valid-row builders, CHECK, UNIQUE, partial-index and secondary-index cases, FK count) did not know the 0007 tables. Added builders for the five tables and 25 CHECK cases, 3 UNIQUE, 1 partial-unique and 1 secondary-index case.
- **That run also found a real hole**: `ck_consumption_logs_dish_requires_grams` accepted a dish with `grams_consumed = NULL`, because `NULL > 0` is unknown and an unknown CHECK passes. Fixed in 0007 before the push (`ef2943d`) with `grams_consumed IS NOT NULL AND ...`. The 0001 sibling CHECKs (`meal_requires_servings`, `food_requires_grams`) have the same NULL behaviour; frozen migrations were not changed.
- Ruff `N818` on the exception names the spec fixes (`AiDisabled`, ...): kept the names with a `noqa` and a reason.

### Commands and counts

```
cd backend
uv run ruff check . && uv run ruff format --check . && uv run mypy app alembic scripts
uv run python -m scripts.export_openapi --check
uv run pytest -q                      # full suite, run twice this phase
uv run pytest -q tests/integrity tests/api/test_health.py tests/test_models_metadata.py \
  tests/test_migration_files.py tests/test_migrations.py tests/services/test_dish_logging.py
```

- Full suite: run 1, 54 failed / 1,882 passed in 573 s; run 2, **1,983 passed** in 687 s.
- Fix loop between the runs: 1,209 passed in 45 s (touched tests only).
- New test files: `test_health_readings` 48, `test_products` 41, `test_privacy` 26, `test_smart_assistant` 19, `test_dish_logging` 16, `test_gateway` 15, `test_ai_access` 12 (177). The rest are parametrised contract and integrity cases for the new tables and routes.
- ruff: clean (250 files); mypy strict: clean (145 source files); OpenAPI export check: up to date.
- OpenAPI diff against `1.2.0`: 0 paths and 0 schemas removed; 7 paths and 23 schemas added; changed only additively: `ConsumptionLogOut` (`kind` gains `DISH`, optional `items`), `SyncBatch`, `SyncChanges`, `SyncConsumptionCreate`, `HealthResponse` (version example).
- No network in tests: `tests/conftest.py` sets `AI_ENABLED=false`, an empty `GEMINI_API_KEY` and `OFF_BASE_URL=http://off.invalid`; Gemini and Open Food Facts are replaced by fakes fed from the recorded fixtures.

### Deviations from the spec

- The Gemini success fixtures are hand-written, not recorded (Gemini 503/504 on every attempt).
- `derived_no_nutrition.json` is derived from a real response, not recorded as is.
- `DELETE /ai/consent` is an extra route (additive).
- `SyncChanges.health_readings` and `deleted_health_reading_uuids` are required in the response: an older client ignores unknown fields, so this is additive for clients.
- Per 100 ml is treated as per 100 g, and the food FSA thresholds are applied to drinks.
- AI error codes `AI_BUSY`, `AI_UNAVAILABLE`, `AI_BLOCKED` are mapped and documented but no route returns them until Phase C.
- The full suite ran twice, not once: the first run failed (above).

### Open questions

- A dish item without cholesterol leaves the dish's cholesterol unknown; for a heart-disease user, an unknown day value currently counts as "exceeded" in adherence. Keep it (cautious), or ignore unknown nutrients in adherence?
- Use separate FSA drink thresholds (half the food values for sugar, fat and saturates) for products sold per 100 ml?
