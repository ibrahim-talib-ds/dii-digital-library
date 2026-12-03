import uuid
from datetime import datetime, timezone
from typing import Annotated, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel
from sqlalchemy import func, or_
from sqlmodel import Session, select

from app.database import get_session
from app.models import User, Borrowing, Notification, Student
from app.models.enums import UserRole, UserStatus, BorrowStatus, NotificationType
from app.schemas import UserOut, UserUpdateIn, UserListOut, UserCreateIn
from app.auth.deps import CurrentUser, StaffUser, AdminUser
from app.auth.password import hash_password


router = APIRouter(prefix="/users", tags=["users"])


# ═══════════════════════════════════════════════════════════════
# GET /users — staff only, filter by role + search
# ═══════════════════════════════════════════════════════════════
@router.get("", response_model=UserListOut)
def list_users(
    session: Annotated[Session, Depends(get_session)],
    _staff: StaffUser,
    role: Optional[str] = Query(default=None),
    search: Optional[str] = Query(default=None, min_length=1, max_length=120),
    page: int = Query(default=1, ge=1),
    size: int = Query(default=20, ge=1, le=100),
):
    stmt = select(User).where(User.deleted_at.is_(None))

    if role:
        try:
            stmt = stmt.where(User.role == UserRole(role))
        except ValueError:
            raise HTTPException(status.HTTP_400_BAD_REQUEST, "Invalid role")

    if search:
        like = f"%{search.lower()}%"
        stmt = stmt.where(
            or_(
                func.lower(User.name).like(like),
                func.lower(User.student_number).like(like),
                func.lower(User.email).like(like),
            )
        )

    total = session.exec(
        select(func.count()).select_from(stmt.subquery())
    ).one()

    stmt = stmt.order_by(User.name).offset((page - 1) * size).limit(size)
    rows = session.exec(stmt).all()

    return UserListOut(
        items=[UserOut.model_validate(u) for u in rows],
        total=total, page=page, size=size,
    )


# ═══════════════════════════════════════════════════════════════
# POST /users — admin creates a student, librarian, or admin account
# ═══════════════════════════════════════════════════════════════
@router.post("", response_model=UserOut, status_code=status.HTTP_201_CREATED)
def create_user(
    body: UserCreateIn,
    session: Annotated[Session, Depends(get_session)],
    _admin: AdminUser,
):
    student_number = body.student_number.strip()
    email = str(body.email).strip().lower()
    name = body.name.strip()
    if len(student_number) < 4 or len(name) < 2:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, "Enter a valid user number and full name")

    existing = session.exec(
        select(User).where(
            or_(User.student_number == student_number, User.email == email)
        )
    ).first()
    if existing:
        field = "student number" if existing.student_number == student_number else "email"
        raise HTTPException(status.HTTP_409_CONFLICT, f"An account with this {field} already exists")

    limits = {UserRole.student: 3, UserRole.librarian: 5, UserRole.admin: 10}
    student = None
    if body.role == UserRole.student:
        student = session.get(Student, student_number)
        if student is None:
            student = Student(
                student_number=student_number, name=name, email=email,
                department=body.department, course=body.course, year=body.year,
            )
            session.add(student)
            session.flush()
        elif student.email and student.email.lower() != email:
            raise HTTPException(status.HTTP_409_CONFLICT, "Student directory email differs; update and verify the student record first")
        elif not student.email:
            student.email = email
            session.add(student)
            session.flush()

    user = User(
        student_number=student_number,
        student_id=student.student_number if student else None,
        email=student.email if student and student.email else email,
        name=student.name if student else name,
        password_hash=hash_password(body.password),
        role=body.role,
        status=UserStatus.active,
        department=student.department if student else body.department,
        course=student.course if student else body.course,
        year=student.year if student else body.year,
        avatar_url=student.photo_url if student else None,
        borrow_limit=student.borrow_limit if student else limits[body.role],
    )
    session.add(user)
    session.commit()
    session.refresh(user)
    return UserOut.model_validate(user)


