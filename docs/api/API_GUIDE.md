# NutriGuide API guide

For the Flutter app. The only contract is [`openapi.json`](openapi.json) in this folder (API `1.3.0`). If this guide and that file disagree, the file wins. Every route in this version is implemented. Screen work can use the mock server below; the examples in the file are what it returns.

Base URL path prefix: `/api/v1`.

## 1. Generate the Dart client

Pin the wrapper and the generator:

```json
{
  "generator-cli": { "version": "7.26.0" }
}
```

Save that as `openapitools.json` in the directory you run the command from, then:

```bash
npx @openapitools/openapi-generator-cli@2.41.0 generate \
  -i docs/api/openapi.json \
  -g dart-dio \
  -o mobile/packages/nutriguide_api
```

`7.26.0` is the OpenAPI Generator release (2026-10-06). `@openapitools/openapi-generator-cli@2.41.0` is the Node wrapper that downloads it.

Each `operationId` is the method name (`get_day_view`, `create_consumption_log`, …). The generator groups methods by tag (`auth`, `account`, `profile`, `meals`, `plans`, …), so a call looks like the plans client’s `get_day_view`.

## 2. Mock server

From the repository root:

```bash
npx @stoplight/prism-cli@5 mock docs/api/openapi.json
```

Prism listens on port **4010**. It serves each operation’s example, so a screen can be built before the handler exists.

```bash
curl -H "Authorization: Bearer dev" http://127.0.0.1:4010/api/v1/days/2026-10-20
```

## 3. Auth

`GET /health`, `GET /reference`, and the four `/auth/*` routes are public. Everything else needs

```http
Authorization: Bearer <access_token>
```

1. `POST /auth/register` or `POST /auth/login` returns `access_token`, `refresh_token`, `token_type` (`bearer`), and `expires_in` (seconds). The access token lasts **15 minutes** (`expires_in` is 900). The refresh token lasts **30 days**.
2. Send the access token on later calls.
3. On **401** `UNAUTHORIZED`, call `POST /auth/refresh` with the refresh token and replace both tokens.
4. On **401** `TOKEN_REUSED`, the refresh token was already used. That revokes the whole family: log the user out. Do not keep retrying refresh.
5. `POST /auth/logout` sends the refresh token and returns **204**.
6. Each `/auth/*` route allows **10 requests per minute** from one client address. The next one is **429** `RATE_LIMITED` with `Retry-After`.

`GET /me` includes `has_profile`. False opens onboarding; true opens Home. `DELETE /me` deletes the account and its data (**204**).

## Onboarding flow

1. Call `GET /reference` with no token. It returns conditions, allergens, cuisines, and the closed lists. Names follow `Accept-Language` (Arabic when the header is missing).
2. Call `PUT /me/profile` with the choices and `current_weight_kg` on the first save. Read `screening` and `target` from that response. `screening.eligible: false` is a normal **200**: `target` is null, and a target that was already current is closed.
3. `GET /me` field `has_profile` decides the screen: false opens onboarding, true opens Home.

## 4. Language, time, and numbers

Send `Accept-Language: ar` (the default) or `en`. Response fields named `name`, and meal `steps`, use that language. Steps fall back to Arabic. Do not add the header as a generated parameter; send it on the Dio client.

| Value | Wire format |
|---|---|
| Date | `YYYY-MM-DD` |
| Instant | ISO-8601 with a timezone (`2026-10-20T08:15:00Z`) |
| Clock time | `HH:MM` |

Measured amounts are JSON numbers. The server will round them to 3 decimal places when the handlers exist. IDs are integers. `client_uuid` and `op_id` are UUIDs you generate on the device.

Query `from` and `to` are inclusive. Plans and the shopping list accept at most **31** days. Adherence and weights accept at most **92** days. A longer range is **422** `VALIDATION_ERROR`.

Lists that can grow take `limit` (default 20, maximum 50) and `offset` (default 0) and return `{ "items": [...], "total": N }`.

## 5. Offline and the planner

Write a new UUID into `client_uuid` (and `op_id` for sync) before the request leaves the phone. Retry the same body with the same id after a network failure. The same id and the same content come back **200** with `status: DUPLICATE`. The same id with different content is **409** `CLIENT_UUID_CONFLICT`.

`POST /sync/batch` sends 1 to 500 of those writes. `GET /sync/changes?since=` pulls what the server has stored since that instant.

`GET /plans?from=&to=` reads the days that already have a plan. Generating a week is described under Weekly plan.

