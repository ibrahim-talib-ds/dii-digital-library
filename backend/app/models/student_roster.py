from datetime import datetime, timezone
from typing import Optional

from sqlalchemy import Column, SmallInteger
from sqlmodel import Field, SQLModel


class StudentRoster(SQLModel, table=True):
    __tablename__ = "students_roster"

    student_number: str = Field(max_length=20, primary_key=True)
    name: str = Field(max_length=120)
    email: str = Field(max_length=120)
    department: Optional[str] = Field(default=None, max_length=120)
    course: Optional[str] = Field(default=None, max_length=160)
    year: Optional[int] = Field(default=None, sa_column=Column(SmallInteger))
    photo_url: Optional[str] = Field(default=None, max_length=500)
    created_at: datetime = Field(default_factory=lambda: datetime.now(timezone.utc))
