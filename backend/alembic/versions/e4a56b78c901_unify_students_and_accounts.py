"""Create canonical students, preserve loans, and retire the legacy roster.

Revision ID: e4a56b78c901
Revises: d3f45a67b890
"""
from alembic import op, context
import sqlalchemy as sa

revision = "e4a56b78c901"
down_revision = "d3f45a67b890"
branch_labels = None
depends_on = None


def upgrade() -> None:
    bind = op.get_bind()

    # Refuse ambiguous identity merges rather than silently choosing one source.
    conflicts = 0
    if not context.is_offline_mode():
        conflicts = bind.execute(sa.text("""
        SELECT count(*) FROM students_roster s
        JOIN users u ON u.student_number = s.student_number AND u.role = 'student'
        WHERE s.name IS DISTINCT FROM u.name
           OR s.email IS DISTINCT FROM u.email
           OR s.department IS DISTINCT FROM u.department
           OR s.course IS DISTINCT FROM u.course
           OR s.year IS DISTINCT FROM u.year
    """)).scalar_one()
    if conflicts:
        raise RuntimeError(
            f"Student consolidation stopped: {conflicts} roster/account identity conflicts need review."
        )

    op.create_table(
        "students",
        sa.Column("student_number", sa.String(20), primary_key=True),
        sa.Column("name", sa.String(120), nullable=False),
        sa.Column("email", sa.String(120), nullable=True),
        sa.Column("department", sa.String(120), nullable=True),
        sa.Column("course", sa.String(160), nullable=True),
        sa.Column("year", sa.SmallInteger(), nullable=True),
        sa.Column("photo_url", sa.String(500), nullable=True),
        sa.Column("study_status", sa.String(32), nullable=False, server_default="active"),
        sa.Column("borrow_limit", sa.SmallInteger(), nullable=False, server_default="3"),
        sa.Column("enrollment_start", sa.Date(), nullable=True),
        sa.Column("enrollment_end", sa.Date(), nullable=True),
        sa.Column("leave_until", sa.Date(), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.text("now()")),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.text("now()")),
        sa.CheckConstraint(
            "study_status IN ('active', 'short_term', 'temporary_leave', 'left_university', 'graduated', 'suspended')",
            name="ck_students_study_status",
        ),
    )
    op.create_index("ix_students_name", "students", ["name"])
    op.create_index("ix_students_study_status", "students", ["study_status"])

    # Roster details are authoritative where present; account-only students are
    # also copied so no student identity is omitted.
    op.execute("""
        INSERT INTO students (
            student_number, name, email, department, course, year, photo_url,
            study_status, borrow_limit, created_at, updated_at
        )
        SELECT student_number, name, email, department, course, year, photo_url,
               'active', 3, created_at, now()
        FROM students_roster
    """)
    op.execute("""
        INSERT INTO students (
            student_number, name, email, department, course, year, photo_url,
            study_status, borrow_limit, created_at, updated_at
        )
        SELECT u.student_number, u.name, u.email, u.department, u.course, u.year,
               u.avatar_url, 'active', u.borrow_limit, u.created_at, now()
        FROM users u
        WHERE u.role = 'student'
          AND NOT EXISTS (
              SELECT 1 FROM students s WHERE s.student_number = u.student_number
          )
    """)

    op.add_column("users", sa.Column("student_id", sa.String(20), nullable=True))
    op.create_foreign_key(
        "fk_users_student_id_students", "users", "students",
        ["student_id"], ["student_number"], ondelete="RESTRICT",
    )
    op.create_index("ix_users_student_id", "users", ["student_id"], unique=True)
    op.execute("""
        UPDATE users SET student_id = student_number
        WHERE role = 'student'
    """)
    op.execute("""
        UPDATE students s SET borrow_limit = u.borrow_limit
        FROM users u WHERE u.student_id = s.student_number
    """)

    op.add_column("borrowings", sa.Column("student_id", sa.String(20), nullable=True))
    op.create_foreign_key(
        "fk_borrowings_student_id_students", "borrowings", "students",
        ["student_id"], ["student_number"], ondelete="RESTRICT",
    )
    op.execute("""
        UPDATE borrowings b
        SET student_id = u.student_id
        FROM users u
        WHERE b.user_id = u.id AND u.role = 'student'
    """)
    unmapped = 0
    if not context.is_offline_mode():
        unmapped = bind.execute(sa.text(
            "SELECT count(*) FROM borrowings WHERE student_id IS NULL"
        )).scalar_one()
    if unmapped:
        raise RuntimeError(
            f"Student consolidation stopped: {unmapped} borrowing records do not map to a student."
        )
    op.alter_column("borrowings", "student_id", nullable=False)
    op.alter_column("borrowings", "user_id", existing_type=sa.Uuid(), nullable=True)
    op.create_index("ix_borrowings_student_id", "borrowings", ["student_id"])

    # Replace user-keyed active-loan uniqueness with student-keyed uniqueness.
    op.execute("DROP INDEX IF EXISTS uq_borrowings_pending_user_book")
    op.execute("DROP INDEX IF EXISTS uq_borrowings_loan_user_book")
    op.execute("""
        CREATE UNIQUE INDEX uq_borrowings_pending_student_book
        ON borrowings (student_id, book_id) WHERE status = 'pending'
    """)
    op.execute("""
        CREATE UNIQUE INDEX uq_borrowings_loan_student_book
        ON borrowings (student_id, book_id) WHERE status IN ('approved', 'overdue')
    """)

    # Verify exact row preservation before retiring the old source table.
    if not context.is_offline_mode():
        roster_count = bind.execute(sa.text("SELECT count(*) FROM students_roster")).scalar_one()
        students_count = bind.execute(sa.text("SELECT count(*) FROM students")).scalar_one()
        borrowings_count = bind.execute(sa.text("SELECT count(*) FROM borrowings")).scalar_one()
        linked_count = bind.execute(sa.text("SELECT count(*) FROM borrowings WHERE student_id IS NOT NULL")).scalar_one()
        if students_count < roster_count or linked_count != borrowings_count:
            raise RuntimeError("Student consolidation verification failed; legacy roster retained.")

    op.drop_table("students_roster")