## Weekly plan

The app calls `POST /plans/days` seven times in sequence, one date at a time, and shows progress (day 3 of 7). Each call stores that day, so the first day can be shown as soon as it returns. On **503** `PLANNER_BUSY`, wait the number of seconds in the `Retry-After` header, then retry that same day. On **503** `PLANNER_TIMEOUT`, show "could not build the plan now, try again". Do not retry that error in a loop.

Logging a plan item, swapping, and saving a meal preference also write learning events on the server. The app only posts `IMPRESSION`, `VIEW`, `SAVE`, `RATE`, `COOK`, and `SKIP` to `POST /interactions`. `RATE` must include `value` from 1 to 5.

`algorithm_version` is `cpsat_v2_learned` when the server uses what it learned from these events to choose between meals that already pass every health rule, and `cpsat_v1` when learning is off or could not run. Both have the same nutrition rules and the same `stats`. Older plans keep their version.

Each plan item has `reason_codes`. Show at most the first two the app has a label for and skip unknown codes:

| Code | Meaning |
|---|---|
| LEARNED_PREFERENCE | Chosen because the user's own logs, swaps, ratings, and likes suggest they will enjoy it (at least 5 of the user's events). Always first when present. |
| FITS_KCAL_TARGET | Energy within 15% of that slot's target. |
| HIGH_PROTEIN | Protein gives at least 20% of the meal's energy. |
| LOW_SODIUM, LOW_SUGAR, LOW_SATURATED_FAT | Low per 100 g (drink thresholds for drinks). |
| HIGH_FIBER | At least 6 g fiber per 100 g. |
| SUITS_CONDITION_{CODE} | Within that condition's per-meal limits and avoided tags. |
| MATCHES_LIKED_INGREDIENT | Contains an ingredient the user marked as liked. |

`GET /plan-items/{plan_item_id}/alternatives` lists, for a user with learning events, the meals the server expects them to like first, then the nearest in kcal. Every alternative still passes the same swap checks.

## Logging

Generate one `client_uuid` per user action and keep that same id for every retry of that action. A log, a glass of water, and a learning event each get their own id. **200** with `status: DUPLICATE` means the action was already stored; do not create a second row. The same id with different content is **409** `CLIENT_UUID_CONFLICT`.

A correction is a new action. Send a new id in `new_client_uuid`. Reusing the original log's `client_uuid` conflicts with the row already stored.

Send `consumed_at` as an ISO-8601 instant that includes its offset (`2026-10-20T08:15:00+02:00` or `Z`). The server turns that instant into the user's local date. A time more than 5 minutes ahead of the server is **422** `CLOCK_SKEW`. A local date more than 30 days before the user's today is **422** `VALIDATION_ERROR`. A plan item can be logged only on that item's plan date.

`POST /consumption-logs` with `kind: FOOD` logs one food from ingredient search (`food_id` and grams). From `1.3.0`, `kind: DISH` logs an off-catalog dish (see Smart assistant). When a plan-item log is created, the server writes `ACCEPT`. The app does not send `ACCEPT`. A duplicate plan-item log does not write `ACCEPT` again, and neither a correction nor a deletion writes one.

## Progress

`GET /adherence?from=&to=` returns one row per day in the inclusive range and `streak`, the number of consecutive `ACHIEVED` days ending on `to`. The range is at most **92** days. A longer range is **422** `VALIDATION_ERROR`. Each day uses the same fields as the adherence block of `GET /days/{date}`. From `1.3.0`, a daily maximum whose total is unknown (a logged product or dish item does not state that nutrient, often cholesterol) is listed in `unknown_max_per_day` and `incomplete_nutrients` is true. It is not in `exceeded_limits`, and the status is decided by the known limits only. Show it as "not enough data for cholesterol", never as exceeded or as zero. Unknown energy still makes the day `NOT_ACHIEVED`.

`GET /weights?from=&to=` returns that user's weights in the same kind of range, ordered by date, also at most 92 days. `PUT /weights/{measured_on}` sends the device time in `updated_at`. An older `updated_at` comes back as `STALE_IGNORED` and leaves the stored weight in place. A Health Connect weight sets `source` to `HEALTH_CONNECT` and `external_id` to the record id (required together); sending that id again updates the same row. `PUT /daily-activity/{day}` stores that day's steps, sleep minutes and resting heart rate the same way (`ACTIVITY_PUT` in the sync batch). A null metric is unknown, not zero. A change of 1 kg or more on the latest day can replace the calorie target; `new_target_id` is set when that happens. `goal_reached` is true when the latest weight is within 1 kg of the goal weight.

