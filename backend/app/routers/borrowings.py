import uuid
from datetime import datetime, timedelta, timezone
from typing import Annotated, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import func, or_
from sqlmodel import Session, select

from app.database import get_session
from app.models import Book, Borrowing, Notification, User, Student
from app.models.enums import BorrowStatus, NotificationType, UserRole
from app.schemas import BorrowingIn, BorrowingOut, ApproveIn, BorrowingListOut
from app.schemas.borrowing import StudentBorrowRequestIn
from app.auth.deps import CurrentUser, StaffUser


from pydantic import BaseModel, Field

class IssueIn(BaseModel):
    student_number: str = Field(min_length=4, max_length=20)
    book_code: str = Field(min_length=2, max_length=40)
    days: int = Field(default=14, ge=1, le=90)
    notes: Optional[str] = None


router = APIRouter(prefix="/borrowings", tags=["borrowings"])


# ═══════════════════════════════════════════════════════════════
# helpers
# ═══════════════════════════════════════════════════════════════
def _hydrate(session: Session, b: Borrowing) -> BorrowingOut:
    out = BorrowingOut.model_validate(b)
    book = session.get(Book, b.book_id)
    if book:
        out.book_title = book.title
        out.book_cover = book.cover_url
        out.book_code  = book.book_code
    student = session.get(Student, b.student_id)
    if student:
        out.student_name = student.name
        out.student_number = student.student_number
    return out


def _notify(session: Session, user_id: uuid.UUID | None, ntype: NotificationType,
            title: str, body: str, related_id: uuid.UUID | None = None):
    if user_id is None:
        return
    n = Notification(
        user_id=user_id,
        type=ntype,
        title=title,
        body=body,
        related_id=related_id,
        related_type="borrowing",
    )
    session.add(n)


def _notify_staff(session: Session, ntype: NotificationType,
                  title: str, body: str, related_id: uuid.UUID | None = None):
    staff = session.exec(
        select(User).where(
            User.role.in_([UserRole.librarian, UserRole.admin]),
            User.deleted_at.is_(None),
            User.status == "active",
        )
    ).all()
    for u in staff:
        _notify(session, u.id, ntype, title, body, related_id)


def _assert_student_eligible(student: Student) -> None:
    today = datetime.now(timezone.utc).date()
    if student.study_status == "active":
        return
    if student.study_status == "short_term":
        if student.enrollment_start and student.enrollment_end and student.enrollment_start <= today <= student.enrollment_end:
            return
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Student enrolment period is not active")
    if student.study_status == "temporary_leave":
        if student.leave_borrowing_allowed:
            return
        raise HTTPException(status.HTTP_403_FORBIDDEN, "New borrowing is disabled during temporary leave")
    if student.study_status == "graduated" and student.alumni_borrowing_allowed:
        return
    labels = {
        "left_university": "Student has left the university",
        "graduated": "Graduated students cannot borrow by default",
        "suspended": "Student borrowing is suspended",
    }
    raise HTTPException(status.HTTP_403_FORBIDDEN, labels.get(student.study_status, "Student is not eligible to borrow"))


# ═══════════════════════════════════════════════════════════════
# POST /borrowings — student requests a book
# ═══════════════════════════════════════════════════════════════
@router.post("", response_model=BorrowingOut, status_code=status.HTTP_201_CREATED)
def request_borrow(
    body: BorrowingIn,
    session: Annotated[Session, Depends(get_session)],
    user: CurrentUser,
):
    if user.role != UserRole.student or not user.student_id:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "A linked student account is required")
    student = session.exec(
        select(Student).where(Student.student_number == user.student_id).with_for_update()
    ).first()
    if not student:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Student profile not found")
    _assert_student_eligible(student)

    book = session.get(Book, body.book_id)
    if not book or book.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Book not found")

    dup = session.exec(select(Borrowing).where(
        Borrowing.student_id == student.student_number,
        Borrowing.book_id == book.id,
        Borrowing.status.in_([BorrowStatus.pending, BorrowStatus.approved, BorrowStatus.overdue]),
    )).first()
    if dup:
        raise HTTPException(status.HTTP_409_CONFLICT, "You already have an active request for this book")

    active = session.exec(select(func.count()).select_from(Borrowing).where(
        Borrowing.student_id == student.student_number,
        Borrowing.status.in_([BorrowStatus.approved, BorrowStatus.overdue]),
    )).one()
    if active >= student.borrow_limit:
        raise HTTPException(status.HTTP_409_CONFLICT, f"Borrow limit reached ({student.borrow_limit})")

    b = Borrowing(
        user_id=user.id,
        student_id=student.student_number,
        book_id=book.id,
        status=BorrowStatus.pending,
        notes=body.notes,
    )
    session.add(b)
    session.flush()
    _notify_staff(session, NotificationType.request, "New borrow request",
                  f'{student.name} requested "{book.title}"', related_id=b.id)
    session.commit()
    session.refresh(b)
    return _hydrate(session, b)


