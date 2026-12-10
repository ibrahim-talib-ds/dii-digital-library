import uuid
from datetime import datetime, timezone
from typing import Annotated

from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from sqlmodel import Session

from app.database import get_session
from app.models import User
from app.models.enums import UserRole, UserStatus
from app.auth.tokens import decode_access_token


_bearer = HTTPBearer(auto_error=False)


def _resolve_current_user(
    creds: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)],
    session: Annotated[Session, Depends(get_session)],
) -> User:
    if creds is None or not creds.credentials:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Missing token")
    payload = decode_access_token(creds.credentials)
    if not payload:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid or expired token")

    try:
        user_id = uuid.UUID(payload["sub"])
    except Exception:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Invalid token subject")

    user = session.get(User, user_id)
    if not user or user.deleted_at is not None:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "User not found")
    if user.status != UserStatus.active:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Account blocked")

    return user


def get_current_user(creds: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)], session: Annotated[Session, Depends(get_session)]) -> User:
    # A temporary password is a security reminder, not a restriction on library access.
    # Students can use the library normally and change the password from their profile.
    return _resolve_current_user(creds, session)


def get_password_change_user(creds: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)], session: Annotated[Session, Depends(get_session)]) -> User:
    user = _resolve_current_user(creds, session)
    if user.must_change_password and user.temporary_password_expires_at and user.temporary_password_expires_at <= datetime.now(timezone.utc):
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Temporary password expired. Ask a librarian or administrator to generate a new one.")
    return user


def require_role(*roles: UserRole):
    """Returns a dependency that ensures the current user has one of the roles."""
    allowed = set(roles)

    def _checker(user: Annotated[User, Depends(get_current_user)]) -> User:
        if user.role not in allowed:
            raise HTTPException(status.HTTP_403_FORBIDDEN, "Insufficient permissions")
        return user

    return _checker


# Convenience aliases
CurrentUser = Annotated[User, Depends(get_current_user)]
PasswordChangeUser = Annotated[User, Depends(get_password_change_user)]
StaffUser   = Annotated[User, Depends(require_role(UserRole.librarian, UserRole.admin))]
AdminUser   = Annotated[User, Depends(require_role(UserRole.admin))]
