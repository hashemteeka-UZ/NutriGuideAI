"""Smart-assistant tables (v2, migration 0007). USER domain (§11): may reference every domain."""

from datetime import date, datetime
from enum import StrEnum
from typing import Any
from uuid import UUID

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    Date,
    DateTime,
    Index,
    Integer,
    PrimaryKeyConstraint,
    SmallInteger,
    String,
    Text,
    UniqueConstraint,
    Uuid,
    false,
    text,
)
from sqlalchemy.dialects.postgresql import ARRAY, JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base
from app.db.types import (
    MEASURE,
    created_at_column,
    enum_check,
    fk_column,
    pk_column,
    updated_at_column,
)


class ReadingKind(StrEnum):
    BLOOD_PRESSURE = "BLOOD_PRESSURE"
    GLUCOSE = "GLUCOSE"


class GlucoseContext(StrEnum):
    FASTING = "FASTING"
    BEFORE_MEAL = "BEFORE_MEAL"
    AFTER_MEAL_2H = "AFTER_MEAL_2H"
    RANDOM = "RANDOM"


class DeviceSource(StrEnum):
    MANUAL = "MANUAL"
    HEALTH_CONNECT = "HEALTH_CONNECT"


class ActivitySource(StrEnum):
    HEALTH_CONNECT = "HEALTH_CONNECT"


class ProductSource(StrEnum):
    OPEN_FOOD_FACTS = "OPEN_FOOD_FACTS"
    LABEL_SCAN = "LABEL_SCAN"


class HealthReading(Base):
    """Blood pressure or glucose. updated_at is device time (last write wins, like weights)."""

    __tablename__ = "health_readings"
    __table_args__ = (
        enum_check("kind", ReadingKind, name="kind_valid"),
        enum_check("glucose_context", GlucoseContext, name="glucose_context_valid"),
        enum_check("source", DeviceSource, name="source_valid"),
        CheckConstraint("systolic BETWEEN 60 AND 260", name="systolic_range"),
        CheckConstraint("diastolic BETWEEN 30 AND 160", name="diastolic_range"),
        CheckConstraint("pulse BETWEEN 30 AND 220", name="pulse_range"),
        CheckConstraint("glucose_mgdl BETWEEN 20 AND 600", name="glucose_range"),
        CheckConstraint(
            "kind <> 'BLOOD_PRESSURE' OR (systolic IS NOT NULL AND diastolic IS NOT NULL"
            " AND systolic > diastolic AND glucose_mgdl IS NULL AND glucose_context IS NULL)",
            name="blood_pressure_fields",
        ),
        CheckConstraint(
            "kind <> 'GLUCOSE' OR (glucose_mgdl IS NOT NULL AND glucose_context IS NOT NULL"
            " AND systolic IS NULL AND diastolic IS NULL AND pulse IS NULL)",
            name="glucose_fields",
        ),
        CheckConstraint(
            "(source = 'HEALTH_CONNECT') = (external_id IS NOT NULL)",
            name="external_id_for_device",
        ),
        UniqueConstraint("user_id", "source", "external_id"),
        Index(None, "user_id", "measured_at"),
    )

    id: Mapped[int] = pk_column()
    user_id: Mapped[int] = fk_column("users.user_id", ondelete="CASCADE")
    client_uuid: Mapped[UUID] = mapped_column(Uuid, nullable=False, unique=True)
    kind: Mapped[str] = mapped_column(String, nullable=False)
    systolic: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    diastolic: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    pulse: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    glucose_mgdl: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    glucose_context: Mapped[str | None] = mapped_column(String, nullable=True)
    measured_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    note: Mapped[str | None] = mapped_column(String(200), nullable=True)
    source: Mapped[str] = mapped_column(String, nullable=False, server_default="MANUAL")
    external_id: Mapped[str | None] = mapped_column(String(128), nullable=True)
    device_name: Mapped[str | None] = mapped_column(String(120), nullable=True)
    created_at: Mapped[datetime] = created_at_column()
    # Device time of the last edit; drives last-write-wins, so never server-set (as weight_logs).
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    # Server time of the last accepted write or delete; the change feed reads it.
    received_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    deleted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)


class ProductCache(Base):
    """Open Food Facts products (shared) and user-confirmed label scans (one per owner)."""

    __tablename__ = "product_cache"
    __table_args__ = (
        enum_check("source", ProductSource, name="source_valid"),
        CheckConstraint("barcode ~ '^[0-9]{8,14}$'", name="barcode_digits"),
        CheckConstraint(
            "(source = 'OPEN_FOOD_FACTS') = (owner_user_id IS NULL)",
            name="owner_matches_source",
        ),
        CheckConstraint("nutriscore IN ('A', 'B', 'C', 'D', 'E')", name="nutriscore_valid"),
        CheckConstraint("serving_g > 0", name="serving_positive"),
        UniqueConstraint("owner_user_id", "barcode"),
        Index(None, "barcode", unique=True, postgresql_where=text("owner_user_id IS NULL")),
    )

    product_id: Mapped[int] = pk_column()
    barcode: Mapped[str] = mapped_column(String(32), nullable=False)
    source: Mapped[str] = mapped_column(String, nullable=False)
    owner_user_id: Mapped[int | None] = fk_column(
        "users.user_id", ondelete="CASCADE", nullable=True
    )
    name: Mapped[str | None] = mapped_column(Text, nullable=True)
    name_ar: Mapped[str | None] = mapped_column(Text, nullable=True)
    brand: Mapped[str | None] = mapped_column(Text, nullable=True)
    image_url: Mapped[str | None] = mapped_column(Text, nullable=True)
    serving_g: Mapped[float | None] = mapped_column(MEASURE, nullable=True)
    per100: Mapped[dict[str, Any]] = mapped_column(JSONB, nullable=False)
    allergens: Mapped[list[str]] = mapped_column(ARRAY(Text), nullable=False, server_default="{}")
    nutriscore: Mapped[str | None] = mapped_column(String(1), nullable=True)
    # FSA drink criteria apply (OFF category en:beverages, or the user said so on a label scan).
    is_drink: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default=false())
    fetched_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    created_at: Mapped[datetime] = created_at_column()
    updated_at: Mapped[datetime] = updated_at_column()