# ═══════════════════════════════════════════════════════════════
# POST /borrowings/request-for-student — staff records a verified request
# for a student who does not have a digital-library login account.
# ═══════════════════════════════════════════════════════════════
@router.post("/request-for-student", response_model=BorrowingOut, status_code=status.HTTP_201_CREATED)
def request_for_student(
    body: StudentBorrowRequestIn,
    session: Annotated[Session, Depends(get_session)],
    staff: StaffUser,
):
    student = session.exec(
        select(Student).where(Student.student_number == body.student_number).with_for_update()
    ).first()
    if not student:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Student not found. Verify and register the student first.")
    _assert_student_eligible(student)
    book = session.get(Book, body.book_id)
    if not book or book.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Book not found")
    if not book.pdf_url:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Select a digital book with an online file")
    duplicate = session.exec(select(Borrowing).where(
        Borrowing.student_id == student.student_number,
        Borrowing.book_id == book.id,
        Borrowing.status.in_([BorrowStatus.pending, BorrowStatus.approved, BorrowStatus.overdue]),
    )).first()
    if duplicate:
        raise HTTPException(status.HTTP_409_CONFLICT, "Student already has an active request or loan for this book")
    active = session.exec(select(func.count()).select_from(Borrowing).where(
        Borrowing.student_id == student.student_number,
        Borrowing.status.in_([BorrowStatus.approved, BorrowStatus.overdue]),
    )).one()
    if active >= student.borrow_limit:
        raise HTTPException(status.HTTP_409_CONFLICT, f"Student borrowing limit reached ({student.borrow_limit})")
    account = session.exec(select(User).where(
        User.student_id == student.student_number,
        User.role == UserRole.student,
        User.deleted_at.is_(None),
    )).first()
    if account and account.status.value != "active":
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Student library account is blocked")
    borrowing = Borrowing(
        user_id=account.id if account else None,
        student_id=student.student_number,
        book_id=book.id,
        status=BorrowStatus.pending,
        notes=body.notes or f"Requested at the library by {staff.name}; student identity verified.",
    )
    session.add(borrowing)
    session.flush()
    _notify_staff(session, NotificationType.request, "Student borrowing request",
                  f'{student.name} ({student.student_number}) requested "{book.title}"',
                  related_id=borrowing.id)
    _notify(session, account.id if account else None, NotificationType.request,
            "Borrowing request recorded", f'Your request for "{book.title}" is awaiting librarian approval.',
            related_id=borrowing.id)
    session.commit()
    session.refresh(borrowing)
    return _hydrate(session, borrowing)


# ═══════════════════════════════════════════════════════════════
# GET /borrowings/mine — current student's list
# ═══════════════════════════════════════════════════════════════
@router.get("/mine", response_model=list[BorrowingOut])
def my_borrowings(
    session: Annotated[Session, Depends(get_session)],
    user: CurrentUser,
):
    rows = session.exec(
        select(Borrowing)
        .where(Borrowing.student_id == user.student_id)
        .order_by(Borrowing.requested_at.desc())
    ).all()
    return [_hydrate(session, b) for b in rows]


# ═══════════════════════════════════════════════════════════════
# GET /borrowings — staff view (all or filtered by status)
# ═══════════════════════════════════════════════════════════════
@router.get("", response_model=BorrowingListOut)
def list_borrowings(
    session: Annotated[Session, Depends(get_session)],
    _staff: StaffUser,
    status_filter: Optional[str] = Query(default=None, alias="status"),
    user_id: Optional[uuid.UUID] = Query(default=None),
):
    stmt = select(Borrowing)

    if status_filter:
        if status_filter == "overdue":
            stmt = stmt.where(
                Borrowing.status == BorrowStatus.approved,
                Borrowing.due_at < datetime.now(timezone.utc),
            )
        else:
            try:
                st = BorrowStatus(status_filter)
                stmt = stmt.where(Borrowing.status == st)
            except ValueError:
                raise HTTPException(status.HTTP_400_BAD_REQUEST, "Invalid status")

    if user_id:
        stmt = stmt.where(Borrowing.user_id == user_id)

    stmt = stmt.order_by(Borrowing.requested_at.desc())
    rows = session.exec(stmt).all()

    return BorrowingListOut(
        items=[_hydrate(session, b) for b in rows],
        total=len(rows),
    )


