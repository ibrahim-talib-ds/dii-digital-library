"""Add multiple programme assignments to books.

Revision ID: d3f45a67b890
Revises: c2e34f56a789
"""
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision = 'd3f45a67b890'
down_revision = 'c2e34f56a789'
branch_labels = None
depends_on = None

def upgrade() -> None:
    op.add_column('books', sa.Column('category_ids', postgresql.JSONB(astext_type=sa.Text()), nullable=False, server_default=sa.text("'[]'::jsonb")))
    op.execute("UPDATE books SET category_ids = jsonb_build_array(category_id::text) WHERE category_id IS NOT NULL")

def downgrade() -> None:
    op.drop_column('books', 'category_ids')
