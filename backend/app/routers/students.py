from datetime import datetime, timezone
from typing import Annotated, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import func, or_
from sqlmodel import Session, select

from app.auth.deps import AdminUser, StaffUser
from app.database import get_session
from app.models import Student, User
from app.models.enums import UserRole
from app.schemas.student import StudentCreateIn, StudentListOut, StudentOut, StudentUpdateIn

router = APIRouter(prefix="/students", tags=["students"])


def _out(session: Session, student: Student) -> StudentOut:
    account = session.exec(select(User).where(
        User.student_id == student.student_number,
        User.role == UserRole.student,
        User.deleted_at.is_(None),
    )).first()
    data = StudentOut.model_validate(student)
    data.has_account = account is not None
    data.account_status = account.status.value if account else None
    return data


@router.get("", response_model=StudentListOut)
def list_students(
    session: Annotated[Session, Depends(get_session)],
    _staff: StaffUser,
    search: Optional[str] = Query(default=None, min_length=1, max_length=120),
    study_status: Optional[str] = Query(default=None),
    page: int = Query(default=1, ge=1),
    size: int = Query(default=20, ge=1, le=100),
):
    stmt = select(Student)
    if study_status:
        stmt = stmt.where(Student.study_status == study_status)
    if search:
        like = f"%{search.strip().lower()}%"
        stmt = stmt.where(or_(
            func.lower(Student.name).like(like),
            func.lower(Student.student_number).like(like),
            func.lower(Student.email).like(like),
        ))
    total = session.exec(select(func.count()).select_from(stmt.subquery())).one()
    rows = session.exec(stmt.order_by(Student.name).offset((page - 1) * size).limit(size)).all()
    return StudentListOut(items=[_out(session, row) for row in rows], total=total, page=page, size=size)


@router.post("", response_model=StudentOut, status_code=status.HTTP_201_CREATED)
def quick_register(
    body: StudentCreateIn,
    session: Annotated[Session, Depends(get_session)],
    _staff: StaffUser,
):
    number = body.student_number.strip()
    if session.get(Student, number):
        raise HTTPException(status.HTTP_409_CONFLICT, "Student ID already exists")
    account = session.exec(select(User).where(User.student_number == number, User.role == UserRole.student)).first()
    if account:
        raise HTTPException(status.HTTP_409_CONFLICT, "A student account already exists for this ID; link the existing account instead")
    student = Student(
        student_number=number, name=body.name.strip(), email=str(body.email).lower() if body.email else None,
        department=body.department, course=body.course, year=body.year,
        study_status=body.study_status, enrollment_start=body.enrollment_start,
        enrollment_end=body.enrollment_end,
    )
    session.add(student)
    session.commit()
    session.refresh(student)
    return _out(session, student)


@router.get("/{student_number}", response_model=StudentOut)
def get_student(student_number: str, session: Annotated[Session, Depends(get_session)], _staff: StaffUser):
    student = session.get(Student, student_number)
    if not student:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Student not found")
    return _out(session, student)


@router.patch("/{student_number}", response_model=StudentOut)
def update_student(
    student_number: str, body: StudentUpdateIn,
    session: Annotated[Session, Depends(get_session)], _admin: AdminUser,
):
    student = session.get(Student, student_number)
    if not student:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Student not found")
    changes = body.model_dump(exclude_unset=True)
    account = session.exec(select(User).where(
        User.student_id == student.student_number,
        User.role == UserRole.student,
        User.deleted_at.is_(None),
    )).first()
    if "email" in changes and account:
        new_email = str(changes["email"]).strip().lower() if changes["email"] else None
        if not new_email:
            raise HTTPException(status.HTTP_409_CONFLICT, "A linked login account requires an email address")
        duplicate_email = session.exec(select(User).where(
            User.email == new_email, User.id != account.id
        )).first()
        if duplicate_email:
            raise HTTPException(status.HTTP_409_CONFLICT, "This email is already used by another account")
        account.email = new_email
        session.add(account)
    for key, value in changes.items():
        setattr(student, key, str(value).lower() if key == "email" and value else value)
    if account:
        for student_field, account_field in (
            ("name", "name"), ("department", "department"),
            ("course", "course"), ("year", "year"),
            ("photo_url", "avatar_url"), ("borrow_limit", "borrow_limit"),
        ):
            if student_field in changes:
                setattr(account, account_field, changes[student_field])
        account.updated_at = datetime.now(timezone.utc)
        session.add(account)
    if student.study_status != "temporary_leave":
        student.leave_borrowing_allowed = False
    if student.study_status != "graduated":
        student.alumni_borrowing_allowed = False
    if student.study_status == "short_term" and (not student.enrollment_start or not student.enrollment_end):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "Short-term students require enrolment start and end dates")
    if student.enrollment_start and student.enrollment_end and student.enrollment_end < student.enrollment_start:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, "Enrolment end date must be on or after the start date")
    student.updated_at = datetime.now(timezone.utc)
    session.add(student)
    session.commit()
    session.refresh(student)
    return _out(session, student)
