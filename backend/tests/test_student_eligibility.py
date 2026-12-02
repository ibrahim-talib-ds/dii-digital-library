from datetime import date

import pytest
from fastapi import HTTPException

from app.models.student import Student
from app.routers.borrowings import _assert_student_eligible
from app.schemas.student import StudentCreateIn, StudentUpdateIn


def _student(status: str, start=None, end=None) -> Student:
    return Student(
        student_number="240023015",
        name="Test Student",
        study_status=status,
        enrollment_start=start,
        enrollment_end=end,
    )


def test_active_student_can_borrow():
    _assert_student_eligible(_student("active"))


def test_short_term_student_can_borrow_only_inside_enrolment_period():
    today = date.today()
    _assert_student_eligible(_student("short_term", today, today))
    with pytest.raises(HTTPException) as exc:
        _assert_student_eligible(_student("short_term", date(2020, 1, 1), date(2020, 12, 31)))
    assert exc.value.status_code == 403


@pytest.mark.parametrize("status", ["temporary_leave", "left_university", "graduated", "suspended"])
def test_restricted_study_statuses_block_new_borrowing(status):
    with pytest.raises(HTTPException) as exc:
        _assert_student_eligible(_student(status))
    assert exc.value.status_code == 403


def test_temporary_leave_requires_explicit_exception():
    with pytest.raises(HTTPException):
        _assert_student_eligible(_student("temporary_leave"))
    allowed = _student("temporary_leave")
    allowed.leave_borrowing_allowed = True
    _assert_student_eligible(allowed)


def test_graduated_requires_explicit_alumni_privilege():
    with pytest.raises(HTTPException):
        _assert_student_eligible(_student("graduated"))
    allowed = _student("graduated")
    allowed.alumni_borrowing_allowed = True
    _assert_student_eligible(allowed)


def test_short_term_registration_requires_enrolment_dates():
    with pytest.raises(ValueError):
        StudentCreateIn(student_number="240023015", name="Test Student", study_status="short_term")


def test_student_status_update_rejects_unknown_status():
    with pytest.raises(ValueError):
        StudentUpdateIn(study_status="inactive")


def test_borrowing_output_supports_students_without_login_accounts():
    import uuid
    from datetime import datetime, timezone
    from app.models.enums import BorrowStatus
    from app.schemas.borrowing import BorrowingOut

    borrowing = BorrowingOut(
        id=uuid.uuid4(),
        user_id=None,
        student_id="240023015",
        book_id=uuid.uuid4(),
        status=BorrowStatus.approved,
        days=14,
        requested_at=datetime.now(timezone.utc),
        fine=0,
    )
    assert borrowing.user_id is None
    assert borrowing.student_id == "240023015"
