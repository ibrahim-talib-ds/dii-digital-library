# DII Digital Library

A responsive digital library and circulation platform for Dushanbe Innovation Institute. The application supports students, librarians and administrators through one Flutter codebase for web and Android.

## Features

### Students
- Sign in using a student number and password.
- Create an account only when their student number is present in the institute roster.
- Search and browse books by title, author, ISBN, book code and category.
- View availability and book details.
- Request physical books, track active loans and review borrowing history.
- Save books, read supported PDFs and receive live notifications.
- Message library staff and use the optional Ibro_Ai assistant.

### Librarians
- Review, approve and reject borrowing requests.
- Issue books to students and record returns.
- Search all-time circulation history by student or book, including on-time and late returns; explicitly delete only records that staff choose to remove.
- Manage book records, copy counts and per-copy barcode identifiers.
- Search student records and manage blocked accounts where permitted.

### Administrators
- Manage users and librarian accounts.
- Block and unblock accounts.
- Review library statistics, all-time circulation history, overdue loans and popular books.

## Technology

| Layer | Technology |
|---|---|
| Frontend | Flutter 3 / Dart |
| State management | Provider / ChangeNotifier |
| Navigation | go_router |
| Backend | FastAPI / Python 3.12 |
| Data layer | SQLModel / SQLAlchemy |
| Database | PostgreSQL |
| Schema migrations | Alembic |
| Authentication | JWT access tokens + rotating refresh tokens |
| Live notifications | Server-Sent Events |
| Optional AI | Groq API |

## Project layout

```text
DII_Library_v2/
├── backend/
│   ├── app/
│   │   ├── auth/
│   │   ├── models/
│   │   ├── routers/
│   │   └── schemas/
│   ├── alembic/
│   ├── Dockerfile
│   └── pyproject.toml
├── frontend/
│   ├── lib/
│   │   ├── core/
│   │   ├── data/
│   │   ├── router/
│   │   ├── state/
│   │   └── ui/
│   └── test/
├── docs/
├── docker-compose.yml
└── README.md
```

## Responsive layout

The interface adapts to the available viewport width:

- **Phone and tablet:** below 1120 px; role-aware bottom navigation, compact top bar and touch-friendly page layouts.
- **Desktop:** 1120 px and wider; full navigation and sidebar, wider content constraints and multi-column layouts.

The web manifest does not lock the device to portrait orientation, so tablets can rotate to landscape. Responsive breakpoint tests cover phone, tablet and desktop widths.

## Quick start with Docker

Requirements: Docker Engine and Docker Compose.

1. Create the local environment file:

   ```bash
   cp backend/.env.example backend/.env
   ```

2. Edit `backend/.env`. Generate a unique signing secret with `python3 -c "import secrets; print(secrets.token_urlsafe(48))"` and paste it into `JWT_SECRET`. Set `LIBRARIAN_SIGNUP_CODE` to a separate private invitation value if librarian self-registration is required. Keep both values private.

3. Start PostgreSQL and the API:

   ```bash
   docker compose up --build -d
   ```

   The API applies Alembic migrations during startup.

4. For a brand-new database, create the first administrator and import the student allowlist:

   ```bash
   docker compose exec backend python scripts/bootstrap_admin.py
   # Prepare a CSV using docs/students_template.csv, then:
   docker compose cp ./students.csv backend:/tmp/students.csv
   docker compose exec backend python scripts/import_roster.py /tmp/students.csv
   ```

   Skip this step if the database already has its administrator and student roster.

5. Start Flutter Web in another terminal:

   ```bash
   cd frontend
   flutter pub get
   flutter run -d web-server --web-hostname 0.0.0.0 --web-port 5050 \
     --dart-define=API_BASE=http://localhost:8002
   ```

6. Open:
   - Frontend: http://localhost:5050
   - API health: http://localhost:8002/health
   - API documentation: http://localhost:8002/docs
   - Adminer: http://localhost:8081

