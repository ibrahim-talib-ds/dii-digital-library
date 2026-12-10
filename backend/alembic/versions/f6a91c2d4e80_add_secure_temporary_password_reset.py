"""Add secure temporary password reset state to users.
Revision ID: f6a91c2d4e80
Revises: e5b67c89d012
"""
from alembic import op
import sqlalchemy as sa
revision = "f6a91c2d4e80"
down_revision = "e5b67c89d012"
branch_labels = None
depends_on = None
def upgrade() -> None:
    op.add_column("users", sa.Column("temporary_password_encrypted", sa.String(length=512), nullable=True))
    op.add_column("users", sa.Column("must_change_password", sa.Boolean(), nullable=False, server_default=sa.false()))
    op.add_column("users", sa.Column("temporary_password_expires_at", sa.DateTime(timezone=True), nullable=True))
    op.add_column("users", sa.Column("password_reset_at", sa.DateTime(timezone=True), nullable=True))
    op.add_column("users", sa.Column("password_reset_by", sa.Uuid(), nullable=True))
    op.create_foreign_key("fk_users_password_reset_by_users", "users", "users", ["password_reset_by"], ["id"], ondelete="SET NULL")
def downgrade() -> None:
    op.drop_constraint("fk_users_password_reset_by_users", "users", type_="foreignkey")
    for name in ("password_reset_by", "password_reset_at", "temporary_password_expires_at", "must_change_password", "temporary_password_encrypted"):
        op.drop_column("users", name)
