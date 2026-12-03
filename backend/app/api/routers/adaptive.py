"""Adaptive calories (v2): read the suggestion, and accept it on the user's tap only."""

from fastapi import APIRouter, Depends

from app.api.deps import CurrentUser, DbSession, Now, get_current_user
from app.api.errors import PROBLEM_RESPONSES, error_codes
from app.api.routers.profile import target_view
from app.api.schemas.adaptive import AdaptiveSuggestionView, TrendPoint
from app.api.schemas.profile import Target
from app.services.adaptive import AdaptiveSuggestion, accept_suggestion, adaptive_suggestion

router = APIRouter(tags=["profile"], dependencies=[Depends(get_current_user)])


def _view(suggestion: AdaptiveSuggestion) -> AdaptiveSuggestionView:
    return AdaptiveSuggestionView(
        status=suggestion.status.value,
        date_from=suggestion.date_from,
        date_to=suggestion.date_to,
        window_days=suggestion.window_days,
        logged_days=suggestion.logged_days,
        weights=suggestion.weights,
        trend=[
            TrendPoint(
                day=point.day,
                weight_kg=None if point.weight_kg is None else float(point.weight_kg),
                trend_kg=round(float(point.trend_kg), 2),
            )
            for point in suggestion.trend
        ],
        mean_intake_kcal=suggestion.mean_intake_kcal,
        weight_change_kg=(
            None if suggestion.weight_change_kg is None else float(suggestion.weight_change_kg)
        ),
        estimated_tdee_kcal=suggestion.estimated_tdee_kcal,
        current_tdee_kcal=suggestion.current_tdee_kcal,
        current_target_kcal=suggestion.current_target_kcal,
        proposed_target_kcal=suggestion.proposed_target_kcal,
        change_kcal=suggestion.change_kcal,
        next_possible_on=suggestion.next_possible_on,
    )


@router.get(
    "/me/targets/adaptive-suggestion",
    response_model=AdaptiveSuggestionView,
    responses=PROBLEM_RESPONSES,
    description=(
        "Estimated maintenance energy from the last 28 days (logged intake and weights) and, "
        "when it differs from the current TDEE by more than 100 kcal, a change of at most "
        "150 kcal. Nothing is changed by this call.\n"
        + error_codes("UNAUTHORIZED", "PROFILE_NOT_FOUND", "NO_TARGET", "NOT_ELIGIBLE")
    ),
)
def get_adaptive_suggestion(
    user_id: CurrentUser, session: DbSession, now: Now
) -> AdaptiveSuggestionView:
    return _view(adaptive_suggestion(session, user_id, now))


@router.post(
    "/me/targets/adaptive-suggestion/accept",
    response_model=Target,
    responses=PROBLEM_RESPONSES,
    description=(
        "Apply the current suggestion, recomputed on the server, as a new target with reason "
        "ADAPTIVE. NO_ADAPTIVE_SUGGESTION when the status is not SUGGEST.\n"
        + error_codes(
            "UNAUTHORIZED",
            "PROFILE_NOT_FOUND",
            "NO_TARGET",
            "NOT_ELIGIBLE",
            "NO_WEIGHT",
            "NO_ADAPTIVE_SUGGESTION",
        )
    ),
)
def accept_adaptive_suggestion(user_id: CurrentUser, session: DbSession, now: Now) -> Target:
    target = accept_suggestion(session, user_id, now)
    view = target_view(target)
    session.commit()
    return view
