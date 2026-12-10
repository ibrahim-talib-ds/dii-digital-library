import secrets
import uuid
from base64 import urlsafe_b64encode
from datetime import datetime, timedelta, timezone
from hashlib import sha256
from typing import Annotated, Optional

from cryptography.fernet import Fernet, InvalidToken
from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel
from sqlalchemy import func, or_
from sqlmodel import Session, select

from app.auth.deps import AdminUser, CurrentUser, StaffUser
from app.auth.password import hash_password
from app.config import settings
from app.database import get_session
from app.models import Notification, RefreshToken, User
from app.models.enums import NotificationType, UserRole, UserStatus
from app.schemas.user import (
    QuickStudentCreateIn,
    UserCreateIn,
    UserListOut,
    UserOut,
    UserUpdateIn,
)


router = APIRouter(prefix="/users", tags=["users"])


def _to_out(u: User) -> UserOut:
    has_account = bool(u.password_hash)
    now = datetime.now(timezone.utc)
    data = UserOut.model_validate(u)
    data.has_account = has_account
    data.account_status = u.status.value if has_account else None
    data.temporary_password_available = bool(
        has_account
        and u.temporary_password_encrypted
        and u.must_change_password
        and (u.temporary_password_expires_at is None or u.temporary_password_expires_at > now)
    )
    return data


def _temporary_password_cipher() -> Fernet:
    material = (settings.jwt_secret + ":dii-temporary-password:v1").encode("utf-8")
    return Fernet(urlsafe_b64encode(sha256(material).digest()))


@router.get("", response_model=UserListOut)
def list_users(
    session: Annotated[Session, Depends(get_session)],
    _staff: StaffUser,
    role: Optional[str] = Query(default=None),
    study_status: Optional[str] = Query(default=None),
    has_account: Optional[bool] = Query(default=None),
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

    if study_status:
        stmt = stmt.where(User.study_status == study_status)

    if has_account is True:
        stmt = stmt.where(User.password_hash.is_not(None), User.password_hash != "")
    elif has_account is False:
        stmt = stmt.where(or_(User.password_hash.is_(None), User.password_hash == ""))

    if search:
        like = f"%{search.strip().lower()}%"
        stmt = stmt.where(
            or_(
                func.lower(User.name).like(like),
                func.lower(User.student_number).like(like),
                func.lower(func.coalesce(User.email, "")).like(like),
            )
        )

    total = session.exec(
        select(func.count()).select_from(stmt.subquery())
    ).one()

    stmt = stmt.order_by(User.name).offset((page - 1) * size).limit(size)
    rows = session.exec(stmt).all()

    return UserListOut(
        items=[_to_out(u) for u in rows],
        total=total, page=page, size=size,
    )


@router.post("/quick-student", response_model=UserOut, status_code=status.HTTP_201_CREATED)
def quick_register_student(
    body: QuickStudentCreateIn,
    session: Annotated[Session, Depends(get_session)],
    _staff: StaffUser,
):
    number = body.student_number.strip()
    email = str(body.email).strip().lower() if body.email else None

    if session.exec(select(User).where(User.student_number == number)).first():
        raise HTTPException(status.HTTP_409_CONFLICT, "Student ID already exists")

    if email and session.exec(select(User).where(func.lower(User.email) == email)).first():
        raise HTTPException(status.HTTP_409_CONFLICT, "This email is already used by another user")

    user = User(
        student_number=number,
        email=email,
        name=body.name.strip(),
        password_hash=None,
        role=UserRole.student,
        status=UserStatus.active,
        department=body.department,
        course=body.course,
        year=body.year,
        borrow_limit=3,
        study_status=body.study_status,
        enrollment_start=body.enrollment_start,
        enrollment_end=body.enrollment_end,
    )
    session.add(user)
    session.commit()
    session.refresh(user)
    return _to_out(user)


@router.post("", response_model=UserOut, status_code=status.HTTP_201_CREATED)
def create_user(
    body: UserCreateIn,
    session: Annotated[Session, Depends(get_session)],
    staff: StaffUser,
):
    if body.role != UserRole.student and staff.role != UserRole.admin:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Only administrators can create staff accounts")

    student_number = body.student_number.strip()
    email = str(body.email).strip().lower()
    name = body.name.strip()
    if len(student_number) < 4 or len(name) < 2:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, "Enter a valid user number and full name")

    existing_by_number = session.exec(
        select(User).where(User.student_number == student_number)
    ).first()
    existing_by_email = session.exec(
        select(User).where(func.lower(User.email) == email)
    ).first()

    if existing_by_email and (not existing_by_number or existing_by_email.id != existing_by_number.id):
        raise HTTPException(status.HTTP_409_CONFLICT, "An account with this email already exists")

    if existing_by_number:
        if existing_by_number.deleted_at is not None or existing_by_number.password_hash:
            raise HTTPException(status.HTTP_409_CONFLICT, "An account with this student number already exists")
        existing_by_number.email = email
        existing_by_number.name = name or existing_by_number.name
        existing_by_number.password_hash = hash_password(body.password)
        existing_by_number.status = UserStatus.active
        if body.department is not None:
            existing_by_number.department = body.department
        if body.course is not None:
            existing_by_number.course = body.course
        if body.year is not None:
            existing_by_number.year = body.year
        existing_by_number.updated_at = datetime.now(timezone.utc)
        session.add(existing_by_number)
        session.commit()
        session.refresh(existing_by_number)
        return _to_out(existing_by_number)

    limits = {UserRole.student: 3, UserRole.librarian: 5, UserRole.admin: 10}
    user = User(
        student_number=student_number,
        email=email,
        name=name,
        password_hash=hash_password(body.password),
        role=body.role,
        status=UserStatus.active,
        department=body.department,
        course=body.course,
        year=body.year,
        borrow_limit=limits[body.role],
    )
    session.add(user)
    session.commit()
    session.refresh(user)
    return _to_out(user)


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
    return _to_out(u)


