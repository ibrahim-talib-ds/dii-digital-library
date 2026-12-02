# DII Digital Library — Project Plan

**Release:** v2
**Audit date:** 2026-12-02
**Purpose:** Deliver a secure, responsive digital library for Dushanbe Innovation Institute.

## Product roles

- **Student:** discover books, request physical loans, track due dates and history, save titles, read supported PDFs and communicate with staff.
- **Librarian:** manage inventory and individual copies, review requests, issue and receive books, and support students.
- **Administrator:** manage users and staff, enforce account status and review library reports.

## Architecture

```text
Flutter Web / Android
        |
        | HTTPS + JSON / SSE
        v
FastAPI application
        |
        | SQLModel / SQLAlchemy
        v
PostgreSQL
```

The Flutter client owns presentation, navigation and local UI state. Authorization and role enforcement are implemented in FastAPI. PostgreSQL is the source of truth. Alembic owns schema evolution.

## Technology

- Flutter / Dart, Provider, go_router
- FastAPI / Python 3.12, SQLModel, Pydantic
- PostgreSQL, Alembic
- JWT access tokens and rotating refresh tokens
- Server-Sent Events for notification counts
- Optional Groq API integration for Ibro_Ai

## Responsive design contract

| Viewport | Navigation | Layout |
|---|---|---|
| Phone, below 600 px | Bottom navigation | Compact spacing, phone-oriented cards and grids |
| Tablet, 600–1023 px | Compact side navigation | Tablet-aware columns and constrained content |
| Desktop, 1024 px and wider | Full side navigation | Wider content area and multi-column layouts |

All primary screens must remain usable in portrait and landscape. Avoid horizontal overflow, clipped controls and interactions that depend only on hover.

## Implemented domains

- Authentication and student roster onboarding
- Book catalogue, search, categories, ISBN lookup and barcode/copy metadata
- Saved books and book reader
- Borrowing requests, approvals, issuance, returns and history
- User profiles, staff and administrator management
- Messages, notifications and SSE updates
- Reports and optional AI assistant

## Release engineering

- `backend/.env.example` documents required environment variables.
- `backend/Dockerfile` builds the API container.
- `docker-compose.yml` starts PostgreSQL, the API and Adminer for local development.
- Alembic migrations define the database schema.
- Flutter analysis and widget tests are run before release.

## Remaining work before production

1. Validate a clean database using migrations only.
2. Complete API integration and role-based end-to-end tests.
3. Perform visual checks at phone, tablet portrait/landscape and desktop sizes.
4. Build and smoke-test release web and Android artifacts.
5. Provision production PostgreSQL and the FastAPI service; the current Render blueprint contains only the static frontend.
6. Configure production CORS, HTTPS, JWT secret, staff invitation code, optional AI key and persistent upload storage.
7. Rotate any credentials that were previously placed in tracked documentation.

## Security baseline

- Never commit `backend/.env` or real credentials.
- Student signup requires a pre-registered roster entry.
- Librarian self-registration requires a private invitation code.
- Backend dependencies enforce roles independently of frontend visibility.
- Barcode queries use bound parameters.
- The PDF proxy requires authentication and rejects private-network destinations.
- Local Compose database credentials are development-only.
