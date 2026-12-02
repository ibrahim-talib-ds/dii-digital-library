# Database Schema — Current Implementation

**Database:** PostgreSQL 16
**ORM:** SQLModel / SQLAlchemy
**Migrations:** Alembic
**Current migration head:** `b9d23e45f607`

The SQLModel metadata and the upgraded local PostgreSQL database were compared with `alembic check`; no schema drift was detected.

## Tables

| Table | Purpose |
|---|---|
| `users` | Student, librarian and administrator accounts |
| `students_roster` | Approved student records used during student signup |
| `categories` | Book catalogue categories |
| `books` | Book metadata, copy counts and per-copy barcode JSON |
| `borrowings` | Requests, approvals, active loans, returns and fines |
| `saved_books` | User-to-book saved/favourite relationships |
| `messages` | Direct messages and AI conversation messages |
| `notifications` | User notifications and unread state |
| `refresh_tokens` | Hashed, rotating refresh tokens |
| `settings` | Application settings stored as JSONB |
| `audit_log` | Audit events |

## Important relationships and fields

- `users.id` is the UUID identity used by application relationships. `student_number` and `email` are unique.
- `students_roster.student_number` is the primary key. A student account can be created only when a matching roster record exists.
- `books.category_id` references `categories.id`. `books.book_code` is unique. `copy_ids` is JSONB and stores generated copy/barcode identifiers.
- `borrowings.user_id` references `users.id`; `borrowings.book_id` references `books.id`. Staff actions record approver, rejector and receiver IDs.
- `saved_books` has a unique constraint on `(user_id, book_id)`.
- `messages` records sender, recipient, body, related conversation and read state.
- `notifications.user_id` references the owning user. Notification records are not shared across accounts.

## Borrowing integrity

The API locks student, borrowing and book rows during issue, approval and return operations. This prevents concurrent staff actions from over-issuing the same inventory and rechecks a student's borrowing limit at approval time.

Two PostgreSQL partial unique indexes enforce distinct invariants:

```sql
CREATE UNIQUE INDEX uq_borrowings_pending_user_book
ON borrowings (user_id, book_id)
WHERE status = 'pending';

CREATE UNIQUE INDEX uq_borrowings_loan_user_book
ON borrowings (user_id, book_id)
WHERE status IN ('approved', 'overdue');
```

The indexes are separate so an existing pending request can coexist with an already approved loan during data cleanup. The API refuses to approve or directly issue a second active loan for the same student and book.

## Indexes

- Unique user student number and email.
- Unique category slug and book code.
- Borrowing user/book lookup and status filtering.
- Partial unique pending-request and active-loan indexes described above.
- Unique saved-book user/book pair and user lookup.
- Message inbox and sender indexes ordered by newest first.
- Notification user lookup.
- Refresh-token user lookup and unique token hash.

## Migration workflow

For a schema change:

1. Update the SQLModel model.
2. Create a new Alembic revision.
3. Review the generated migration and its downgrade.
4. Apply with `alembic upgrade head`.
5. Verify with `alembic check`.

Never edit an already-applied migration to change an existing deployment. The compatibility migration uses `IF NOT EXISTS` for tables and columns that had previously been created manually.
