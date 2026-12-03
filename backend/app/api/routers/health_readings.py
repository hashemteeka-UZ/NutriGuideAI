"""Blood pressure and glucose readings (v2). Addressed by the phone's client_uuid."""

from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Request, Response

from app.api.deps import CurrentUser, DbSession, Now, get_current_user
from app.api.errors import PROBLEM_RESPONSES, error_codes
from app.api.limiting import DEFAULT_RATE_LIMIT, limiter, plan_generation_key
from app.api.schemas.health_readings import (
    CarbBandOut,
    GroupMeanOut,
    HealthReadingCreate,
    HealthReadingOut,
    HealthReadingRange,
    HealthReadingUpdate,
    ReadingInsightsOut,
    SodiumBloodPressureOut,
)
from app.db.models import HealthReading
from app.services.health_readings import (
    INSIGHT_MAX_DAYS,
    ReadingInput,
    ReadingStatus,
    classify,
    create_reading,
    delete_reading,
    reading_insights,
    readings_between,
    update_reading,
)

router = APIRouter(tags=["health readings"], dependencies=[Depends(get_current_user)])

_CATEGORIES = (
    "category follows AHA 2017 for blood pressure (BP_NORMAL, BP_ELEVATED, BP_STAGE_1, "
    "BP_STAGE_2, BP_CRISIS above 180 and/or 120) and ADA targets for glucose (fasting or before "
    "a meal 80-130 mg/dL, after a meal or random below 180, GLUCOSE_LOW below 70). urgent is "
    "true for a crisis, glucose below 54 or above 250; the app then shows its safety screen. "
)


def reading_out(row: HealthReading, status: ReadingStatus | None = None) -> HealthReadingOut:
    classification = classify(row)
    return HealthReadingOut.model_validate(
        {
            "client_uuid": row.client_uuid,
            "kind": row.kind,
            "measured_at": row.measured_at,
            "updated_at": row.updated_at,
            "systolic": row.systolic,
            "diastolic": row.diastolic,
            "pulse": row.pulse,
            "glucose_mgdl": row.glucose_mgdl,
            "glucose_context": row.glucose_context,
            "note": row.note,
            "source": row.source,
            "external_id": row.external_id,
            "device_name": row.device_name,
            "category": classification.category.value,
            "urgent": classification.urgent,
            "status": None if status is None else status.value,
        }
    )


def reading_input(body: HealthReadingCreate | HealthReadingUpdate) -> ReadingInput:
    return ReadingInput(
        kind=body.kind,
        measured_at=body.measured_at,
        updated_at=body.updated_at,
        systolic=body.systolic,
        diastolic=body.diastolic,
        pulse=body.pulse,
        glucose_mgdl=body.glucose_mgdl,
        glucose_context=body.glucose_context,
        note=body.note,
        source=body.source,
        external_id=body.external_id,
        device_name=body.device_name,
    )


@router.post(
    "/health-readings",
    status_code=201,
    response_model=HealthReadingOut,
    responses={
        **PROBLEM_RESPONSES,
        200: {
            "model": HealthReadingOut,
            "description": "DUPLICATE (same client_uuid stored) or UPDATED (a newer version "
            "of a Health Connect record already stored under its external_id).",
        },
    },
    description=(
        "Store one reading. measured_at and updated_at may be at most 5 minutes after the server "
        "clock (CLOCK_SKEW). 201 when created; 200 when this client_uuid is already stored with "
        "the same content or a newer updated_at (DUPLICATE), or when a HEALTH_CONNECT record with "
        "the same external_id is replaced by a newer one (UPDATED). "
        + _CATEGORIES
        + "\n"
        + error_codes("UNAUTHORIZED", "CLIENT_UUID_CONFLICT", "CLOCK_SKEW", "VALIDATION_ERROR")
    ),
)
@limiter.limit(DEFAULT_RATE_LIMIT, key_func=plan_generation_key)
def create_health_reading(
    request: Request,
    response: Response,
    body: HealthReadingCreate,
    session: DbSession,
    user_id: CurrentUser,
    now: Now,
) -> HealthReadingOut:
    del request
    result = create_reading(session, user_id, body.client_uuid, reading_input(body), now)
    session.commit()
    if result.status is not ReadingStatus.CREATED:
        response.status_code = 200
    return reading_out(result.reading, result.status)