def downgrade() -> None:
    bind = op.get_bind()
    accountless = bind.execute(sa.text(
        "SELECT count(*) FROM borrowings WHERE user_id IS NULL"
    )).scalar_one()
    if accountless:
        raise RuntimeError(
            "Cannot downgrade: accountless student loans exist. Export and reconcile them first."
        )

    op.create_table(
        "students_roster",
        sa.Column("student_number", sa.String(20), primary_key=True),
        sa.Column("name", sa.String(120), nullable=False),
        sa.Column("email", sa.String(120), nullable=False, server_default=""),
        sa.Column("department", sa.String(120)),
        sa.Column("course", sa.String(160)),
        sa.Column("year", sa.SmallInteger()),
        sa.Column("photo_url", sa.String(500)),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.text("now()")),
    )
    op.execute("""
        INSERT INTO students_roster (student_number, name, email, department, course, year, photo_url, created_at)
        SELECT student_number, name, COALESCE(email, ''), department, course, year, photo_url, created_at
        FROM students
    """)

    op.execute("DROP INDEX IF EXISTS uq_borrowings_pending_student_book")
    op.execute("DROP INDEX IF EXISTS uq_borrowings_loan_student_book")
    op.drop_index("ix_borrowings_student_id", table_name="borrowings")
    op.drop_constraint("fk_borrowings_student_id_students", "borrowings", type_="foreignkey")
    op.drop_column("borrowings", "student_id")
    op.alter_column("borrowings", "user_id", existing_type=sa.Uuid(), nullable=False)
    op.execute("""
        CREATE UNIQUE INDEX uq_borrowings_pending_user_book
        ON borrowings (user_id, book_id) WHERE status = 'pending'
    """)
    op.execute("""
        CREATE UNIQUE INDEX uq_borrowings_loan_user_book
        ON borrowings (user_id, book_id) WHERE status IN ('approved', 'overdue')
    """)
    op.drop_index("ix_users_student_id", table_name="users")
    op.drop_constraint("fk_users_student_id_students", "users", type_="foreignkey")
    op.drop_column("users", "student_id")
    op.drop_index("ix_students_study_status", table_name="students")
    op.drop_index("ix_students_name", table_name="students")
    op.drop_table("students")
