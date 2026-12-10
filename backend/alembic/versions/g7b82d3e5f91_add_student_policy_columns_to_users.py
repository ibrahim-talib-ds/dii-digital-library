"""Add remaining student policy and date columns to users.

Revision ID: g7b82d3e5f91
Revises: f6a91c2d4e80
"""
from alembic import op
import sqlalchemy as sa


revision = "g7b82d3e5f91"
down_revision = "f6a91c2d4e80"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.execute("ALTER TABLE users ADD COLUMN IF NOT EXISTS leave_borrowing_allowed BOOLEAN NOT NULL DEFAULT false")
    op.execute("ALTER TABLE users ADD COLUMN IF NOT EXISTS alumni_borrowing_allowed BOOLEAN NOT NULL DEFAULT false")
    op.execute("ALTER TABLE users ADD COLUMN IF NOT EXISTS enrollment_start DATE")
    op.execute("ALTER TABLE users ADD COLUMN IF NOT EXISTS enrollment_end DATE")
    op.execute("ALTER TABLE users ADD COLUMN IF NOT EXISTS leave_until DATE")
    op.execute("CREATE INDEX IF NOT EXISTS ix_users_study_status ON users (study_status)")
    op.execute("ALTER TABLE users ALTER COLUMN email DROP NOT NULL")
    op.execute("ALTER TABLE users ALTER COLUMN password_hash DROP NOT NULL")


def downgrade() -> None:
    for col in ("leave_until", "enrollment_end", "enrollment_start", "alumni_borrowing_allowed", "leave_borrowing_allowed"):
        op.drop_column("users", col)