class AiUsage(Base):
    """Per-user AI calls of one local day; quotas reset at the user's local midnight."""

    __tablename__ = "ai_usage"
    __table_args__ = (
        PrimaryKeyConstraint("user_id", "day"),
        CheckConstraint("chat_count >= 0 AND vision_count >= 0", name="counts_non_negative"),
    )

    user_id: Mapped[int] = fk_column("users.user_id", ondelete="CASCADE")
    day: Mapped[date] = mapped_column(Date, nullable=False)
    chat_count: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    vision_count: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    created_at: Mapped[datetime] = created_at_column()
    updated_at: Mapped[datetime] = updated_at_column()


class AiUsageGlobal(Base):
    """Project-wide AI calls of one America/Los_Angeles day (Gemini quotas reset then)."""

    __tablename__ = "ai_usage_global"
    __table_args__ = (
        CheckConstraint("chat_count >= 0 AND vision_count >= 0", name="counts_non_negative"),
    )

    day: Mapped[date] = mapped_column(Date, primary_key=True)
    chat_count: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    vision_count: Mapped[int] = mapped_column(Integer, nullable=False, server_default="0")
    created_at: Mapped[datetime] = created_at_column()
    updated_at: Mapped[datetime] = updated_at_column()


class DailyActivity(Base):
    """Health Connect daily aggregates. updated_at is device time (last write wins)."""

    __tablename__ = "daily_activity"
    __table_args__ = (
        PrimaryKeyConstraint("user_id", "day"),
        enum_check("source", ActivitySource, name="source_valid"),
        CheckConstraint("steps >= 0", name="steps_non_negative"),
        CheckConstraint("sleep_minutes BETWEEN 0 AND 1440", name="sleep_minutes_range"),
        CheckConstraint("resting_hr BETWEEN 20 AND 220", name="resting_hr_range"),
    )

    user_id: Mapped[int] = fk_column("users.user_id", ondelete="CASCADE")
    day: Mapped[date] = mapped_column(Date, nullable=False)
    steps: Mapped[int | None] = mapped_column(Integer, nullable=True)
    sleep_minutes: Mapped[int | None] = mapped_column(Integer, nullable=True)
    resting_hr: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    source: Mapped[str] = mapped_column(String, nullable=False)
    created_at: Mapped[datetime] = created_at_column()
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)


class ConsumptionLogItem(Base):
    """One component of an off-catalog dish log: an ingredient or a scanned product."""

    __tablename__ = "consumption_log_items"
    __table_args__ = (
        CheckConstraint("grams > 0", name="grams_positive"),
        CheckConstraint(
            "(ingredient_id IS NOT NULL) <> (product_barcode IS NOT NULL)",
            name="one_source",
        ),
        CheckConstraint("length(btrim(label)) > 0", name="label_not_blank"),
    )

    id: Mapped[int] = pk_column()
    consumption_log_id: Mapped[int] = fk_column(
        "consumption_logs.id", ondelete="CASCADE", index=True
    )
    ingredient_id: Mapped[int | None] = fk_column(
        "ingredients.ingredient_id", ondelete="RESTRICT", nullable=True, index=True
    )
    product_barcode: Mapped[str | None] = mapped_column(String(32), nullable=True)
    label: Mapped[str] = mapped_column(Text, nullable=False)
    grams: Mapped[float] = mapped_column(MEASURE, nullable=False)


class AssistantFeedback(Base):
    """A thumbs rating. The chat text is never stored."""

    __tablename__ = "assistant_feedback"
    __table_args__ = (
        CheckConstraint("rating IN ('up', 'down')", name="rating_valid"),
        CheckConstraint("length(message_id) BETWEEN 1 AND 64", name="message_id_length"),
    )

    id: Mapped[int] = pk_column()
    user_id: Mapped[int] = fk_column("users.user_id", ondelete="CASCADE", index=True)
    message_id: Mapped[str] = mapped_column(String(64), nullable=False)
    rating: Mapped[str] = mapped_column(String(8), nullable=False)
    reason: Mapped[str | None] = mapped_column(String(64), nullable=True)
    created_at: Mapped[datetime] = created_at_column()


class UserLesson(Base):
    """Daily lessons (v2, 0010): when a lesson was shown, finished, its quiz and its task.

    The lesson text lives in data/lessons/*.yaml; only the user's progress is stored.
    """

    __tablename__ = "user_lessons"
    __table_args__ = (
        PrimaryKeyConstraint("user_id", "lesson_id"),
        CheckConstraint("lesson_id ~ '^[a-z0-9_]{1,64}$'", name="lesson_id_format"),
        CheckConstraint(
            "quiz_correct IS NULL OR completed_at IS NOT NULL", name="quiz_after_completion"
        ),
    )

    user_id: Mapped[int] = fk_column("users.user_id", ondelete="CASCADE")
    lesson_id: Mapped[str] = mapped_column(String(64), nullable=False)
    shown_on: Mapped[date] = mapped_column(Date, nullable=False)
    completed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    quiz_correct: Mapped[bool | None] = mapped_column(Boolean, nullable=True)
    task_done_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = created_at_column()
    updated_at: Mapped[datetime] = updated_at_column()
