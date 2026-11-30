"""Read-only and proposal-only tools. None of them writes a plan or a log."""

from collections import Counter
from datetime import date, datetime, timedelta
from decimal import Decimal
from typing import Any

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.ai.gateway import ToolSpec
from app.ai.privacy import PrivacyViolationError, assert_minimal
from app.db.models import HealthReading, MealPlan, MealPlanItem
from app.services.health_readings import classify
from app.services.meal_filter import evaluate_meal, load_meal_facts, load_user_preferences
from app.services.plan_requests import list_alternatives
from app.services.products import lookup_product

_SLOT = {"type": "string", "enum": ["BREAKFAST", "LUNCH", "DINNER", "SNACK"]}


def _schema(properties: dict[str, Any], required: list[str] | None = None) -> dict[str, Any]:
    schema: dict[str, Any] = {"type": "object", "properties": properties}
    if required:
        schema["required"] = required
    return schema


SPECS: tuple[ToolSpec, ...] = (
    ToolSpec("get_today_summary", "Today's remaining energy and the plan's progress."),
    ToolSpec(
        "get_plan_day",
        "Meals planned on a date (YYYY-MM-DD).",
        _schema({"date": {"type": "string"}}),
    ),
    ToolSpec(
        "explain_plan_item",
        "Why a planned meal is there.",
        _schema({"plan_item_id": {"type": "integer"}}, ["plan_item_id"]),
    ),
    ToolSpec(
        "find_meals",
        "Up to five meals that pass the safety filter.",
        _schema(
            {
                "slot": _SLOT,
                "max_kcal": {"type": "number"},
                "query": {"type": "string"},
            }
        ),
    ),
    ToolSpec(
        "propose_swap",
        "Suggest a swap for a planned meal. Give plan_item_id, or slot for today's meal"
        " in that slot. Does not change the plan.",
        _schema({"plan_item_id": {"type": "integer"}, "slot": _SLOT}),
    ),
    ToolSpec(
        "propose_log",
        "Suggest logging a meal. Does not write a log.",
        _schema({"meal_id": {"type": "integer"}, "slot": _SLOT}, ["meal_id"]),
    ),
    ToolSpec(
        "get_product",
        "A product already in the cache.",
        _schema({"barcode": {"type": "string"}}, ["barcode"]),
    ),
    ToolSpec(
        "get_readings_summary",
        "Category counts and rounded means. No raw readings.",
        _schema({"days": {"type": "integer"}}, ["days"]),
    ),
)


class ToolContext:
    def __init__(self, session: Session, user_id: int, now: datetime, lang: str) -> None:
        self.session = session
        self.user_id = user_id
        self.now = now
        self.lang = lang


def _plan_on(session: Session, user_id: int, day: date) -> MealPlan | None:
    return (
        session.execute(
            select(MealPlan)
            .where(MealPlan.user_id == user_id, MealPlan.date_from <= day, MealPlan.date_to >= day)
            .order_by(MealPlan.plan_id.desc())
        )
        .scalars()
        .first()
    )


def get_today_summary(ctx: ToolContext, _args: dict[str, Any]) -> dict[str, Any]:
    from app.ai.privacy import build_context

    context = build_context(ctx.session, ctx.user_id, ctx.now)
    plan = _plan_on(ctx.session, ctx.user_id, ctx.now.date())
    return {**context.to_prompt(), "has_plan": plan is not None}


def get_plan_day(ctx: ToolContext, args: dict[str, Any]) -> dict[str, Any]:
    raw = args.get("date")
    day = date.fromisoformat(raw) if isinstance(raw, str) else ctx.now.date()
    plan = _plan_on(ctx.session, ctx.user_id, day)
    if plan is None:
        return {"date": day.isoformat(), "items": []}
    index = (day - plan.date_from).days
    rows = ctx.session.execute(
        select(MealPlanItem).where(
            MealPlanItem.plan_id == plan.plan_id, MealPlanItem.day_index == index
        )
    ).scalars()
    names = {meal.meal_id: meal.name for meal in load_meal_facts(ctx.session)}
    items = [
        {
            "plan_item_id": row.id,
            "slot": row.slot,
            "meal_id": row.meal_id,
            "meal_name": names.get(row.meal_id, ""),
        }
        for row in rows
    ]
    return {"date": day.isoformat(), "items": items}


def explain_plan_item(ctx: ToolContext, args: dict[str, Any]) -> dict[str, Any]:
    item_id = int(args.get("plan_item_id") or 0)
    row = ctx.session.get(MealPlanItem, item_id)
    plan = None if row is None else ctx.session.get(MealPlan, row.plan_id)
    if row is None or plan is None or plan.user_id != ctx.user_id:
        return {"error": "not_found"}
    return {
        "plan_item_id": row.id,
        "slot": row.slot,
        "meal_id": row.meal_id,
        "reason_codes": list(row.reason_codes),
    }


