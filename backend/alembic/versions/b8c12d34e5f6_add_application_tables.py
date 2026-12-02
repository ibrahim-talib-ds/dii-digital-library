"""Add tables used by the current application and per-copy barcodes.

Revision ID: b8c12d34e5f6
Revises: a17a93e28fee
"""
from typing import Sequence, Union

from alembic import op

revision: str = "b8c12d34e5f6"
down_revision: Union[str, Sequence[str], None] = "a17a93e28fee"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    # IF NOT EXISTS keeps this migration safe for installations where these
    # tables were previously created from SQLModel metadata.
    op.execute("""
        CREATE TABLE IF NOT EXISTS students_roster (
            student_number VARCHAR(20) PRIMARY KEY,
            name VARCHAR(120) NOT NULL,
            email VARCHAR(120) NOT NULL,
            department VARCHAR(120),
            year SMALLINT,
            created_at TIMESTAMPTZ NOT NULL DEFAULT now()
        )
    """)
    op.execute("""
        CREATE TABLE IF NOT EXISTS saved_books (
            id UUID PRIMARY KEY,
            user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            book_id UUID NOT NULL REFERENCES books(id) ON DELETE CASCADE,
            created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
            CONSTRAINT saved_books_user_id_book_id_key UNIQUE (user_id, book_id)
        )
    """)
    op.execute("""
        CREATE INDEX IF NOT EXISTS idx_saved_user
        ON saved_books (user_id)
    """)
    op.execute("""
        CREATE TABLE IF NOT EXISTS messages (
            id UUID PRIMARY KEY,
            sender_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            recipient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
            body TEXT NOT NULL,
            related_id UUID,
            related_type VARCHAR(40),
            read BOOLEAN NOT NULL DEFAULT FALSE,
            created_at TIMESTAMPTZ NOT NULL DEFAULT now()
        )
    """)
    op.execute("""
        CREATE INDEX IF NOT EXISTS idx_messages_recipient
        ON messages (recipient_id, read, created_at DESC)
    """)
    op.execute("""
        CREATE INDEX IF NOT EXISTS idx_messages_sender
        ON messages (sender_id, created_at DESC)
    """)
    op.execute("""
        ALTER TABLE books
        ADD COLUMN IF NOT EXISTS copy_ids JSONB
    """)
    # Pending requests and checked-out loans each allow only one active row
    # per student/book pair. Separate predicates preserve existing pending +
    # approved pairs while preventing duplicate requests and duplicate loans.
    op.execute("""
        CREATE UNIQUE INDEX IF NOT EXISTS uq_borrowings_pending_user_book
        ON borrowings (user_id, book_id) WHERE status = 'pending'
    """)
    op.execute("""
        CREATE UNIQUE INDEX IF NOT EXISTS uq_borrowings_loan_user_book
        ON borrowings (user_id, book_id) WHERE status IN ('approved', 'overdue')
    """)


def downgrade() -> None:
    op.execute("DROP INDEX IF EXISTS uq_borrowings_loan_user_book")
    op.execute("DROP INDEX IF EXISTS uq_borrowings_pending_user_book")
    op.execute("DROP INDEX IF EXISTS idx_messages_sender")
    op.execute("DROP INDEX IF EXISTS idx_messages_recipient")
    op.execute("DROP TABLE IF EXISTS messages")
    op.execute("DROP INDEX IF EXISTS idx_saved_user")
    op.execute("DROP TABLE IF EXISTS saved_books")
    op.execute("DROP TABLE IF EXISTS students_roster")
    op.execute("ALTER TABLE books DROP COLUMN IF EXISTS copy_ids")