# ═══════════════════════════════════════════════════════════════
# POST /borrowings/{id}/approve
# ═══════════════════════════════════════════════════════════════
@router.post("/{borrowing_id}/approve", response_model=BorrowingOut)
def approve(
    borrowing_id: uuid.UUID,
    body: ApproveIn,
    session: Annotated[Session, Depends(get_session)],
    staff: StaffUser,
):
    b = session.exec(
        select(Borrowing).where(Borrowing.id == borrowing_id).with_for_update()
    ).first()
    if not b:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Borrowing not found")
    if b.status != BorrowStatus.pending:
        raise HTTPException(status.HTTP_409_CONFLICT, "Not pending")

    student = session.exec(
        select(Student).where(Student.student_number == b.student_id).with_for_update()
    ).first()
    if not student:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Student record not found")
    _assert_student_eligible(student)
    if b.user_id:
        account = session.get(User, b.user_id)
        if not account or account.status.value != "active" or account.deleted_at is not None:
            raise HTTPException(status.HTTP_409_CONFLICT, "Student login account is not active")
    active_loans = session.exec(select(func.count()).select_from(Borrowing).where(
        Borrowing.student_id == student.student_number,
        Borrowing.status.in_([BorrowStatus.approved, BorrowStatus.overdue]),
    )).one()
    if active_loans >= student.borrow_limit:
        raise HTTPException(status.HTTP_409_CONFLICT, "Student has reached the borrowing limit")
    existing_loan = session.exec(select(Borrowing).where(
        Borrowing.student_id == student.student_number,
        Borrowing.book_id == b.book_id,
        Borrowing.id != b.id,
        Borrowing.status.in_([BorrowStatus.approved, BorrowStatus.overdue]),
    )).first()
    if existing_loan:
        raise HTTPException(status.HTTP_409_CONFLICT, "Student already has this book")

    book = session.exec(
        select(Book).where(Book.id == b.book_id).with_for_update()
    ).first()
    if not book or book.deleted_at is not None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Book not found")
    if book.available_copies <= 0:
        raise HTTPException(status.HTTP_409_CONFLICT, "No copies available")
    if book.pdf_url and b.user_id is None:
        account = session.exec(select(User).where(
            User.student_id == student.student_number,
            User.role == UserRole.student,
            User.status == "active",
            User.deleted_at.is_(None),
        )).first()
        if not account:
            raise HTTPException(
                status.HTTP_409_CONFLICT,
                "Create or link a verified active login account before approving digital access.",
            )
        b.user_id = account.id

    now = datetime.now(timezone.utc)
    b.status      = BorrowStatus.approved
    b.days        = body.days
    b.approved_at = now
    b.approved_by = staff.id
    b.due_at      = now + timedelta(days=body.days)

    book.available_copies -= 1

    _notify(
        session, b.user_id, NotificationType.approved,
        "Book approved",
        f'"{book.title}" is ready — due in {body.days} days',
        related_id=b.id,
    )

    session.add(b)
    session.add(book)
    session.commit()
    session.refresh(b)
    return _hydrate(session, b)


# ═══════════════════════════════════════════════════════════════
# POST /borrowings/{id}/reject
# ═══════════════════════════════════════════════════════════════
@router.post("/{borrowing_id}/reject", response_model=BorrowingOut)
def reject(
    borrowing_id: uuid.UUID,
    session: Annotated[Session, Depends(get_session)],
    staff: StaffUser,
):
    b = session.exec(
        select(Borrowing).where(Borrowing.id == borrowing_id).with_for_update()
    ).first()
    if not b:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Borrowing not found")
    if b.status != BorrowStatus.pending:
        raise HTTPException(status.HTTP_409_CONFLICT, "Not pending")

    book = session.get(Book, b.book_id)

    b.status      = BorrowStatus.rejected
    b.rejected_at = datetime.now(timezone.utc)
    b.rejected_by = staff.id

    _notify(
        session, b.user_id, NotificationType.rejected,
        "Request declined",
        f'Your request for "{book.title if book else "book"}" was declined',
        related_id=b.id,
    )

    session.add(b)
    session.commit()
    session.refresh(b)
    return _hydrate(session, b)


