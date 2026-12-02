# DII Digital Library — Release Audit

**Project:** DII Digital Library
**Frontend:** Flutter Web / Android
**Backend:** FastAPI
**Database:** PostgreSQL
**Last audited:** 2026-12-02

## Current implementation

- Student, librarian and administrator role flows.
- JWT authentication with refresh-token rotation.
- Book catalogue, search, category filtering and pagination.
- Borrow requests, approvals, rejection, issue and return workflows.
- Per-copy barcode identifiers and ISBN lookup.
- Saved books, user profiles, messages and AI chat history.
- Database-backed notifications with SSE unread-count updates.
- Administrative reports and user management.
- Responsive phone, tablet and desktop navigation/layouts.

## Work completed in this release audit

- Corrected the duplicate YAML key that prevented Flutter analysis.
- Replaced the default counter-template test with responsive breakpoint tests.
- Added a full notifications page instead of a placeholder route.
- Registered the existing session-clear page and made it clear the in-memory auth state through the normal logout flow.
- Added tablet-specific stacking for the profile cards.
- Added invitation-code protection to librarian self-registration. Configure `LIBRARIAN_SIGNUP_CODE` in the backend environment before staff self-registration can be used.
- Corrected AI conversation history so stored assistant replies are sent to the AI provider with the assistant role.
- Added validation for malformed AI conversation IDs and stopped returning raw upstream error details.
- Added follow-up Alembic migrations for `students_roster`, `saved_books`, `messages`, the book `copy_ids` JSONB column and the borrowing integrity indexes. They are safe for databases where these objects were previously created manually.
- Hardened barcode lookup against SQL injection.
- Added row-level locking and database uniqueness guards around borrow approvals, direct issue and returns to prevent concurrent over-issuing.
- Restricted the authenticated PDF proxy to HTTPS public hosts and bounded its download size.
- Added a backend Dockerfile and a Compose API service with health-checked database startup.
- Added safe CLI bootstrap for the first administrator and CSV import for the student signup roster.
- Updated the web app manifest to use DII branding and allow device rotation.
- Rewrote setup and release documentation. Removed credential examples from this progress log.

## Verification performed

- `flutter analyze`: passed with no issues.
- `flutter test`: passed (3 responsive breakpoint tests).
- Backend `compileall`: passed.
- Backend unit tests: passed (2 password-hashing tests).
- Alembic migration upgrade: passed; metadata comparison is clean.
- Docker Compose configuration validation: passed.
- FastAPI local health check: passed with database reachable.
- Flutter Web release build: passed.
- FastAPI import: passed.
- Librarian signup schema rejects requests without an invitation code.
- Existing local PostgreSQL database is upgraded to migration head `b9d23e45f607`; `alembic check` reports no schema drift.

## Remaining release gates

1. Run the new Alembic migration on a clean PostgreSQL database and verify the full schema from migrations alone.
2. Run role-based end-to-end tests against a disposable database: student signup/login, request, approval, issue/return, notifications, staff/admin permissions and saved books.
3. Test the web app visually at common phone, tablet portrait/landscape and desktop widths.
4. Build and smoke-test a release web bundle and Android APK against the intended production API.
5. Provision the production API and PostgreSQL service. The current Render blueprint only deploys the frontend.
6. Configure production CORS, JWT secret, librarian invitation code, Groq key (optional) and durable upload storage.
7. Configure a private `LIBRARIAN_SIGNUP_CODE` before enabling staff self-registration. The local JWT secret was regenerated in the ignored `backend/.env`; restart any already-running API process to activate it.
8. Rotate any credentials that were ever stored in source-controlled documentation or shared outside the trusted development environment.

## Important environment rules

- Never commit `backend/.env` or production secrets.
- Keep the user's existing uncommitted changes in `backend/app/routers/books.py`; this file was modified before this audit and its changes were preserved.
- Compose database credentials are local-development defaults only.

## Website polish — December 2026

- Added a global selectable text region for browser copy/paste throughout the Flutter web application.
- Added a per-message copy action to Ibro AI chat.
- Created transparent DII Library wordmark and standalone icon assets, with light and dark wordmark variants.
- Replaced branding on splash, login and desktop/tablet sidebar; updated PWA icons and browser favicon.
- Rebuilt the web app against the project API on port 8004 for local/LAN browser testing.


