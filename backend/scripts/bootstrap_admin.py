#!/usr/bin/env python3
"""Create the first administrator without exposing credentials in source code."""
from getpass import getpass
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from sqlmodel import Session, select

from app.auth.password import hash_password
from app.database import engine
from app.models import User
from app.models.enums import UserRole, UserStatus


def main() -> None:
    print("DII Digital Library — initial administrator setup")
    student_number = input("Admin ID: ").strip()
    name = input("Full name: ").strip()
    email = input("Email: ").strip().lower()
    password = getpass("Password (minimum 12 characters): ")
    confirmation = getpass("Confirm password: ")

    if not 4 <= len(student_number) <= 20:
        raise SystemExit("Admin ID must contain 4–20 characters.")
    if len(name) < 2 or "@" not in email:
        raise SystemExit("Enter a valid name and email address.")
    if len(password) < 12:
        raise SystemExit("Use a password of at least 12 characters.")
    if password != confirmation:
        raise SystemExit("Passwords do not match.")

    with Session(engine) as session:
        existing = session.exec(
            select(User).where(
                (User.student_number == student_number) | (User.email == email)
            )
        ).first()
        if existing:
            raise SystemExit("An account with this ID or email already exists.")

        admin = User(
            student_number=student_number,
            email=email,
            name=name,
            password_hash=hash_password(password),
            role=UserRole.admin,
            status=UserStatus.active,
            borrow_limit=10,
        )
        session.add(admin)
        session.commit()

    print("Administrator account created. Keep the credentials private.")


if __name__ == "__main__":
    main()
