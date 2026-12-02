#!/usr/bin/env python3
"""Remove explicitly seeded demo students only when no accounts or loans exist."""
from sqlmodel import Session, select
from app.database import engine
from app.models import Student, User, Borrowing

DEMO_NUMBERS = ('990000101', '990000102', '990000103')
with Session(engine) as session:
    accounts = session.exec(select(User).where(User.student_id.in_(DEMO_NUMBERS))).all()
    loans = session.exec(select(Borrowing).where(Borrowing.student_id.in_(DEMO_NUMBERS))).all()
    if accounts or loans:
        raise SystemExit('Refusing to remove demo students while linked accounts or borrowing history exist.')
    removed = 0
    for number in DEMO_NUMBERS:
        row = session.get(Student, number)
        if row is not None and row.name.startswith('DEMO '):
            session.delete(row)
            removed += 1
    session.commit()
    print(f'Removed {removed} demo student records.')