## December 2026 - Student identity-based registration
- Student signup now performs an automatic roster lookup after the student number is entered (with a manual retry button).
- Roster confirmation displays the official name, student number, email, department, course, academic year, and profile photo when one is supplied; initials are used when no photo is available.
- Signup API accepts only student number and password. The backend re-reads the roster and sets the account identity fields from the official record, preventing browser-submitted names/courses/years from overriding roster data.
- Added optional course and photo_url fields to the student roster, user course profile, CSV import script, and roster template. Applied Alembic migration c2e34f56a789.
- Disabled the legacy standalone signup form so all student registrations use the verified roster flow.
- Frontend static analysis passes; responsive widget tests pass 3/3; production web build is being refreshed.


## December 2026 - User-provided Digital Library branding and account directory
- Replaced the previous generated logo with the exact `/home/ibrahim/Desktop/digital_library.png` artwork throughout the Flutter app, login/splash/home/sidebar branding, favicon, and PWA icons. Added white logo backplates where needed for contrast on navy backgrounds.
- Account Directory is now available from staff navigation. It lists registered accounts with name, student number, email, role, and status; librarians get read-only access and admins retain block/unblock controls.
- Verified current database contents: 4 registered accounts (2 students, 2 librarians), no admin-role account. Student roster currently contains 2 records.
- Passwords are stored as one-way hashes and are not retrievable; use a password reset to set a new one.


## December 2026 - Final presentation polish
- Reworked the responsive navigation shell with a draggable resize gutter for both tablet and desktop. Sidebar widths are saved in local preferences and restored across route changes/restarts; compact icon-only mode activates at narrow widths.
- Improved tablet home layout by moving the discovery/search rail below the book feed, preserving readable content width in portrait and landscape layouts.
- Renamed the library AI assistant to NOVA across the navigation, chat screen, and floating assistant entry points.
- Notification bell now opens the full notification centre directly; selecting a notification routes to its associated chat, request, loan/return, or history destination.
- Replaced the external PDF-launch placeholder with the pdfrx embedded reader so books render inside the app with in-app scrolling, zoom, and text selection.
- Flutter static analysis passed with no issues; widget tests passed 3/3; release web build completed successfully. `git diff --check` passed and the local web server returned HTTP 200 for the home page and compiled app bundle.


## December 2026 - PDF reader and book catalog workflow
- Fixed the in-app PDF loading path: the reader now uses the authenticated DII API proxy instead of fetching third-party PDF hosts directly from the browser, avoiding external CORS restrictions.
- Reworked the PDF proxy to stream content, forward HTTP Range requests and return 206 Partial Content responses; increased the supported file limit to 100 MB. Verified the supplied Stuart Russell / Peter Norvig PDF through the proxy with a real 1 KB range request: HTTP 206, application/pdf, valid %PDF signature, and correct Content-Range for the 38,362,011-byte file.
- Added ISBN-10 / ISBN-13 check-digit validation and normalization on create, update and metadata lookup. ISBN remains optional.
- Book registration now distinguishes publisher ISBN, DII library accession code, and per-physical-copy barcode. New books receive a unique DII-YY-XXXXXX code when the librarian leaves it blank; each copy receives a distinct suffix barcode.
- Replaced decorative pseudo-barcodes with real Code 128 symbols. Manage Books now includes a Copy barcodes view showing each physical copy and its circulation status.
- Copy quantity changes now create/remove actual copy records. Reductions are rejected if they would remove copies currently on loan/unavailable. Existing library codes are protected after physical copy barcodes exist.
- Added docs/04_BOOK_CATALOG_AND_BARCODE.md explaining the workflow for librarians and teachers.
- Backend unit tests: 7 passed (including ISBN validation); frontend analysis: no issues found; responsive widget tests: 3 passed; final release web build completed successfully. The supplied 38.36 MB PDF was range-tested through the authenticated proxy and returned HTTP 206 with a valid PDF signature.
