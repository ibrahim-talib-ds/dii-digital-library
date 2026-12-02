import unittest

from app.auth.password import hash_password, verify_password


class PasswordHashTests(unittest.TestCase):
    def test_password_hash_verifies_original_password(self):
        hashed = hash_password("correct horse battery staple")
        self.assertNotEqual(hashed, "correct horse battery staple")
        self.assertTrue(verify_password("correct horse battery staple", hashed))

    def test_password_hash_rejects_wrong_password(self):
        hashed = hash_password("correct horse battery staple")
        self.assertFalse(verify_password("incorrect password", hashed))


if __name__ == "__main__":
    unittest.main()
