import uuid
from datetime import date, datetime, timezone
from typing import Optional

from sqlalchemy import Boolean, Column, Date, SmallInteger, String, CheckConstraint
from sqlmodel import Field, SQLModel


class Student(SQLModel, table=True):
    """Canonical university identity; a student does not need a login account."""
    __tablename__ = "students"
    __table_args__ = (
        CheckConstraint(
            "study_status IN ('active', 'short_term', 'temporary_leave', 'left_university', 'graduated', 'suspended')",
            name="ck_students_study_status",
        ),
    )

    student_number: str = Field(max_length=20, primary_key=True)
    name: str = Field(max_length=120, index=True)
    email: Optional[str] = Field(default=None, max_length=120)
    department: Optional[str] = Field(default=None, max_length=120)
    course: Optional[str] = Field(default=None, max_length=160)
    year: Optional[int] = Field(default=None, sa_column=Column(SmallInteger))
    photo_url: Optional[str] = Field(default=None, max_length=500)
    study_status: str = Field(default="active", sa_column=Column(String(32), nullable=False, server_default="active", index=True))
    borrow_limit: int = Field(default=3, sa_column=Column(SmallInteger, nullable=False, server_default="3"))
    leave_borrowing_allowed: bool = Field(default=False, sa_column=Column(Boolean, nullable=False, server_default="false"))
    alumni_borrowing_allowed: bool = Field(default=False, sa_column=Column(Boolean, nullable=False, server_default="false"))
    enrollment_start: Optional[date] = Field(default=None, sa_column=Column(Date, nullable=True))
    enrollment_end: Optional[date] = Field(default=None, sa_column=Column(Date, nullable=True))
    leave_until: Optional[date] = Field(default=None, sa_column=Column(Date, nullable=True))
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
    updated_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