# ═══════════════════════════════════════════════════════════════
# POST /borrowings/{id}/return
# ═══════════════════════════════════════════════════════════════
@router.post("/{borrowing_id}/return", response_model=BorrowingOut)
def mark_returned(
    borrowing_id: uuid.UUID,
    session: Annotated[Session, Depends(get_session)],
    staff: StaffUser,
):
    b = session.exec(
        select(Borrowing).where(Borrowing.id == borrowing_id).with_for_update()
    ).first()
    if not b:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Borrowing not found")
    if b.status not in (BorrowStatus.approved, BorrowStatus.overdue):
        raise HTTPException(status.HTTP_409_CONFLICT, "Not currently out")

    book = session.exec(
        select(Book).where(Book.id == b.book_id).with_for_update()
    ).first()

    b.status      = BorrowStatus.returned
    b.returned_at = datetime.now(timezone.utc)
    b.received_by = staff.id

    if book:
        book.available_copies = min(book.total_copies, book.available_copies + 1)
        session.add(book)

    _notify(
        session, b.user_id, NotificationType.returned,
        "Book returned",
        f'Thanks for returning "{book.title if book else "book"}"',
        related_id=b.id,
    )

    session.add(b)
    session.commit()
    session.refresh(b)
    return _hydrate(session, b)

# ═══════════════════════════════════════════════════════════════
# POST /borrowings/issue — staff issues a book directly at counter
# ═══════════════════════════════════════════════════════════════
@router.post("/issue", response_model=BorrowingOut,
             status_code=status.HTTP_201_CREATED)
def issue_book(
    body: IssueIn,
    session: Annotated[Session, Depends(get_session)],
    staff: StaffUser,
):
    # Resolve the canonical student identity; login accounts are optional.
    student = session.exec(
        select(Student).where(Student.student_number == body.student_number).with_for_update()
    ).first()
    if not student:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Student not found. Register the student first.")
    _assert_student_eligible(student)
    account = session.exec(select(User).where(
        User.student_id == student.student_number,
        User.role == UserRole.student,
        User.deleted_at.is_(None),
    )).first()
    # 2) find book by code
    book = session.exec(
        select(Book).where(
            (Book.book_code == body.book_code) &
            (Book.deleted_at.is_(None))
        ).with_for_update()
    ).first()
    if not book:
        raise HTTPException(status.HTTP_404_NOT_FOUND,
                            "Book not found")

    # 3) availability
    if book.available_copies <= 0:
        raise HTTPException(status.HTTP_409_CONFLICT,
                            "No copies available")

    # 4) student has no active loan for this book
    dup = session.exec(
        select(Borrowing).where(
            Borrowing.student_id == student.student_number,
            Borrowing.book_id == book.id,
            Borrowing.status.in_([BorrowStatus.pending, BorrowStatus.approved, BorrowStatus.overdue]),
        )
    ).first()
    if dup:
        raise HTTPException(status.HTTP_409_CONFLICT,
                            "Student already has this book")

    # 5) borrow limit
    active = session.exec(
        select(func.count()).select_from(Borrowing).where(
            Borrowing.student_id == student.student_number,
            Borrowing.status.in_([BorrowStatus.approved, BorrowStatus.overdue]),
        )
    ).one()
    if active >= student.borrow_limit:
        raise HTTPException(status.HTTP_409_CONFLICT,
                            f"Student at borrow limit ({student.borrow_limit})")

    # 6) create active loan directly
    now = datetime.now(timezone.utc)
    b = Borrowing(
        user_id=account.id if account else None,
        student_id=student.student_number,
        book_id=book.id,
        status=BorrowStatus.approved,
        days=body.days,
        approved_at=now,
        approved_by=staff.id,
        due_at=now + timedelta(days=body.days),
        notes=body.notes,
    )
    book.available_copies -= 1
    session.add(b)
    session.add(book)
    session.flush()

    # 7) notify student
    _notify(
        session, account.id if account else None, NotificationType.approved,
        "Book issued",
        f'"{book.title}" issued to you at the counter — due in {body.days} days',
        related_id=b.id,
    )

    session.commit()
    session.refresh(b)
    return _hydrate(session, b)



# DELETE /borrowings/{id} — staff explicitly removes a closed history record
@router.delete("/{borrowing_id}")
def delete_borrowing(
    borrowing_id: uuid.UUID,
    session: Annotated[Session, Depends(get_session)],
    _staff: StaffUser,
):
    b = session.exec(
        select(Borrowing).where(Borrowing.id == borrowing_id).with_for_update()
    ).first()
    if not b:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Borrowing not found")

    # Never remove an outstanding loan: doing so would hide an unreturned copy
    # and corrupt the live circulation count. Closed and pending records may be
    # deleted only after an explicit staff action in the history screen.
    if b.status in (BorrowStatus.approved, BorrowStatus.overdue):
        raise HTTPException(
            status.HTTP_409_CONFLICT,
            "An active or overdue loan cannot be deleted. Record the book return first.",
        )

    related_notifications = session.exec(
        select(Notification).where(
            Notification.related_id == borrowing_id,
            Notification.related_type == "borrowing",
        )
    ).all()
    for notification in related_notifications:
        session.delete(notification)

    session.delete(b)
    session.commit()
    return {"ok": True}
