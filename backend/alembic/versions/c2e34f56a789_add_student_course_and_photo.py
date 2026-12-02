"""Add course and photo fields to the student roster and user profile."""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa

revision: str = "c2e34f56a789"
down_revision: Union[str, Sequence[str], None] = "b9d23e45f607"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("students_roster", sa.Column("course", sa.String(length=160), nullable=True))
    op.add_column("students_roster", sa.Column("photo_url", sa.String(length=500), nullable=True))
    op.add_column("users", sa.Column("course", sa.String(length=160), nullable=True))


def downgrade() -> None:
    op.drop_column("users", "course")
    op.drop_column("students_roster", "photo_url")
    op.drop_column("students_roster", "course")