## Offline sync

Keep an outbox of operations, each with its own `op_id`. Never send a correction or a delete for a log the server has not confirmed: edit or drop the queued create instead. Send the outbox in order, at most 500 operations in one `POST /sync/batch`. On a network failure, resend that same batch. Each operation has its own result: `CREATED`, `UPDATED`, `DUPLICATE`, or `REJECTED` with a `code`. `DUPLICATE` means that operation was already stored. Then call `GET /sync/changes?since=` with the last `server_time` and upsert rows by id, and remove the ids in the deleted lists.

## Offline catalog

`GET /catalog/snapshot` returns every active meal and a strong `ETag`. Store the body and the tag on the phone. On the next launch send that tag as `If-None-Match`. **304** with an empty body means the catalog has not changed: keep the local copy. **200** means replace the local copy and store the new tag. The response may be gzip-compressed. The snapshot's `dataset_version` is the catalog version; each meal's `dataset_version` is its own batch.

## Smart assistant (1.3.0)

All of it is additive. Numbers always come from the server's data (USDA-based foods, label values, condition limits); Gemini, in later phases, only names foods and words answers.

**Health readings.** `POST /health-readings` stores one blood-pressure or glucose reading under the phone's `client_uuid` (**201**; **200** `DUPLICATE` for a retry). A blood-pressure reading needs `systolic` and `diastolic` (`pulse` optional); a glucose reading needs `glucose_mgdl` and `glucose_context` (`FASTING`, `BEFORE_MEAL`, `AFTER_MEAL_2H`, `RANDOM`). `source` is `MANUAL` by default; a Health Connect record sends `source: HEALTH_CONNECT` and its `external_id`, and a newer version of the same record replaces the stored one (**200** `UPDATED`). `measured_at` and `updated_at` follow the weight clock rule (`CLOCK_SKEW`). `PUT /health-readings/{client_uuid}` replaces the values when `updated_at` is newer, otherwise **200** `STALE_IGNORED`; `kind`, `source` and `external_id` never change. `DELETE /health-readings/{client_uuid}` tombstones it (**204**, also when already deleted). `GET /health-readings?from=&to=&kind=` lists active readings by local date (at most 92 days).

Every reading carries `category` and `urgent`. Blood pressure follows AHA/ACC 2017, unchanged in the 2025 AHA/ACC guideline (`BP_NORMAL` below 120/80, `BP_ELEVATED` 120-129 and below 80, `BP_STAGE_1` 130-139 or 80-89, `BP_STAGE_2` 140+ or 90+, `BP_CRISIS` above 180 and/or 120). Glucose follows the ADA targets (`GLUCOSE_IN_TARGET` 80-130 fasting or before a meal, below 180 after a meal or random; `GLUCOSE_BELOW_TARGET`, `GLUCOSE_ABOVE_TARGET`; `GLUCOSE_LOW` below 70; `GLUCOSE_HIGH` above 250). `urgent` is true for a crisis and for glucose below 54 or above 250: show the safety screen.

`GET /health-readings/insights?days=30` (1 to 92) returns observations, never a diagnosis: `blood_pressure` compares the mean morning systolic (04:00-12:00 local) after days whose logged sodium was over the user's limit with days within it; `glucose` gives the mean after-meal glucose by tercile of the carbohydrate logged 1-3 hours before. A part is `null` while any group has fewer than 4 values. Word it as "on days when ..., your readings were ...".

**Products.** `GET /products/{barcode}` takes an EAN/UPC barcode (8 to 14 digits with a valid check digit, else `VALIDATION_ERROR`). The user's own label scan wins; otherwise the server's Open Food Facts copy, refreshed after 30 days. `per100` holds the label values per 100 g (`null` = not on the label; salt = sodium x 2.5). `PRODUCT_NOT_FOUND` (**404**) means no product or no usable nutrition: offer the label scan. `PRODUCT_LOOKUP_BUSY` (**503**) means the server's share of the Open Food Facts limit is used up for this minute; `PRODUCT_LOOKUP_UNAVAILABLE` (**503**) that Open Food Facts failed and nothing is cached. `POST /products/{barcode}/label` stores the values the user confirmed, for that user only.

