import uuid
from datetime import date, datetime, timezone
from typing import Optional

from sqlalchemy import Boolean, CheckConstraint, Column, Date, Enum as SAEnum, SmallInteger, String
from sqlmodel import Field, SQLModel

from app.models.enums import UserRole, UserStatus


class User(SQLModel, table=True):
    __tablename__ = "users"
    __table_args__ = (
        CheckConstraint(
            "study_status IN ('active', 'short_term', 'temporary_leave', 'left_university', 'graduated', 'suspended')",
            name="ck_users_study_status",
        ),
    )

    id: uuid.UUID = Field(default_factory=uuid.uuid4, primary_key=True)
    student_number: str = Field(max_length=20, unique=True, index=True)
    email: Optional[str] = Field(default=None, max_length=120, unique=True, index=True)
    name: str = Field(max_length=120)
    password_hash: Optional[str] = Field(default=None, max_length=255)
    temporary_password_encrypted: Optional[str] = Field(default=None, max_length=512)
    must_change_password: bool = Field(default=False)
    temporary_password_expires_at: Optional[datetime] = None
    password_reset_at: Optional[datetime] = None
    password_reset_by: Optional[uuid.UUID] = Field(default=None, foreign_key="users.id")
    role: UserRole = Field(
        default=UserRole.student,
        sa_column=Column(SAEnum(UserRole, name="user_role"), nullable=False),
    )
    status: UserStatus = Field(
        default=UserStatus.active,
        sa_column=Column(SAEnum(UserStatus, name="user_status"), nullable=False),
    )
    department: Optional[str] = Field(default=None, max_length=120)
    course: Optional[str] = Field(default=None, max_length=160)
    year: Optional[int] = Field(default=None, sa_column=Column(SmallInteger))
    phone: Optional[str] = Field(default=None, max_length=30)
    avatar_url: Optional[str] = Field(default=None)
    borrow_limit: int = Field(default=3, sa_column=Column(SmallInteger, nullable=False))
    study_status: str = Field(
        default="active",
        sa_column=Column(String(32), nullable=False, server_default="active", index=True),
    )
    leave_borrowing_allowed: bool = Field(
        default=False,
        sa_column=Column(Boolean, nullable=False, server_default="false"),
    )
    alumni_borrowing_allowed: bool = Field(
        default=False,
        sa_column=Column(Boolean, nullable=False, server_default="false"),
    )
    enrollment_start: Optional[date] = Field(default=None, sa_column=Column(Date, nullable=True))
    enrollment_end: Optional[date] = Field(default=None, sa_column=Column(Date, nullable=True))
    leave_until: Optional[date] = Field(default=None, sa_column=Column(Date, nullable=True))
    last_login_at: Optional[datetime] = None
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
    updated_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
    deleted_at: Optional[datetime] = None
