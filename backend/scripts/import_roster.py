#!/usr/bin/env python3
"""Import or update the student signup allowlist from a CSV file."""
import argparse
import csv
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from sqlmodel import Session

from app.database import engine
from app.models import StudentRoster


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv_file", type=Path)
    args = parser.parse_args()

    if not args.csv_file.is_file():
        raise SystemExit(f"CSV file not found: {args.csv_file}")

    required = {"student_number", "name", "email"}
    created = updated = 0

    with args.csv_file.open(newline="", encoding="utf-8-sig") as source:
        reader = csv.DictReader(source)
        headers = set(reader.fieldnames or [])
        missing = required - headers
        if missing:
            raise SystemExit("Missing CSV columns: " + ", ".join(sorted(missing)))

        with Session(engine) as session:
            for line, row in enumerate(reader, start=2):
                number = (row.get("student_number") or "").strip()
                name = (row.get("name") or "").strip()
                email = (row.get("email") or "").strip().lower()
                if not number or not name or "@" not in email:
                    raise SystemExit(f"Invalid student data on CSV line {line}.")

                year_text = (row.get("year") or "").strip()
                try:
                    year = int(year_text) if year_text else None
                except ValueError:
                    raise SystemExit(f"Invalid year on CSV line {line}.")
                if year is not None and not 1 <= year <= 8:
                    raise SystemExit(f"Year must be between 1 and 8 (line {line}).")

                student = session.get(StudentRoster, number)
                if student is None:
                    student = StudentRoster(student_number=number, name=name, email=email)
                    created += 1
                else:
                    updated += 1

                student.name = name
                student.email = email
                student.department = (row.get("department") or "").strip() or None
                student.course = (row.get("course") or "").strip() or None
                student.photo_url = (row.get("photo_url") or "").strip() or None
                student.year = year
                session.add(student)

            session.commit()

    print(f"Roster import complete: {created} created, {updated} updated.")


if __name__ == "__main__":
    main()
