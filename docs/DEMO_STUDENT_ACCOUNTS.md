# DII Digital Library demo student records

These are synthetic records for supervised classroom demonstrations only. They
are not official DII student identities and must not be used as real student
accounts. Their `.invalid` email addresses are deliberately non-deliverable.

| Student number | Display name | Department | Year |
|---|---|---|---:|
| `990000101` | DEMO Student One | Computer Science | 2 |
| `990000102` | DEMO Student Two | Data Science | 3 |
| `990000103` | DEMO Student Three | Artificial Intelligence | 2 |

The source file is `backend/scripts/demo_student_roster.csv`.

To restore/import these rows into the configured database:

```bash
cd backend
.venv/bin/python scripts/import_roster.py scripts/demo_student_roster.csv
```

To remove them after the demonstration, first remove any accounts created from
these demo identities and their dependent test data through the normal admin
workflow. Then run:

```bash
cd backend
.venv/bin/python scripts/remove_demo_students.py
```

The removal script is deliberately restricted to the three known demo IDs and
will refuse to delete roster rows while matching user accounts still exist.
