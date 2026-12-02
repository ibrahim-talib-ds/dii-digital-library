import unittest
import uuid
from datetime import datetime, timezone

from app.models.enums import UserRole, UserStatus
from app.schemas.user import UserOut, UserCreateIn
from pydantic import ValidationError


class UserOutputSchemaTests(unittest.TestCase):
    def test_output_accepts_imported_placeholder_email(self):
        user = UserOut(
            id=uuid.uuid4(),
            student_number='990000102',
            email='990000102@demo.dii.invalid',
            name='Roster Student',
            role=UserRole.student,
            status=UserStatus.active,
            borrow_limit=3,
            created_at=datetime.now(timezone.utc),
        )
        self.assertEqual(user.email, '990000102@demo.dii.invalid')

    def test_new_user_creation_still_requires_valid_email(self):
        with self.assertRaises(ValidationError):
            UserCreateIn(
                student_number='990000102',
                email='990000102@demo.dii.invalid',
                name='Roster Student',
                password='temporary123',
                role=UserRole.student,
            )


if __name__ == '__main__':
    unittest.main()
