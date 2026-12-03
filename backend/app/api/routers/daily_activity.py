"""Daily steps, sleep and resting heart rate from Health Connect (v2)."""

from datetime import date

from fastapi import APIRouter, Depends, Request

from app.api.deps import CurrentUser, DbSession, Now, get_current_user
from app.api.errors import PROBLEM_RESPONSES, error_codes
from app.api.limiting import DEFAULT_RATE_LIMIT, limiter, plan_generation_key
from app.api.schemas.daily_activity import ActivityOut, ActivityPut
from app.services.daily_activity import ActivityInput, upsert_activity

router = APIRouter(tags=["activity"], dependencies=[Depends(get_current_user)])


@router.put(
    "/daily-activity/{day}",
    response_model=ActivityOut,
    responses=PROBLEM_RESPONSES,
    description=(
        "Create or replace the Health Connect totals of that local date: steps, sleep minutes "
        "and resting heart rate. A null metric is unknown, not zero. STALE_IGNORED keeps the "
        "stored row when updated_at is older. Sending the same day again with a newer "
        "updated_at replaces it (idempotent for a repeated sync).\n"
        + error_codes("UNAUTHORIZED", "CLOCK_SKEW", "VALIDATION_ERROR")
    ),
)
@limiter.limit(DEFAULT_RATE_LIMIT, key_func=plan_generation_key)
def put_activity(
    request: Request,
    day: date,
    body: ActivityPut,
    session: DbSession,
    user_id: CurrentUser,
    now: Now,
) -> ActivityOut:
    del request
    result = upsert_activity(
        session,
        user_id,
        day,
        ActivityInput(body.steps, body.sleep_minutes, body.resting_hr, body.updated_at),
        now,
    )
    session.commit()
    row = result.row
    return ActivityOut(
        day=row.day,
        steps=row.steps,
        sleep_minutes=row.sleep_minutes,
        resting_hr=row.resting_hr,
        source="HEALTH_CONNECT",
        status=result.status.value,
        updated_at=row.updated_at,
    )