@router.get(
    "/health-readings",
    response_model=list[HealthReadingOut],
    responses=PROBLEM_RESPONSES,
    description=(
        "Active readings whose local date is in from..to (at most 92 days), oldest first, "
        "optionally one kind. "
        + _CATEGORIES
        + "\n"
        + error_codes("UNAUTHORIZED", "PROFILE_NOT_FOUND", "VALIDATION_ERROR")
    ),
)
def list_health_readings(
    span: Annotated[HealthReadingRange, Query()],
    session: DbSession,
    user_id: CurrentUser,
) -> list[HealthReadingOut]:
    rows = readings_between(session, user_id, span.date_from, span.date_to, span.kind)
    return [reading_out(row) for row in rows]


@router.get(
    "/health-readings/insights",
    response_model=ReadingInsightsOut,
    responses=PROBLEM_RESPONSES,
    description=(
        "Observations over the last `days` local days, never a diagnosis. blood_pressure: mean "
        "morning (04:00-12:00 local) systolic on days after a logged day whose sodium was over "
        "the user's limit versus within it. glucose: mean after-meal glucose by tercile of the "
        "carbohydrate logged 1-3 hours before the reading. A part is null while any group has "
        "fewer than 4 values; days with a log of unknown sodium or carbohydrate are skipped.\n"
        + error_codes("UNAUTHORIZED", "PROFILE_NOT_FOUND", "VALIDATION_ERROR")
    ),
)
def get_health_reading_insights(
    session: DbSession,
    user_id: CurrentUser,
    now: Now,
    days: Annotated[int, Query(ge=1, le=INSIGHT_MAX_DAYS)] = 30,
) -> ReadingInsightsOut:
    insights = reading_insights(session, user_id, days, now)
    bp = insights.blood_pressure
    return ReadingInsightsOut(
        days=insights.days,
        date_from=insights.date_from,
        date_to=insights.date_to,
        blood_pressure=None
        if bp is None
        else SodiumBloodPressureOut(
            sodium_limit_mg=float(bp.sodium_limit_mg),
            over_limit=GroupMeanOut(mean=float(bp.over_limit.mean), n=bp.over_limit.n),
            within_limit=GroupMeanOut(mean=float(bp.within_limit.mean), n=bp.within_limit.n),
        ),
        glucose=None
        if insights.glucose is None
        else [
            CarbBandOut(
                carb_min_g=float(band.carb_min_g),
                carb_max_g=float(band.carb_max_g),
                mean_glucose_mgdl=float(band.mean_glucose_mgdl),
                n=band.n,
            )
            for band in insights.glucose
        ],
    )


@router.put(
    "/health-readings/{client_uuid}",
    response_model=HealthReadingOut,
    responses=PROBLEM_RESPONSES,
    description=(
        "Replace the values of a reading (last write wins on updated_at). An updated_at that is "
        "not newer than the stored one returns the stored reading with status STALE_IGNORED. "
        "kind, source and external_id cannot change (VALIDATION_ERROR).\n"
        + error_codes("UNAUTHORIZED", "READING_NOT_FOUND", "CLOCK_SKEW", "VALIDATION_ERROR")
    ),
)
@limiter.limit(DEFAULT_RATE_LIMIT, key_func=plan_generation_key)
def update_health_reading(
    request: Request,
    client_uuid: UUID,
    body: HealthReadingUpdate,
    session: DbSession,
    user_id: CurrentUser,
    now: Now,
) -> HealthReadingOut:
    del request
    result = update_reading(session, user_id, client_uuid, reading_input(body), now)
    session.commit()
    return reading_out(result.reading, result.status)


@router.delete(
    "/health-readings/{client_uuid}",
    status_code=204,
    response_model=None,
    responses=PROBLEM_RESPONSES,
    description=(
        "Tombstone the reading. Deleting it again is accepted.\n"
        + error_codes("UNAUTHORIZED", "READING_NOT_FOUND")
    ),
)
@limiter.limit(DEFAULT_RATE_LIMIT, key_func=plan_generation_key)
def delete_health_reading(
    request: Request,
    client_uuid: UUID,
    session: DbSession,
    user_id: CurrentUser,
    now: Now,
) -> None:
    del request
    delete_reading(session, user_id, client_uuid, now)
    session.commit()
