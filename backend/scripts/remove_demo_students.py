#!/usr/bin/env python3
"""Remove only the three explicitly seeded DII demo student roster records.

Refuses to run if any demo number has a registered user account. Remove those
accounts and their dependent test data through the normal admin workflow first.
"""
from sqlmodel import Session, select
from app.database import engine
from app.models import StudentRoster, User

DEMO_NUMBERS = ('990000101', '990000102', '990000103')

with Session(engine) as session:
    accounts = session.exec(
        select(User).where(User.student_number.in_(DEMO_NUMBERS))
    ).all()
    if accounts:
        raise SystemExit(
            'Refusing to delete demo roster: registered accounts still exist for '
            + ', '.join(user.student_number for user in accounts)
            + '. Remove test accounts and dependent data first.'
        )
    removed = 0
    for number in DEMO_NUMBERS:
        row = session.get(StudentRoster, number)
        if row is not None and row.name.startswith('DEMO '):
            session.delete(row)
            removed += 1
    session.commit()
    print(f'Removed {removed} demo student roster records.')
