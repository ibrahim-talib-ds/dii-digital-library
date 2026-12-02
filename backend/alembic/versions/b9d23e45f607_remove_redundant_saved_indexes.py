"""Remove redundant indexes left by the compatibility migration.

Revision ID: b9d23e45f607
Revises: b8c12d34e5f6
"""
from typing import Sequence, Union

from alembic import op

revision: str = "b9d23e45f607"
down_revision: Union[str, Sequence[str], None] = "b8c12d34e5f6"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.execute("DROP INDEX IF EXISTS uq_saved_books_user_book")
    op.execute("DROP INDEX IF EXISTS idx_saved_books_user")


def downgrade() -> None:
    op.execute("CREATE UNIQUE INDEX IF NOT EXISTS uq_saved_books_user_book ON saved_books (user_id, book_id)")
    op.execute("CREATE INDEX IF NOT EXISTS idx_saved_books_user ON saved_books (user_id)")
