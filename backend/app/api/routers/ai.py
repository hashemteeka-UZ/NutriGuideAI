"""AI consent and quota status (v2). Chat and photo routes come in a later phase."""

from fastapi import APIRouter, Depends, Request

from app.ai.gateway import AiDisabled
from app.api.deps import AppSettings, CurrentUser, DbSession, Now, get_current_user
from app.api.errors import PROBLEM_RESPONSES, error_codes
from app.api.limiting import DEFAULT_RATE_LIMIT, limiter, plan_generation_key
from app.api.schemas.ai import AiConsentOut, AiQuota, AiStatusOut
from app.services.ai_access import (
    ai_enabled,
    ai_status,
    give_consent,
    require_adult,
    withdraw_consent,
)

router = APIRouter(prefix="/ai", tags=["ai"], dependencies=[Depends(get_current_user)])


@router.get(
    "/status",
    response_model=AiStatusOut,
    responses=PROBLEM_RESPONSES,
    description=(
        "Whether AI features are on, the user's consent and age check, and today's remaining "
        "chat and photo requests. Quotas reset at the user's local midnight (resets_at). "
        "Works when AI is off so the app can hide the features.\n"
        + error_codes("UNAUTHORIZED", "PROFILE_NOT_FOUND")
    ),
)
def get_ai_status(
    session: DbSession, user_id: CurrentUser, now: Now, settings: AppSettings
) -> AiStatusOut:
    status = ai_status(session, user_id, now, settings)
    return AiStatusOut(
        enabled=status.enabled,
        consent_at=status.consent_at,
        age_ok=status.age_ok,
        chat=AiQuota(limit=status.chat_limit, remaining=status.chat_remaining),
        vision=AiQuota(limit=status.vision_limit, remaining=status.vision_remaining),
        resets_at=status.resets_at,
    )


@router.post(
    "/consent",
    response_model=AiConsentOut,
    responses=PROBLEM_RESPONSES,
    description=(
        "Accept the AI terms once (food photos and questions are sent to Google Gemini without "
        "name, e-mail or raw readings). Repeating it keeps the first consent_at. Adults only.\n"
        + error_codes("UNAUTHORIZED", "PROFILE_NOT_FOUND", "AI_DISABLED", "AI_AGE_RESTRICTED")
    ),
)
@limiter.limit(DEFAULT_RATE_LIMIT, key_func=plan_generation_key)
def give_ai_consent(
    request: Request,
    session: DbSession,
    user_id: CurrentUser,
    now: Now,
    settings: AppSettings,
) -> AiConsentOut:
    del request
    if not ai_enabled(settings):
        raise AiDisabled("AI features are turned off on this server")
    require_adult(session, user_id, now)
    consent_at = give_consent(session, user_id, now)
    session.commit()
    return AiConsentOut(consent_at=consent_at)


@router.delete(
    "/consent",
    status_code=204,
    response_model=None,
    responses=PROBLEM_RESPONSES,
    description=(
        "Withdraw the AI consent; AI routes refuse until it is given again.\n"
        + error_codes("UNAUTHORIZED", "PROFILE_NOT_FOUND")
    ),
)
@limiter.limit(DEFAULT_RATE_LIMIT, key_func=plan_generation_key)
def withdraw_ai_consent(request: Request, session: DbSession, user_id: CurrentUser) -> None:
    del request
    withdraw_consent(session, user_id)
    session.commit()