def find_meals(ctx: ToolContext, args: dict[str, Any]) -> dict[str, Any]:
    slot = str(args.get("slot") or "DINNER")
    query = str(args.get("query") or "").lower()
    max_kcal = args.get("max_kcal")
    preferences = load_user_preferences(ctx.session, ctx.user_id)
    from app.services.condition_limits import (
        ConditionConflictError,
        apply_general_limits,
        resolve_condition_limits,
    )

    try:
        limits = apply_general_limits(
            resolve_condition_limits(ctx.session, ctx.user_id, Decimal(2000))
        )
    except ConditionConflictError:
        return {"meals": []}
    found = []
    for meal in load_meal_facts(ctx.session):
        if query and query not in meal.name.lower():
            continue
        kcal = meal.amount("energy_kcal", Decimal(1))
        if max_kcal is not None and kcal is not None and kcal > Decimal(str(max_kcal)):
            continue
        evaluation = evaluate_meal(meal, preferences, slot, limits)
        if not evaluation.eligible:
            continue
        found.append(
            {
                "meal_id": meal.meal_id,
                "meal_name": meal.name,
                "kcal": None if kcal is None else int(kcal),
                "slot": slot,
            }
        )
        if len(found) == 5:
            break
    return {"meals": found}


def propose_swap(ctx: ToolContext, args: dict[str, Any]) -> dict[str, Any]:
    item_id = int(args.get("plan_item_id") or 0)
    slot = args.get("slot")
    if not item_id and isinstance(slot, str):
        today = get_plan_day(ctx, {})["items"]
        item_id = next((item["plan_item_id"] for item in today if item["slot"] == slot), 0)
    try:
        options = list_alternatives(ctx.session, ctx.user_id, item_id, ctx.lang)
    except Exception:
        return {"plan_item_id": item_id, "options": []}
    return {
        "plan_item_id": item_id,
        "options": [
            {"meal_id": option.meal.meal_id, "meal_name": option.meal.name, "kcal": option.kcal}
            for option in options[:5]
        ],
    }


def propose_log(ctx: ToolContext, args: dict[str, Any]) -> dict[str, Any]:
    return {
        "meal_id": args.get("meal_id"),
        "slot": args.get("slot") or "DINNER",
        "logged": False,
    }


def get_product(ctx: ToolContext, args: dict[str, Any]) -> dict[str, Any]:
    barcode = str(args.get("barcode") or "")
    try:
        from app.services.off_client import get_off_client

        view = lookup_product(ctx.session, ctx.user_id, barcode, ctx.now, get_off_client(), 7)
    except Exception:
        return {"found": False, "barcode": barcode}
    return {
        "found": True,
        "barcode": barcode,
        "grade": view.evaluation.grade,
        "reasons": [str(reason) for reason in view.evaluation.reasons],
    }


def get_readings_summary(ctx: ToolContext, args: dict[str, Any]) -> dict[str, Any]:
    days = int(args.get("days") or 7)
    start = ctx.now - timedelta(days=max(1, min(days, 30)))
    rows = ctx.session.execute(
        select(HealthReading).where(
            HealthReading.user_id == ctx.user_id, HealthReading.measured_at >= start
        )
    ).scalars()
    counts: Counter[str] = Counter()
    systolic: list[int] = []
    glucose: list[int] = []
    for row in rows:
        counts[classify(row).category.value] += 1
        if row.systolic is not None:
            systolic.append(row.systolic)
        if row.glucose_mgdl is not None:
            glucose.append(row.glucose_mgdl)
    summary: dict[str, Any] = {"days": days, "category_counts": dict(counts)}
    if systolic:
        summary["bp_mean_rounded"] = int(round(sum(systolic) / len(systolic), -1))
    if glucose:
        summary["glucose_mean_rounded"] = int(round(sum(glucose) / len(glucose), -1))
    return summary


HANDLERS = {
    "get_today_summary": get_today_summary,
    "get_plan_day": get_plan_day,
    "explain_plan_item": explain_plan_item,
    "find_meals": find_meals,
    "propose_swap": propose_swap,
    "propose_log": propose_log,
    "get_product": get_product,
    "get_readings_summary": get_readings_summary,
}

CARD_TYPES = {
    "find_meals": "meal_list",
    "propose_swap": "swap_proposal",
    "propose_log": "log_proposal",
    "get_product": "product",
    "get_readings_summary": "readings",
}


def run_tool(ctx: ToolContext, name: str, args: dict[str, Any]) -> dict[str, Any]:
    handler = HANDLERS.get(name)
    if handler is None:
        result: dict[str, Any] = {"error": "unknown_tool"}
    else:
        try:
            result = handler(ctx, args)
        except Exception as exc:
            if isinstance(exc, PrivacyViolationError):
                raise
            result = {"error": type(exc).__name__}
    assert_minimal(result)
    return result
