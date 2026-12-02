# DII Digital Library - Auth Flow

## Student registration
1. Student enters their official student number. The Flutter form automatically looks up a valid 6-12 digit number after a short pause; the button remains available as a manual retry.
2. GET /auth/roster/{student_number} finds the official row in students_roster and returns the registered name, student number, email, department, course, year, photo URL, and whether an account already exists.
3. The student confirms the displayed identity. A photo is shown when photo_url is available; otherwise the UI uses initials.
4. Student creates and confirms a password (minimum 8 characters).
5. POST /auth/signup accepts only student_number and password. The backend looks up the roster again and derives all identity/profile fields from that trusted row. It never trusts a name, course, department, year, or photo sent by the browser.
6. Tokens are issued and the student is taken to the homepage.

Unknown student numbers cannot register. Existing accounts must use Login. If the details are wrong, the student returns to the number step.

## Student roster import
CSV required columns: student_number,name,email. Optional columns: department,course,year,photo_url.
Use docs/students_template.csv as the template. photo_url should be a stable HTTPS URL to the student's approved profile photo. Import/update with:
cd backend && .venv/bin/python scripts/import_roster.py /path/to/students.csv

## Login
POST /auth/login accepts student_number and password. Login checks active status and verifies the password hash.

## Tokens
Access token: JWT HS256, 30 minutes. Refresh token: random URL-safe token stored as SHA-256 hash, 30 days, rotated on refresh. Logout revokes the refresh token.

## Staff registration
Librarian registration remains separate and requires the configured staff invitation code.
