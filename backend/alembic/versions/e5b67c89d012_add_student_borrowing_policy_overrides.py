"""Add explicit, auditable exceptions for leave and alumni borrowing.

Revision ID: e5b67c89d012
Revises: e4a56b78c901
"""
from alembic import op
import sqlalchemy as sa

revision = "e5b67c89d012"
down_revision = "e4a56b78c901"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("students", sa.Column("leave_borrowing_allowed", sa.Boolean(), nullable=False, server_default=sa.false()))
    op.add_column("students", sa.Column("alumni_borrowing_allowed", sa.Boolean(), nullable=False, server_default=sa.false()))


def downgrade() -> None:
    op.drop_column("students", "alumni_borrowing_allowed")
    op.drop_column("students", "leave_borrowing_allowed")