# ═══════════════════════════════════════════════════════════════
# GET /users/{id} — self or staff
# ═══════════════════════════════════════════════════════════════
@router.get("/{user_id}", response_model=UserOut)
def get_user(
    user_id: uuid.UUID,
    session: Annotated[Session, Depends(get_session)],
    me: CurrentUser,
):
    if me.id != user_id and me.role not in (UserRole.librarian, UserRole.admin):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Not allowed")

    u = session.get(User, user_id)
    if not u or u.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "User not found")
    return UserOut.model_validate(u)


# ═══════════════════════════════════════════════════════════════
# PATCH /users/{id} — self (limited) or admin (full)
# ═══════════════════════════════════════════════════════════════
@router.patch("/{user_id}", response_model=UserOut)
def update_user(
    user_id: uuid.UUID,
    body: UserUpdateIn,
    session: Annotated[Session, Depends(get_session)],
    me: CurrentUser,
):
    is_admin = me.role == UserRole.admin
    is_self  = me.id == user_id
    if me.role == UserRole.student and is_self:
        raise HTTPException(
            status.HTTP_403_FORBIDDEN,
            "Official student profile details are read-only. Use Change Password for account security.",
        )
    if not (is_self or is_admin):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Not allowed")

    u = session.get(User, user_id)
    if not u or u.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "User not found")

    changes = body.model_dump(exclude_unset=True)
    for k, v in changes.items():
        setattr(u, k, v)

    # Student identity is canonical in students; keep account profile edits in sync.
    if u.role == UserRole.student and u.student_id:
        student = session.get(Student, u.student_id)
        if student:
            for account_field, student_field in (
                ("name", "name"), ("department", "department"),
                ("year", "year"), ("avatar_url", "photo_url"),
            ):
                if account_field in changes:
                    setattr(student, student_field, changes[account_field])
            student.updated_at = datetime.now(timezone.utc)
            session.add(student)

    u.updated_at = datetime.now(timezone.utc)
    session.add(u)
    session.commit()
    session.refresh(u)
    return UserOut.model_validate(u)


# ═══════════════════════════════════════════════════════════════
# POST /users/{id}/block — admin
# ═══════════════════════════════════════════════════════════════
@router.post("/{user_id}/block", response_model=UserOut)
def block_user(
    user_id: uuid.UUID,
    session: Annotated[Session, Depends(get_session)],
    admin: AdminUser,
):
    if admin.id == user_id:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Cannot block yourself")

    u = session.get(User, user_id)
    if not u or u.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "User not found")

    u.status = UserStatus.blocked
    u.updated_at = datetime.now(timezone.utc)
    session.add(u)
    session.commit()
    session.refresh(u)
    return UserOut.model_validate(u)


# ═══════════════════════════════════════════════════════════════
# POST /users/{id}/unblock — admin
# ═══════════════════════════════════════════════════════════════
@router.post("/{user_id}/unblock", response_model=UserOut)
def unblock_user(
    user_id: uuid.UUID,
    session: Annotated[Session, Depends(get_session)],
    _admin: AdminUser,
):
    u = session.get(User, user_id)
    if not u or u.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "User not found")

    u.status = UserStatus.active
    u.updated_at = datetime.now(timezone.utc)
    session.add(u)
    session.commit()
    session.refresh(u)
    return UserOut.model_validate(u)


# ═══════════════════════════════════════════════════════════════
# POST /users/{id}/message — staff sends a message (creates a notification)
# ═══════════════════════════════════════════════════════════════
class MessageIn(BaseModel):
    title: str
    body: str


@router.post("/{user_id}/message")
def send_message(
    user_id: uuid.UUID,
    body: MessageIn,
    session: Annotated[Session, Depends(get_session)],
    staff: StaffUser,
):
    target = session.get(User, user_id)
    if not target or target.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "User not found")

    if not body.title.strip() or not body.body.strip():
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Title and body required")

    n = Notification(
        user_id=user_id,
        type=NotificationType.info,
        title=body.title.strip()[:200],
        body=body.body.strip()[:1000],
    )
    session.add(n)
    session.commit()
    session.refresh(n)

    return {"ok": True, "notification_id": str(n.id)}
