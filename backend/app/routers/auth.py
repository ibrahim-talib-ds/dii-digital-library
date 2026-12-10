import uuid
import hmac
from datetime import datetime, timezone
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlmodel import Session, select

from app.database import get_session
from app.config import settings
from app.models import User, RefreshToken
from app.models.enums import UserRole, UserStatus
from app.schemas import SignupIn, LoginIn, TokenOut, UserOut
from app.schemas.auth import RefreshIn, LogoutIn
from app.auth.password import hash_password, verify_password
from app.auth.tokens import (
    create_access_token,
    generate_refresh_token,
    hash_refresh_token,
    refresh_expiry,
)
from app.auth.deps import CurrentUser, PasswordChangeUser


router = APIRouter(prefix="/auth", tags=["auth"])

DEFAULT_LIMITS = {
    UserRole.student: 3,
    UserRole.librarian: 5,
    UserRole.admin: 10,
}


def _issue_tokens(session: Session, user: User) -> TokenOut:
    access = create_access_token(user.id, user.role.value)
    raw_refresh = generate_refresh_token()
    rt = RefreshToken(
        user_id=user.id,
        token_hash=hash_refresh_token(raw_refresh),
        expires_at=refresh_expiry(),
    )
    session.add(rt)
    session.commit()
    return TokenOut(
        access_token=access,
        refresh_token=raw_refresh,
        user=UserOut.model_validate(user),
    )


# ═══════════════════════════════════════════════════════════════
# GET /auth/roster/{student_number} — lookup student info
# ═══════════════════════════════════════════════════════════════
@router.get("/roster/{student_number}")
def lookup_roster(student_number: str):
    # A student number is an identifier, not proof of identity. Do not expose
    # names/emails or allow account activation until an official verification
    # challenge (university API + verified contact channel) is configured.
    raise HTTPException(
        status.HTTP_503_SERVICE_UNAVAILABLE,
        "Student activation is temporarily unavailable until university identity verification is configured.",
    )


# ═══════════════════════════════════════════════════════════════
# POST /auth/signup
# ═══════════════════════════════════════════════════════════════
@router.post("/signup", response_model=TokenOut, status_code=status.HTTP_201_CREATED)
def signup(body: SignupIn):
    # Do not accept a student number + user-chosen password as identity proof.
    # Enable activation only after the university API and a verified OTP flow
    # have been integrated.
    raise HTTPException(
        status.HTTP_503_SERVICE_UNAVAILABLE,
        "New student activation is not available yet. Please contact the library until university verification is enabled.",
    )


# ═══════════════════════════════════════════════════════════════
# POST /auth/librarian-signup — allow staff self-registration
# ═══════════════════════════════════════════════════════════════
class LibrarianSignupIn(BaseModel):
    staff_number: str = Field(min_length=4, max_length=20)
    name: str = Field(min_length=2, max_length=120)
    password: str = Field(min_length=8, max_length=72)
    department: str | None = None
    invite_code: str = Field(min_length=1, max_length=128)


@router.post("/librarian-signup", response_model=TokenOut, status_code=201)
def librarian_signup(
    body: LibrarianSignupIn,
    session: Annotated[Session, Depends(get_session)],
):
    configured_code = settings.librarian_signup_code
    if not configured_code:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, "Staff registration is disabled. Contact an administrator.")
    if not hmac.compare_digest(body.invite_code, configured_code):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Invalid staff invitation code")

    email = f"{body.staff_number}@dii.tj"

    existing = session.exec(
        select(User).where(
            (User.student_number == body.staff_number) | (User.email == email)
        )
    ).first()
    if existing:
        raise HTTPException(status.HTTP_409_CONFLICT,
                            "Staff ID already registered")

    user = User(
        student_number=body.staff_number,
        email=email,
        name=body.name,
        password_hash=hash_password(body.password),
        role=UserRole.librarian,
        status=UserStatus.active,
        department=body.department,
        borrow_limit=DEFAULT_LIMITS[UserRole.librarian],
    )
    session.add(user)
    session.commit()
    session.refresh(user)
    return _issue_tokens(session, user)


@router.post("/login", response_model=TokenOut)
def login(
    body: LoginIn,
    session: Annotated[Session, Depends(get_session)],
):
    user = session.exec(
        select(User).where(User.student_number == body.student_number)
    ).first()
    if not user or user.deleted_at is not None or not user.password_hash:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid credentials")
    if not verify_password(body.password, user.password_hash):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid credentials")
    if user.must_change_password and user.temporary_password_expires_at and user.temporary_password_expires_at <= datetime.now(timezone.utc):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Temporary password expired. Ask a librarian or administrator to generate a new one.")
    if user.status != UserStatus.active:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Account blocked")

    user.last_login_at = datetime.now(timezone.utc)
    session.add(user)
    session.commit()
    session.refresh(user)
    return _issue_tokens(session, user)


@router.post("/refresh", response_model=TokenOut)
def refresh(
    body: RefreshIn,
    session: Annotated[Session, Depends(get_session)],
):
    token_hash = hash_refresh_token(body.refresh_token)
    rt = session.exec(
        select(RefreshToken).where(RefreshToken.token_hash == token_hash)
    ).first()
    if not rt or rt.revoked_at is not None:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid refresh token")
    if rt.expires_at < datetime.now(timezone.utc):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Refresh token expired")

    user = session.get(User, rt.user_id)
    if not user or user.deleted_at is not None or not user.password_hash:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "User not found")
    if user.status != UserStatus.active:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Account blocked")

    rt.revoked_at = datetime.now(timezone.utc)
    session.add(rt)
    session.commit()
    return _issue_tokens(session, user)


@router.post("/logout")
def logout(
    body: LogoutIn,
    session: Annotated[Session, Depends(get_session)],
    _user: CurrentUser,
):
    token_hash = hash_refresh_token(body.refresh_token)
    rt = session.exec(
        select(RefreshToken).where(RefreshToken.token_hash == token_hash)
    ).first()
    if rt and rt.revoked_at is None:
        rt.revoked_at = datetime.now(timezone.utc)
        session.add(rt)
        session.commit()
    return {"ok": True}


class ChangePasswordIn(BaseModel):
    current_password: str = Field(min_length=1, max_length=72)
    new_password: str = Field(min_length=10, max_length=72)
    confirm_password: str = Field(min_length=10, max_length=72)


@router.post("/change-password")
def change_password(
    body: ChangePasswordIn,
    session: Annotated[Session, Depends(get_session)],
    user: PasswordChangeUser,
):
    if body.new_password != body.confirm_password:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, "New password and confirmation do not match")
    if body.current_password == body.new_password:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, "Choose a password different from your current password")
    if not verify_password(body.current_password, user.password_hash):
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Current password is incorrect")

    user.password_hash = hash_password(body.new_password)
    user.temporary_password_encrypted = None
    user.must_change_password = False
    user.temporary_password_expires_at = None
    user.updated_at = datetime.now(timezone.utc)
    session.add(user)

    # Revoke every refresh token so other signed-in devices must authenticate again.
    tokens = session.exec(select(RefreshToken).where(
        RefreshToken.user_id == user.id,
        RefreshToken.revoked_at.is_(None),
    )).all()
    for token in tokens:
        token.revoked_at = datetime.now(timezone.utc)
        session.add(token)
    session.commit()
    return {"ok": True, "message": "Password changed. Please sign in again on your other devices."}
