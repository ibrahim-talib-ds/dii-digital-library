import uuid
from datetime import date, datetime
from typing import Optional

from pydantic import BaseModel, EmailStr, Field, model_validator

from app.models.enums import UserRole, UserStatus

STUDY_STATUSES = {
    "active", "short_term", "temporary_leave", "left_university", "graduated", "suspended"
}


class UserOut(BaseModel):
    id: uuid.UUID
    student_number: str
    email: Optional[str] = None
    name: str
    role: UserRole
    status: UserStatus
    must_change_password: bool = False
    department: Optional[str] = None
    course: Optional[str] = None
    year: Optional[int] = None
    phone: Optional[str] = None
    avatar_url: Optional[str] = None
    borrow_limit: int
    study_status: str = "active"
    leave_borrowing_allowed: bool = False
    alumni_borrowing_allowed: bool = False
    enrollment_start: Optional[date] = None
    enrollment_end: Optional[date] = None
    leave_until: Optional[date] = None
    has_account: bool = False
    account_status: Optional[str] = None
    temporary_password_available: bool = False
    last_login_at: Optional[datetime] = None
    created_at: datetime

    model_config = {"from_attributes": True}


class UserUpdateIn(BaseModel):
    name: Optional[str] = Field(default=None, min_length=2, max_length=120)
    email: Optional[EmailStr] = None
    phone: Optional[str] = Field(default=None, max_length=30)
    department: Optional[str] = Field(default=None, max_length=120)
    course: Optional[str] = Field(default=None, max_length=160)
    year: Optional[int] = Field(default=None, ge=1, le=8)
    avatar_url: Optional[str] = None
    borrow_limit: Optional[int] = Field(default=None, ge=0, le=20)
    study_status: Optional[str] = None
    enrollment_start: Optional[date] = None
    enrollment_end: Optional[date] = None
    leave_until: Optional[date] = None
    leave_borrowing_allowed: Optional[bool] = None
    alumni_borrowing_allowed: Optional[bool] = None

    @model_validator(mode="after")
    def validate_status(self):
        if self.study_status is not None and self.study_status not in STUDY_STATUSES:
            raise ValueError("Invalid study status")
        if self.enrollment_start and self.enrollment_end and self.enrollment_end < self.enrollment_start:
            raise ValueError("Enrolment end date must be on or after the start date")
        return self


class UserListOut(BaseModel):
    items: list[UserOut]
    total: int
    page: int
    size: int


class UserCreateIn(BaseModel):
    student_number: str = Field(min_length=4, max_length=20)
    email: EmailStr
    name: str = Field(min_length=2, max_length=120)
    password: str = Field(min_length=8, max_length=72)
    role: UserRole
    department: Optional[str] = Field(default=None, max_length=120)
    course: Optional[str] = Field(default=None, max_length=160)
    year: Optional[int] = Field(default=None, ge=1, le=8)


class QuickStudentCreateIn(BaseModel):
    student_number: str = Field(min_length=4, max_length=20)
    name: str = Field(min_length=2, max_length=120)
    email: Optional[EmailStr] = None
    department: Optional[str] = Field(default=None, max_length=120)
    course: Optional[str] = Field(default=None, max_length=160)
    year: Optional[int] = Field(default=None, ge=1, le=8)
    study_status: str = "active"
    enrollment_start: Optional[date] = None
    enrollment_end: Optional[date] = None

    @model_validator(mode="after")
    def validate_status_and_dates(self):
        if self.study_status not in STUDY_STATUSES:
            raise ValueError("Invalid study status")
        if self.study_status == "short_term" and (not self.enrollment_start or not self.enrollment_end):
            raise ValueError("Short-term students require enrolment start and end dates")
        if self.enrollment_start and self.enrollment_end and self.enrollment_end < self.enrollment_start:
            raise ValueError("Enrolment end date must be on or after the start date")
        return self