`evaluation` is personal: four FSA traffic lights (`fat`, `saturates`, `sugars`, `salt`: `LOW`, `MEDIUM`, `HIGH`, `UNKNOWN`), `grade` `A`-`D`, `reasons` (up to 3; `code` such as `SALT_HIGH` is a text key for the app, `condition` says which condition made it weigh more), and `allergen_conflicts` (the user's avoided allergens found on the label).

The lights follow the UK front-of-pack guide (Department of Health / FSA, November 2016, Tables 2-3). `criteria` is `DRINK` for products Open Food Facts files under beverages (`is_drink: true`; a label scan sends `is_drink`), which use the per 100 ml values, otherwise `FOOD` (per 100 g, also for food sold by volume). When the serving is larger than 100 g (food) or 150 ml (drink), a nutrient above the per-portion limit is `HIGH` whatever its per-100 value: `light_basis.<nutrient>` is then `PER_PORTION`, and that reason carries `basis: PER_PORTION` and `per_portion` (grams in one serving). A `grade` is given only when all four lights are known; otherwise `grade` and `score` are `null` and `grade_reason` is `INSUFFICIENT_DATA`, while the known lights and reasons are still there. After the score letter, caps stop a grade looking better than its worst relevant light (WHO, *Guideline: Sugars intake for adults and children*, 2015: sugars in fruit juice count as free sugars). Any HIGH light caps the grade at C (`grade_capped_by: HIGH_LIGHT`); a HIGH light on a nutrient that weighs more than 1 for one of the user's conditions caps it at D (`HIGH_CONDITION_NUTRIENT`); a MEDIUM light on such a nutrient caps it at B (`MEDIUM_CONDITION_NUTRIENT`); a drink with sugars MEDIUM caps it at B for every user (`DRINK_SUGARS_MEDIUM`). The field is null when no cap lowered the letter. The final grade is the worse of the score letter and every cap.

**Dishes.** `POST /consumption-logs` with `kind: DISH` sends `label`, `consumed_at`, optional `slot`, and 1 to 20 `items`, each `{ingredient_id | product_barcode, label, grams}`. Look a product up first; an unknown one is `PRODUCT_NOT_FOUND`, an unknown ingredient `INGREDIENT_NOT_FOUND`. The response has `kind: DISH`, the dish `label` as `name`, the total grams, `items`, and nutrients the server summed; a nutrient one item lacks stays `null`. A dish is not corrected: delete it and log it again. The same body works inside `CONSUMPTION_CREATE` in the sync batch.

**Sync.** The batch accepts `READING_CREATE` (`reading` = the POST body), `READING_UPDATE` (`client_uuid` and `reading` = the PUT body) and `READING_DELETE` (`client_uuid`). An applied update or delete is `UPDATED`; a retry or a stale write is `DUPLICATE`. `GET /sync/changes` adds `health_readings` (written after the cutoff) and `deleted_health_reading_uuids`.

**AI access.** `GET /ai/status` returns `enabled` (false when the server has AI off or no key: hide the AI features), `consent_at`, `age_ok`, today's `chat` and `vision` quota (`limit`, `remaining`), and `resets_at` (the user's next local midnight). `POST /ai/consent` records the one-time consent after the app showed what is sent to Google Gemini (**503** `AI_DISABLED` when AI is off, **403** `AI_AGE_RESTRICTED` under 18); repeating it keeps the first `consent_at`. `DELETE /ai/consent` withdraws it. The AI routes of the next phases answer **403** `AI_CONSENT_REQUIRED` without consent and **429** `AI_QUOTA_EXCEEDED` when the user's own quota for today is used. **503** `AI_BUSY` means the AI is busy for everyone (Gemini's rate limit, or the server's project-wide daily cap, which resets at midnight Pacific time); the user's quota is not charged, so offer to try later.

**Vision.** `POST /vision/meal` and `POST /vision/label` take one multipart field `image` (jpeg, png or webp, at most 2 MB). The server strips EXIF, downscales to 1024 px, and does not store the file. The meal response names the dish and up to 8 items with estimated grams, matches catalog meals (top 3, score at least 0.35) and ingredients, and adds a nutrition preview and a Layer 1 safety verdict computed here, never by the model. `model` is the id that answered; a fallback model is used only after the primary model's retries end in 503 or 504. A label response is per-100 g values for the user to confirm with `POST /products/{barcode}/label`. The same AI error codes apply, plus `VALIDATION_ERROR` for a bad file.

## 6. Errors

Every error body is `application/problem+json`:

