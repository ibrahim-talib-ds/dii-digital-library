from datetime import date, datetime
from typing import Optional
from pydantic import BaseModel, Field, EmailStr, ConfigDict, model_validator

STUDY_STATUSES = {
    "active", "short_term", "temporary_leave", "left_university", "graduated", "suspended"
}


class StudentOut(BaseModel):
    student_number: str
    name: str
    email: Optional[str] = None
    department: Optional[str] = None
    course: Optional[str] = None
    year: Optional[int] = None
    photo_url: Optional[str] = None
    study_status: str
    borrow_limit: int
    leave_borrowing_allowed: bool = False
    alumni_borrowing_allowed: bool = False
    enrollment_start: Optional[date] = None
    enrollment_end: Optional[date] = None
    leave_until: Optional[date] = None
    has_account: bool = False
    account_status: Optional[str] = None
    created_at: datetime

    model_config = ConfigDict(from_attributes=True)


class StudentCreateIn(BaseModel):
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


class StudentUpdateIn(BaseModel):
    name: Optional[str] = Field(default=None, min_length=2, max_length=120)
    email: Optional[EmailStr] = None
    department: Optional[str] = Field(default=None, max_length=120)
    course: Optional[str] = Field(default=None, max_length=160)
    year: Optional[int] = Field(default=None, ge=1, le=8)
    study_status: Optional[str] = None
    enrollment_start: Optional[date] = None
    enrollment_end: Optional[date] = None
    leave_until: Optional[date] = None
    borrow_limit: Optional[int] = Field(default=None, ge=0, le=20)
    leave_borrowing_allowed: Optional[bool] = None
    alumni_borrowing_allowed: Optional[bool] = None

    @model_validator(mode="after")
    def validate_status(self):
        if self.study_status is not None and self.study_status not in STUDY_STATUSES:
            raise ValueError("Invalid study status")
        if self.enrollment_start and self.enrollment_end and self.enrollment_end < self.enrollment_start:
            raise ValueError("Enrolment end date must be on or after the start date")
        return self


class StudentListOut(BaseModel):
    items: list[StudentOut]
    total: int
    page: int
    size: int
