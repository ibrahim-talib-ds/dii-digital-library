from types import SimpleNamespace
import uuid

import pytest
from fastapi import HTTPException

from app.models.enums import BorrowStatus
from app.routers.borrowings import delete_borrowing


class _Result:
    def __init__(self, value):
        self.value = value

    def first(self):
        return self.value

    def all(self):
        return self.value


class _Session:
    def __init__(self, borrowing, notifications=None):
        self.results = [_Result(borrowing), _Result(notifications or [])]
        self.deleted = []
        self.committed = False

    def exec(self, _statement):
        return self.results.pop(0)

    def delete(self, item):
        self.deleted.append(item)

    def commit(self):
        self.committed = True


def test_active_loan_cannot_be_deleted_from_history():
    borrowing = SimpleNamespace(status=BorrowStatus.approved)
    session = _Session(borrowing)

    with pytest.raises(HTTPException) as exc:
        delete_borrowing(uuid.uuid4(), session, SimpleNamespace())

    assert exc.value.status_code == 409
    assert session.deleted == []
    assert not session.committed


def test_returned_history_record_can_be_explicitly_deleted():
    borrowing = SimpleNamespace(status=BorrowStatus.returned)
    notification = SimpleNamespace()
    session = _Session(borrowing, [notification])

    result = delete_borrowing(uuid.uuid4(), session, SimpleNamespace())

    assert result == {"ok": True}
    assert session.deleted == [notification, borrowing]
    assert session.committed


def test_missing_history_record_returns_404():
    session = _Session(None)

    with pytest.raises(HTTPException) as exc:
        delete_borrowing(uuid.uuid4(), session, SimpleNamespace())

    assert exc.value.status_code == 404
    assert not session.committed