```json
{
  "type": "about:blank",
  "title": "Validation error",
  "status": 422,
  "code": "VALIDATION_ERROR",
  "request_id": "...",
  "errors": [{ "loc": ["body", "password"], "msg": "...", "type": "..." }]
}
```

Branch on `code`, not on the title. `errors` is present for `VALIDATION_ERROR`. `reasons` is present for `NOT_ELIGIBLE` and `SWAP_REJECTED`. An ineligible user is not an error on `PUT /me/profile`: the body comes back with `screening.eligible: false` and the app shows the general mode.

Statuses already produced by the server, and the statuses later passes will use for the codes in the contract:

| Code | HTTP |
|---|---|
| UNAUTHORIZED | 401 |
| INVALID_CREDENTIALS | 401 |
| TOKEN_INVALID | 401 |
| TOKEN_REUSED | 401 |
| FORBIDDEN | 403 |
| AI_CONSENT_REQUIRED | 403 |
| AI_AGE_RESTRICTED | 403 |
| NOT_FOUND | 404 |
| PROFILE_NOT_FOUND | 404 |
| MEAL_NOT_FOUND | 404 |
| FOOD_NOT_FOUND | 404 |
| LOG_NOT_FOUND | 404 |
| PLAN_ITEM_NOT_FOUND | 404 |
| READING_NOT_FOUND | 404 |
| INGREDIENT_NOT_FOUND | 404 |
| PRODUCT_NOT_FOUND | 404 |
| METHOD_NOT_ALLOWED | 405 |
| EMAIL_TAKEN | 409 |
| NOT_ELIGIBLE | 409 |
| NO_TARGET | 409 |
| NO_WEIGHT | 409 |
| CONDITION_CONFLICT | 409 |
| PLAN_ITEM_ALREADY_LOGGED | 409 |
| CLIENT_UUID_CONFLICT | 409 |
| VALIDATION_ERROR | 422 |
| UNKNOWN_CODE | 422 |
| NO_FEASIBLE_PLAN | 422 |
| INCOMPLETE_NUTRITION | 422 |
| SWAP_REJECTED | 422 |
| CLOCK_SKEW | 422 |
| TARGET_VALIDATION | 422 |
| INVALID_TIMEZONE | 422 |
| AI_BLOCKED | 422 |
| RATE_LIMITED | 429 |
| AI_QUOTA_EXCEEDED | 429 |
| INTERNAL_ERROR | 500 |
| NOT_IMPLEMENTED | 501 |
| DATABASE_UNAVAILABLE | 503 |
| PLANNER_BUSY | 503 |
| PLANNER_TIMEOUT | 503 |
| SERVICE_UNAVAILABLE | 503 |
| PRODUCT_LOOKUP_BUSY | 503 |
| PRODUCT_LOOKUP_UNAVAILABLE | 503 |
| AI_DISABLED | 503 |
| AI_BUSY | 503 |
| AI_UNAVAILABLE | 503 |

`NOT_IMPLEMENTED` goes away as each route is filled in. Each operation’s description ends with `Error codes:` listing the codes it will return after that. Those lists do not include 501.

## 7. Screens

Paths are under `/api/v1`. This is the plan’s screen table, with food search replaced by ingredient search.

| Screen | Endpoints |
|---|---|
| Sign in and register | `POST /auth/register`, `POST /auth/login`, `POST /auth/refresh`, `POST /auth/logout` |
| Where to open | `GET /me` (`has_profile`) |
| Onboarding | `GET /reference`, `GET /ingredients?q=`, `PUT /me/profile` |
| Screening and targets | `GET /me/targets` |
| Home (today) | `GET /days/{date}` |
| Meal detail | `GET /meals/{meal_id}`, `GET /plan-items/{plan_item_id}/alternatives`, `POST /plan-items/{plan_item_id}/swap` |
| Log food | `POST /consumption-logs`, `POST /consumption-logs/{log_id}/correction`, `DELETE /consumption-logs/{log_id}`, `GET /ingredients?q=`, `GET /meals?q=` |
| Week plan | `GET /plans?from=&to=`, `POST /plans/days` once per day |
| Progress | `GET /adherence?from=&to=`, `GET /weights?from=&to=` |
| Log weight | `PUT /weights/{measured_on}` |
| Water | `GET /water?date=`, `POST /water-logs`, `DELETE /water-logs/{log_id}` |
| Reminders | Nothing stored on the server. Read `reminders_default_off` on the water goal. |
| Profile | `GET /me/profile`, `PUT /me/profile`. Language and dark mode stay on the phone. |
| Meal preferences | `GET /me/meal-prefs`, `PUT /me/meal-prefs/{meal_id}`, `DELETE /me/meal-prefs/{meal_id}` |
| Shopping list | `GET /shopping-list?from=&to=` |
| Learning events | `POST /interactions` |
| Delete account | `DELETE /me` |
| Offline | `POST /sync/batch`, `GET /sync/changes?since=`, `GET /catalog/snapshot` |
| Health readings (1.3.0) | `GET /health-readings?from=&to=`, `POST /health-readings`, `PUT /health-readings/{client_uuid}`, `DELETE /health-readings/{client_uuid}`, `GET /health-readings/insights?days=` |
| Barcode scan (1.3.0) | `GET /products/{barcode}`, `POST /products/{barcode}/label`, then `POST /consumption-logs` with `kind: DISH` |
| AI consent (1.3.0) | `GET /ai/status`, `POST /ai/consent`, `DELETE /ai/consent` |
| Dish photo (1.3.0) | `POST /vision/meal`, `POST /vision/label` |

