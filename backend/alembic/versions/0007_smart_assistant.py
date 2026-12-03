"""smart assistant: health readings, product cache, AI usage, daily activity, dish logs

Fifth post-freeze change (v2 smart assistant, §20.1). New tables health_readings,
product_cache, ai_usage, ai_usage_global (project-wide counts per Pacific day),
daily_activity and consumption_log_items; user_profiles.ai_consent_at; weight_logs
gains a HEALTH_CONNECT source with external_id and device_name. consumption_logs
accepts an off-catalog dish row (no meal, no food, entry_label set, grams = total of
its items), so one_target and entry_group_food_only are replaced. The 0001 CHECKs
meal_requires_servings and food_requires_grams are recreated so a NULL amount is
rejected; the upgrade stops with a row count if existing rows violate them.
Downgrade restores the 0001/0006 CHECKs and fails if dish rows or Health Connect
weights exist, which is acceptable: both are only written after this revision.

Revision ID: 0007
Revises: 0006
Create Date: 2026-11-28 12:00:00.000000
"""

from collections.abc import Sequence
from datetime import datetime

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "0007"
down_revision: str | Sequence[str] | None = "0006"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

ONE_TARGET_0006 = "(meal_id IS NOT NULL) <> (food_id IS NOT NULL)"
ENTRY_GROUP_0006 = "entry_group IS NULL OR food_id IS NOT NULL"
WEIGHT_SOURCE_0006 = "source IN ('MANUAL')"
MEAL_SERVINGS_0001 = "meal_id IS NULL OR (servings_consumed > 0 AND grams_consumed IS NULL)"
FOOD_GRAMS_0001 = "food_id IS NULL OR (grams_consumed > 0 AND servings_consumed IS NULL)"
# A CHECK passes when it evaluates to NULL, so `x > 0` alone lets x = NULL through.
MEAL_SERVINGS = (
    "meal_id IS NULL OR (servings_consumed IS NOT NULL AND servings_consumed > 0"
    " AND grams_consumed IS NULL)"
)
FOOD_GRAMS = (
    "food_id IS NULL OR (grams_consumed IS NOT NULL AND grams_consumed > 0"
    " AND servings_consumed IS NULL)"
)


def _timestamps(*, client_updated_at: bool) -> list[sa.Column[datetime]]:
    created = sa.Column(
        "created_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
    )
    if client_updated_at:
        return [created, sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False)]
    updated = sa.Column(
        "updated_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
    )
    return [created, updated]


def _user_fk(table: str, column: str = "user_id") -> sa.ForeignKeyConstraint:
    return sa.ForeignKeyConstraint(
        [column],
        ["users.user_id"],
        name=op.f(f"fk_{table}_{column}_users"),
        ondelete="CASCADE",
    )


def _replace_consumption_check(name: str, definition: str, *, verify: bool) -> None:
    if verify:
        violating = (
            op.get_bind()
            .execute(
                sa.text(f"SELECT count(*) FROM consumption_logs WHERE ({definition}) IS NOT TRUE")
            )
            .scalar_one()
        )
        if violating:
            raise RuntimeError(
                f"{violating} consumption_logs rows violate ck_consumption_logs_{name};"
                " fix them before upgrading"
            )
    op.drop_constraint(op.f(f"ck_consumption_logs_{name}"), "consumption_logs", type_="check")
    op.create_check_constraint(op.f(f"ck_consumption_logs_{name}"), "consumption_logs", definition)


