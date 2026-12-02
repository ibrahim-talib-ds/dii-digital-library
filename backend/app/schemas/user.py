import uuid
from datetime import datetime
from typing import Optional

from pydantic import BaseModel, EmailStr, Field

from app.models.enums import UserRole, UserStatus


class UserOut(BaseModel):
    id: uuid.UUID
    student_number: str
    # Existing imported student records may use reserved placeholder domains
    # (for example, .invalid). Output schemas must serialize stored values;
    # strict validation remains on UserCreateIn for newly-created accounts.
    email: str
    name: str
    role: UserRole
    status: UserStatus
    department: Optional[str] = None
    course: Optional[str] = None
    year: Optional[int] = None
    phone: Optional[str] = None
    avatar_url: Optional[str] = None
    borrow_limit: int
    last_login_at: Optional[datetime] = None
    created_at: datetime

    model_config = {"from_attributes": True}


class UserUpdateIn(BaseModel):
    name: Optional[str] = Field(default=None, min_length=2, max_length=120)
    phone: Optional[str] = Field(default=None, max_length=30)
    department: Optional[str] = Field(default=None, max_length=120)
    year: Optional[int] = Field(default=None, ge=1, le=6)
    avatar_url: Optional[str] = None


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
    year: Optional[int] = Field(default=None, ge=1, le=6)