The Compose PostgreSQL credentials are for local development only. Do not expose the database or Adminer publicly.

## Run the backend without Docker

Use an existing PostgreSQL database and configure `backend/.env` with its connection URL.

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
pip install -e .
alembic upgrade head
uvicorn app.main:app --reload --host 0.0.0.0 --port 8002
```

The database URL must use the psycopg driver, for example:

```text
postgresql+psycopg://USER:PASSWORD@HOST:5432/dii_library
```

## Run the frontend

```bash
cd frontend
flutter pub get
flutter run -d web-server --web-port 5050 \
  --dart-define=API_BASE=http://localhost:8002
```

For an Android emulator, use `http://10.0.2.2:8002` as the API base URL. For a physical phone, use the computer's LAN IP address and ensure the API is reachable from the phone.

Build a release APK:

```bash
flutter build apk --release \
  --dart-define=API_BASE=https://YOUR_API_HOST
```

Build the web release:

```bash
flutter build web --release \
  --dart-define=API_BASE=https://YOUR_API_HOST
```

## Website text selection and branding

- All web pages are wrapped in Flutter's `SelectionArea`, so visible text can be highlighted and copied with the browser's normal copy shortcut (`Ctrl+C` / `Cmd+C`).
- AI chat messages also provide a dedicated Copy action.
- The transparent DII Library logo is in `frontend/assets/images/dii_library_logo.png` (dark text) and `dii_library_logo_light.png` (light text for dark backgrounds). SVG source files are alongside them; `dii_library_icon.png` is the standalone book mark.
- Use the PNG variants on light/dark backgrounds without baking a background into the logo artwork.

## Configuration

| Variable | Purpose |
|---|---|
| `DATABASE_URL` | PostgreSQL connection string |
| `JWT_SECRET` | Secret used to sign access tokens |
| `ACCESS_TOKEN_EXPIRE_MINUTES` | Access-token lifetime (default 30) |
| `REFRESH_TOKEN_EXPIRE_DAYS` | Refresh-token lifetime (default 30) |
| `CORS_ORIGINS` | Comma-separated allowed frontend origins |
| `UPLOAD_DIR` | Local upload directory |
| `GROQ_API_KEY` | Optional AI and book-description generation |
| `LIBRARIAN_SIGNUP_CODE` | Private invitation code required for librarian self-registration |

If `LIBRARIAN_SIGNUP_CODE` is empty, public librarian registration is disabled. An administrator must configure the code and distribute it only to approved staff.

## Quality checks

Run these before submitting or releasing:

```bash
cd frontend
flutter analyze
flutter test
```

Backend syntax and import checks:

```bash
cd backend
python -m compileall -q app alembic tests scripts
python -m pip install pytest
python -m pytest -q tests
alembic check
python -c "from app.main import app; print(len(app.routes), 'routes loaded')"
```

The Flutter suite currently tests the three responsive breakpoints. A comprehensive automated backend integration suite and full role-based end-to-end test suite are still release tasks.

## Deployment notes

- `render.yaml` currently defines the static Flutter frontend only. Deploy the FastAPI service and PostgreSQL database separately, then set the Flutter build's `API_BASE` to the deployed API URL.
- Set production secrets through the hosting provider's secret manager; never commit `backend/.env`.
- Configure `CORS_ORIGINS` to the exact production frontend origin.
- Use HTTPS for both frontend and API.
- Configure durable object storage for user uploads before relying on local disk in a multi-instance production deployment.
- Run `alembic upgrade head` as part of the backend release process.

## Security notes

- Student registration is restricted to pre-registered roster entries.
- Librarian self-registration requires a server-side invitation code.
- Passwords are hashed; refresh tokens are stored as hashes and rotated.
- Role checks are enforced by backend dependencies, not only by frontend navigation.
- The barcode lookup uses a bound SQL parameter. The PDF proxy requires authentication, accepts HTTPS only, rejects private-network hosts and caps the response size.
- Do not use the sample Compose database credentials outside local development.
