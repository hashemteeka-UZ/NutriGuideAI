"""adaptive calories and Ramadan mode

Sixth post-freeze change (v2, §20.1). user_targets.adaptive_offset_kcal keeps the
user-approved correction to the formula TDEE (between -500 and 500 kcal) and the
reason ADAPTIVE marks the row created by that approval. user_profiles.ramadan_mode
switches the planner to the Ramadan slot template. Downgrade fails if ADAPTIVE rows
exist, which is acceptable: they are only written after this revision.

Revision ID: 0009
Revises: 0008
Create Date: 2026-11-30 13:00:00.000000
"""

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op

revision: str = "0009"
down_revision: str | Sequence[str] | None = "0008"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None

REASON_0001 = (
    "reason IN ('INITIAL', 'WEIGHT_UPDATE', 'GOAL_CHANGE', 'PROFILE_CHANGE', 'FORMULA_CHANGE')"
)
REASON = (
    "reason IN ('INITIAL', 'WEIGHT_UPDATE', 'GOAL_CHANGE', 'PROFILE_CHANGE', "
    "'FORMULA_CHANGE', 'ADAPTIVE')"
)
OFFSET_RANGE = "adaptive_offset_kcal BETWEEN -500 AND 500"


def upgrade() -> None:
    op.add_column(
        "user_targets",
        sa.Column(
            "adaptive_offset_kcal", sa.Integer(), server_default=sa.text("0"), nullable=False
        ),
    )
    op.create_check_constraint(
        op.f("ck_user_targets_adaptive_offset_range"), "user_targets", OFFSET_RANGE
    )
    op.drop_constraint(op.f("ck_user_targets_reason_valid"), "user_targets", type_="check")
    op.create_check_constraint(op.f("ck_user_targets_reason_valid"), "user_targets", REASON)
    op.add_column(
        "user_profiles",
        sa.Column("ramadan_mode", sa.Boolean(), server_default=sa.text("false"), nullable=False),
    )


def downgrade() -> None:
    op.drop_column("user_profiles", "ramadan_mode")
    op.drop_constraint(op.f("ck_user_targets_reason_valid"), "user_targets", type_="check")
    op.create_check_constraint(op.f("ck_user_targets_reason_valid"), "user_targets", REASON_0001)
    op.drop_constraint(op.f("ck_user_targets_adaptive_offset_range"), "user_targets", type_="check")
    op.drop_column("user_targets", "adaptive_offset_kcal")
