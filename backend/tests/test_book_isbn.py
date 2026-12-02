import unittest

from app.schemas.book import BookIn, BookUpdateIn
from pydantic import ValidationError


class BookIsbnValidationTests(unittest.TestCase):
    def test_valid_isbn_13_is_normalized(self):
        book = BookIn(title="A", author="B", isbn="978-0-13-604259-4")
        self.assertEqual(book.isbn, "9780136042594")

    def test_valid_isbn_10_is_accepted(self):
        book = BookIn(title="A", author="B", isbn="0-13-604259-7")
        self.assertEqual(book.isbn, "0136042597")

    def test_invalid_check_digit_is_rejected(self):
        with self.assertRaises(ValidationError):
            BookIn(title="A", author="B", isbn="9780136042595")

    def test_isbn_is_optional(self):
        self.assertIsNone(BookIn(title="A", author="B", isbn="").isbn)

    def test_update_also_validates_isbn(self):
        with self.assertRaises(ValidationError):
            BookUpdateIn(isbn="123")


if __name__ == "__main__":
    unittest.main()
