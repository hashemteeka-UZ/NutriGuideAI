"""assistant feedback counts, with no message text

Revision ID: 0008
Revises: 0007
Create Date: 2026-11-29 20:00:00.000000
"""

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "0008"
down_revision: str | None = "0007"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "assistant_feedback",
        sa.Column("id", sa.BigInteger(), sa.Identity(always=True), nullable=False),
        sa.Column("user_id", sa.BigInteger(), nullable=False),
        sa.Column("message_id", sa.String(64), nullable=False),
        sa.Column("rating", sa.String(8), nullable=False),
        sa.Column("reason", sa.String(64), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "rating IN ('up', 'down')", name=op.f("ck_assistant_feedback_rating_valid")
        ),
        sa.CheckConstraint(
            "length(message_id) BETWEEN 1 AND 64",
            name=op.f("ck_assistant_feedback_message_id_length"),
        ),
        sa.ForeignKeyConstraint(
            ["user_id"],
            ["users.user_id"],
            name=op.f("fk_assistant_feedback_user_id_users"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_assistant_feedback")),
    )
    op.create_index("ix_assistant_feedback_user_id", "assistant_feedback", ["user_id"])


def downgrade() -> None:
    op.drop_index("ix_assistant_feedback_user_id", table_name="assistant_feedback")
    op.drop_table("assistant_feedback")