@router.patch("/{user_id}", response_model=UserOut)
def update_user(
    user_id: uuid.UUID,
    body: UserUpdateIn,
    session: Annotated[Session, Depends(get_session)],
    me: CurrentUser,
):
    if me.role == UserRole.student:
        raise HTTPException(
            status.HTTP_403_FORBIDDEN,
            "Official student profile details are read-only. Use Change Password for account security.",
        )

    u = session.get(User, user_id)
    if not u or u.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "User not found")

    is_admin = me.role == UserRole.admin
    is_self = me.id == user_id
    can_librarian_edit_student = me.role == UserRole.librarian and u.role == UserRole.student
    if not (is_self or is_admin or can_librarian_edit_student):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Not allowed")

    changes = body.model_dump(exclude_unset=True)
    if not is_admin and ("leave_borrowing_allowed" in changes or "alumni_borrowing_allowed" in changes):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Only administrators can change borrowing policy exceptions")

    if "email" in changes:
        new_email = str(changes["email"]).strip().lower() if changes["email"] else None
        if not new_email and u.password_hash:
            raise HTTPException(status.HTTP_409_CONFLICT, "A login account requires an email address")
        if new_email:
            duplicate_email = session.exec(
                select(User).where(func.lower(User.email) == new_email, User.id != u.id)
            ).first()
            if duplicate_email:
                raise HTTPException(status.HTTP_409_CONFLICT, "This email is already used by another account")
        changes["email"] = new_email

    for k, v in changes.items():
        setattr(u, k, v)

    if u.study_status != "temporary_leave":
        u.leave_borrowing_allowed = False
    if u.study_status != "graduated":
        u.alumni_borrowing_allowed = False
    if u.study_status == "short_term" and (not u.enrollment_start or not u.enrollment_end):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, "Short-term students require enrolment start and end dates")
    if u.enrollment_start and u.enrollment_end and u.enrollment_end < u.enrollment_start:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, "Enrolment end date must be on or after the start date")

    u.updated_at = datetime.now(timezone.utc)
    session.add(u)
    session.commit()
    session.refresh(u)
    return _to_out(u)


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
    return _to_out(u)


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
    return _to_out(u)


@router.post("/{user_id}/reset-password")
def reset_user_password(
    user_id: uuid.UUID,
    session: Annotated[Session, Depends(get_session)],
    staff: StaffUser,
):
    account = session.get(User, user_id)
    if not account or account.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "User not found")
    if not account.password_hash:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "This student does not have a login account")
    if account.status != UserStatus.active:
        raise HTTPException(status.HTTP_409_CONFLICT, "This login account is not active. An administrator must review its status first.")

    temporary_password = secrets.token_urlsafe(18)
    now = datetime.now(timezone.utc)
    account.password_hash = hash_password(temporary_password)
    account.temporary_password_encrypted = _temporary_password_cipher().encrypt(temporary_password.encode()).decode()
    account.must_change_password = True
    account.temporary_password_expires_at = now + timedelta(hours=24)
    account.password_reset_at = now
    account.password_reset_by = staff.id
    account.updated_at = now
    session.add(account)

    tokens = session.exec(
        select(RefreshToken).where(RefreshToken.user_id == account.id, RefreshToken.revoked_at.is_(None))
    ).all()
    for token in tokens:
        token.revoked_at = now
        session.add(token)

    session.commit()
    return {"ok": True, "temporary_password": temporary_password, "expires_at": account.temporary_password_expires_at}


@router.get("/{user_id}/temporary-password")
def reveal_user_temporary_password(
    user_id: uuid.UUID,
    session: Annotated[Session, Depends(get_session)],
    _staff: StaffUser,
):
    account = session.get(User, user_id)
    if not account or account.deleted_at is not None or not account.temporary_password_encrypted or not account.must_change_password:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "No active temporary password. Generate a new one.")
    if account.temporary_password_expires_at and account.temporary_password_expires_at < datetime.now(timezone.utc):
        raise HTTPException(status.HTTP_410_GONE, "Temporary password expired. Generate a new one.")
    try:
        password = _temporary_password_cipher().decrypt(account.temporary_password_encrypted.encode()).decode()
    except (InvalidToken, ValueError):
        raise HTTPException(status.HTTP_500_INTERNAL_SERVER_ERROR, "Could not decrypt the temporary password. Generate a new one.")
    return {"student_number": account.student_number, "temporary_password": password, "expires_at": account.temporary_password_expires_at}


class MessageIn(BaseModel):
    title: str
    body: str


@router.post("/{user_id}/message")
def send_message(
    user_id: uuid.UUID,
    body: MessageIn,
    session: Annotated[Session, Depends(get_session)],
    _staff: StaffUser,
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