def upgrade() -> None:
    op.add_column(
        "user_profiles",
        sa.Column("ai_consent_at", sa.DateTime(timezone=True), nullable=True),
    )

    op.add_column("weight_logs", sa.Column("external_id", sa.String(length=128), nullable=True))
    op.add_column("weight_logs", sa.Column("device_name", sa.String(length=120), nullable=True))
    op.drop_constraint(op.f("ck_weight_logs_source_valid"), "weight_logs", type_="check")
    op.create_check_constraint(
        op.f("ck_weight_logs_source_valid"),
        "weight_logs",
        "source IN ('MANUAL', 'HEALTH_CONNECT')",
    )
    op.create_check_constraint(
        op.f("ck_weight_logs_external_id_for_device"),
        "weight_logs",
        "(source = 'HEALTH_CONNECT') = (external_id IS NOT NULL)",
    )

    op.drop_constraint(op.f("ck_consumption_logs_one_target"), "consumption_logs", type_="check")
    op.drop_constraint(
        op.f("ck_consumption_logs_entry_group_food_only"), "consumption_logs", type_="check"
    )
    op.create_check_constraint(
        op.f("ck_consumption_logs_one_target_or_dish"),
        "consumption_logs",
        "NOT (meal_id IS NOT NULL AND food_id IS NOT NULL)"
        " AND (meal_id IS NOT NULL OR food_id IS NOT NULL OR entry_label IS NOT NULL)",
    )
    op.create_check_constraint(
        op.f("ck_consumption_logs_dish_requires_grams"),
        "consumption_logs",
        "meal_id IS NOT NULL OR food_id IS NOT NULL"
        " OR (grams_consumed IS NOT NULL AND grams_consumed > 0 AND servings_consumed IS NULL)",
    )
    op.create_check_constraint(
        op.f("ck_consumption_logs_entry_group_not_meal"),
        "consumption_logs",
        "entry_group IS NULL OR meal_id IS NULL",
    )
    _replace_consumption_check("meal_requires_servings", MEAL_SERVINGS, verify=True)
    _replace_consumption_check("food_requires_grams", FOOD_GRAMS, verify=True)

    op.create_table(
        "health_readings",
        sa.Column("id", sa.BigInteger(), sa.Identity(always=True), nullable=False),
        sa.Column("user_id", sa.BigInteger(), nullable=False),
        sa.Column("client_uuid", sa.Uuid(), nullable=False),
        sa.Column("kind", sa.String(), nullable=False),
        sa.Column("systolic", sa.SmallInteger(), nullable=True),
        sa.Column("diastolic", sa.SmallInteger(), nullable=True),
        sa.Column("pulse", sa.SmallInteger(), nullable=True),
        sa.Column("glucose_mgdl", sa.SmallInteger(), nullable=True),
        sa.Column("glucose_context", sa.String(), nullable=True),
        sa.Column("measured_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("note", sa.String(length=200), nullable=True),
        sa.Column("source", sa.String(), server_default="MANUAL", nullable=False),
        sa.Column("external_id", sa.String(length=128), nullable=True),
        sa.Column("device_name", sa.String(length=120), nullable=True),
        *_timestamps(client_updated_at=True),
        sa.Column("received_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("deleted_at", sa.DateTime(timezone=True), nullable=True),
        sa.CheckConstraint(
            "kind IN ('BLOOD_PRESSURE', 'GLUCOSE')", name=op.f("ck_health_readings_kind_valid")
        ),
        sa.CheckConstraint(
            "glucose_context IN ('FASTING', 'BEFORE_MEAL', 'AFTER_MEAL_2H', 'RANDOM')",
            name=op.f("ck_health_readings_glucose_context_valid"),
        ),
        sa.CheckConstraint(
            "source IN ('MANUAL', 'HEALTH_CONNECT')", name=op.f("ck_health_readings_source_valid")
        ),
        sa.CheckConstraint(
            "systolic BETWEEN 60 AND 260", name=op.f("ck_health_readings_systolic_range")
        ),
        sa.CheckConstraint(
            "diastolic BETWEEN 30 AND 160", name=op.f("ck_health_readings_diastolic_range")
        ),
        sa.CheckConstraint("pulse BETWEEN 30 AND 220", name=op.f("ck_health_readings_pulse_range")),
        sa.CheckConstraint(
            "glucose_mgdl BETWEEN 20 AND 600", name=op.f("ck_health_readings_glucose_range")
        ),
        sa.CheckConstraint(
            "kind <> 'BLOOD_PRESSURE' OR (systolic IS NOT NULL AND diastolic IS NOT NULL AND systolic > diastolic AND glucose_mgdl IS NULL AND glucose_context IS NULL)",
            name=op.f("ck_health_readings_blood_pressure_fields"),
        ),
        sa.CheckConstraint(
            "kind <> 'GLUCOSE' OR (glucose_mgdl IS NOT NULL AND glucose_context IS NOT NULL AND systolic IS NULL AND diastolic IS NULL AND pulse IS NULL)",
            name=op.f("ck_health_readings_glucose_fields"),
        ),
        sa.CheckConstraint(
            "(source = 'HEALTH_CONNECT') = (external_id IS NOT NULL)",
            name=op.f("ck_health_readings_external_id_for_device"),
        ),
        _user_fk("health_readings"),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_health_readings")),
        sa.UniqueConstraint("client_uuid", name=op.f("uq_health_readings_client_uuid")),
        sa.UniqueConstraint(
            "user_id",
            "source",
            "external_id",
            name=op.f("uq_health_readings_user_id_source_external_id"),
        ),
    )
    op.create_index(
        op.f("ix_health_readings_user_id_measured_at"),
        "health_readings",
        ["user_id", "measured_at"],
        unique=False,
    )

    op.create_table(
        "product_cache",
        sa.Column("product_id", sa.BigInteger(), sa.Identity(always=True), nullable=False),
        sa.Column("barcode", sa.String(length=32), nullable=False),
        sa.Column("source", sa.String(), nullable=False),
        sa.Column("owner_user_id", sa.BigInteger(), nullable=True),
        sa.Column("name", sa.Text(), nullable=True),
        sa.Column("name_ar", sa.Text(), nullable=True),
        sa.Column("brand", sa.Text(), nullable=True),
        sa.Column("image_url", sa.Text(), nullable=True),
        sa.Column("serving_g", sa.Numeric(precision=12, scale=3, asdecimal=False), nullable=True),
        sa.Column("per100", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("allergens", postgresql.ARRAY(sa.Text()), server_default="{}", nullable=False),
        sa.Column("nutriscore", sa.String(length=1), nullable=True),
        sa.Column("is_drink", sa.Boolean(), server_default=sa.text("false"), nullable=False),
        sa.Column("fetched_at", sa.DateTime(timezone=True), nullable=False),
        *_timestamps(client_updated_at=False),
        sa.CheckConstraint(
            "source IN ('OPEN_FOOD_FACTS', 'LABEL_SCAN')",
            name=op.f("ck_product_cache_source_valid"),
        ),
        sa.CheckConstraint(
            "barcode ~ '^[0-9]{8,14}$'", name=op.f("ck_product_cache_barcode_digits")
        ),
        sa.CheckConstraint(
            "(source = 'OPEN_FOOD_FACTS') = (owner_user_id IS NULL)",
            name=op.f("ck_product_cache_owner_matches_source"),
        ),
        sa.CheckConstraint(
            "nutriscore IN ('A', 'B', 'C', 'D', 'E')",
            name=op.f("ck_product_cache_nutriscore_valid"),
        ),
        sa.CheckConstraint("serving_g > 0", name=op.f("ck_product_cache_serving_positive")),
        _user_fk("product_cache", "owner_user_id"),
        sa.PrimaryKeyConstraint("product_id", name=op.f("pk_product_cache")),
        sa.UniqueConstraint(
            "owner_user_id", "barcode", name=op.f("uq_product_cache_owner_user_id_barcode")
        ),
    )
    op.create_index(
        op.f("ix_product_cache_barcode"),
        "product_cache",
        ["barcode"],
        unique=True,
        postgresql_where=sa.text("owner_user_id IS NULL"),
    )

    op.create_table(
        "ai_usage",
        sa.Column("user_id", sa.BigInteger(), nullable=False),
        sa.Column("day", sa.Date(), nullable=False),
        sa.Column("chat_count", sa.Integer(), server_default="0", nullable=False),
        sa.Column("vision_count", sa.Integer(), server_default="0", nullable=False),
        *_timestamps(client_updated_at=False),
        sa.CheckConstraint(
            "chat_count >= 0 AND vision_count >= 0",
            name=op.f("ck_ai_usage_counts_non_negative"),
        ),
        _user_fk("ai_usage"),
        sa.PrimaryKeyConstraint("user_id", "day", name=op.f("pk_ai_usage")),
    )

    op.create_table(
        "ai_usage_global",
        sa.Column("day", sa.Date(), nullable=False),
        sa.Column("chat_count", sa.Integer(), server_default="0", nullable=False),
        sa.Column("vision_count", sa.Integer(), server_default="0", nullable=False),
        *_timestamps(client_updated_at=False),
        sa.CheckConstraint(
            "chat_count >= 0 AND vision_count >= 0",
            name=op.f("ck_ai_usage_global_counts_non_negative"),
        ),
        sa.PrimaryKeyConstraint("day", name=op.f("pk_ai_usage_global")),
    )

    op.create_table(
        "daily_activity",
        sa.Column("user_id", sa.BigInteger(), nullable=False),
        sa.Column("day", sa.Date(), nullable=False),
        sa.Column("steps", sa.Integer(), nullable=True),
        sa.Column("sleep_minutes", sa.Integer(), nullable=True),
        sa.Column("resting_hr", sa.SmallInteger(), nullable=True),
        sa.Column("source", sa.String(), nullable=False),
        *_timestamps(client_updated_at=True),
        sa.CheckConstraint(
            "source IN ('HEALTH_CONNECT')", name=op.f("ck_daily_activity_source_valid")
        ),
        sa.CheckConstraint("steps >= 0", name=op.f("ck_daily_activity_steps_non_negative")),
        sa.CheckConstraint(
            "sleep_minutes BETWEEN 0 AND 1440", name=op.f("ck_daily_activity_sleep_minutes_range")
        ),
        sa.CheckConstraint(
            "resting_hr BETWEEN 20 AND 220", name=op.f("ck_daily_activity_resting_hr_range")
        ),
        _user_fk("daily_activity"),
        sa.PrimaryKeyConstraint("user_id", "day", name=op.f("pk_daily_activity")),
    )

    op.create_table(
        "consumption_log_items",
        sa.Column("id", sa.BigInteger(), sa.Identity(always=True), nullable=False),
        sa.Column("consumption_log_id", sa.BigInteger(), nullable=False),
        sa.Column("ingredient_id", sa.BigInteger(), nullable=True),
        sa.Column("product_barcode", sa.String(length=32), nullable=True),
        sa.Column("label", sa.Text(), nullable=False),
        sa.Column("grams", sa.Numeric(precision=12, scale=3, asdecimal=False), nullable=False),
        sa.CheckConstraint("grams > 0", name=op.f("ck_consumption_log_items_grams_positive")),
        sa.CheckConstraint(
            "(ingredient_id IS NOT NULL) <> (product_barcode IS NOT NULL)",
            name=op.f("ck_consumption_log_items_one_source"),
        ),
        sa.CheckConstraint(
            "length(btrim(label)) > 0", name=op.f("ck_consumption_log_items_label_not_blank")
        ),
        sa.ForeignKeyConstraint(
            ["consumption_log_id"],
            ["consumption_logs.id"],
            name=op.f("fk_consumption_log_items_consumption_log_id_consumption_logs"),
            ondelete="CASCADE",
        ),
        sa.ForeignKeyConstraint(
            ["ingredient_id"],
            ["ingredients.ingredient_id"],
            name=op.f("fk_consumption_log_items_ingredient_id_ingredients"),
            ondelete="RESTRICT",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_consumption_log_items")),
    )
    op.create_index(
        op.f("ix_consumption_log_items_consumption_log_id"),
        "consumption_log_items",
        ["consumption_log_id"],
        unique=False,
    )
    op.create_index(
        op.f("ix_consumption_log_items_ingredient_id"),
        "consumption_log_items",
        ["ingredient_id"],
        unique=False,
    )


def downgrade() -> None:
    op.drop_index(
        op.f("ix_consumption_log_items_ingredient_id"), table_name="consumption_log_items"
    )
    op.drop_index(
        op.f("ix_consumption_log_items_consumption_log_id"), table_name="consumption_log_items"
    )
    op.drop_table("consumption_log_items")
    op.drop_table("daily_activity")
    op.drop_table("ai_usage_global")
    op.drop_table("ai_usage")
    op.drop_index(
        op.f("ix_product_cache_barcode"),
        table_name="product_cache",
        postgresql_where=sa.text("owner_user_id IS NULL"),
    )
    op.drop_table("product_cache")
    op.drop_index(op.f("ix_health_readings_user_id_measured_at"), table_name="health_readings")
    op.drop_table("health_readings")

    _replace_consumption_check("food_requires_grams", FOOD_GRAMS_0001, verify=False)
    _replace_consumption_check("meal_requires_servings", MEAL_SERVINGS_0001, verify=False)
    op.drop_constraint(
        op.f("ck_consumption_logs_entry_group_not_meal"), "consumption_logs", type_="check"
    )
    op.drop_constraint(
        op.f("ck_consumption_logs_dish_requires_grams"), "consumption_logs", type_="check"
    )
    op.drop_constraint(
        op.f("ck_consumption_logs_one_target_or_dish"), "consumption_logs", type_="check"
    )
    op.create_check_constraint(
        op.f("ck_consumption_logs_entry_group_food_only"), "consumption_logs", ENTRY_GROUP_0006
    )
    op.create_check_constraint(
        op.f("ck_consumption_logs_one_target"), "consumption_logs", ONE_TARGET_0006
    )

    op.drop_constraint(op.f("ck_weight_logs_external_id_for_device"), "weight_logs", type_="check")
    op.drop_constraint(op.f("ck_weight_logs_source_valid"), "weight_logs", type_="check")
    op.create_check_constraint(
        op.f("ck_weight_logs_source_valid"), "weight_logs", WEIGHT_SOURCE_0006
    )
    op.drop_column("weight_logs", "device_name")
    op.drop_column("weight_logs", "external_id")

    op.drop_column("user_profiles", "ai_consent_at")