### Shopping list

`GET /shopping-list?from=&to=` sums the non-optional ingredient grams of the current plans in the inclusive range (at most 31 days). Tap water (ingredient code `WATER`) is cooking water and is left out. Each item has `ingredient_id`, `name`, `grams`, `meals` (how many plan items use it), and, from `1.2.0`:

- `category_code`: the USDA SR Legacy food group code of the ingredient's food, for example `0100` dairy and eggs, `1100` vegetables, `2000` cereal grains and pasta. Empty when the food has no SR Legacy group.
- `category`: that group's name in the request language (`name_ar` for `ar`, `name_en` otherwise).

Items are sorted by `category_code`, then by name, so the app can draw one header per group. For one day send the same date as `from` and `to`. An older cached response has neither field: show it as one group.

`DIABETES_INSULIN` is in `GET /reference` with `is_supported: false`. Ask it only as the insulin question. The supported conditions are `DIABETES_T2`, `HYPERTENSION`, and `HEART_DISEASE`. There is no pregnancy, lactation, or kidney-disease field.

## 8. Contract stability

From `1.0.0` the contract is stable for the Flutter app. Changes are additive only: new optional fields, new endpoints, and new error codes. Clients must ignore unknown fields and treat an unknown error code as a generic error. A breaking change goes to `/api/v2`.

Changes:

- `1.1.0` (Step L.2): the reason code `LEARNED_PREFERENCE` and the plan version `cpsat_v2_learned`. Additive; no field, route, or error code changed.
- `1.2.0` (P2a): `ShoppingItem.category_code` and `ShoppingItem.category`, and the shopping list is sorted by food group, then name. Additive; no route or error code changed.
- `1.3.0` (v2 phase A): health readings, products by barcode with a personal evaluation, `kind: DISH` consumption logs (`ConsumptionLogOut.items`), AI consent and status, the `READING_*` sync operations and the two reading lists in the change feed, and the error codes `READING_NOT_FOUND`, `INGREDIENT_NOT_FOUND`, `PRODUCT_NOT_FOUND`, `PRODUCT_LOOKUP_BUSY`, `PRODUCT_LOOKUP_UNAVAILABLE`, `AI_DISABLED`, `AI_CONSENT_REQUIRED`, `AI_AGE_RESTRICTED`, `AI_QUOTA_EXCEEDED`, `AI_BUSY`, `AI_UNAVAILABLE`, `AI_BLOCKED`. Also `ProductOut.is_drink`, the evaluation's `criteria`, `light_basis` and `grade_reason`, a reason's `basis` and `per_portion`, and the adherence day's `unknown_max_per_day` and `incomplete_nutrients`. Additive: `ConsumptionLogOut.kind` gains the value `DISH`; no existing field was removed or retyped and no route changed. Behaviour change in the same release: a daily maximum with an unknown total is no longer reported as exceeded. Later in 1.3.0 the evaluation gained `grade_capped_by`: a grade is lowered so it is never better than its worst relevant light (see the products section). The same release adds `PUT /daily-activity/{day}`, the sync operation `ACTIVITY_PUT`, and optional `source`, `external_id` and `device_name` on `PUT /weights/{measured_on}` and `WEIGHT_PUT`. Phase C adds `POST /vision/meal` and `POST /vision/label`.
