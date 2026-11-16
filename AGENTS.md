# Stark Group Vehicle Management System (VMS)

Monorepo for a course project: fleet/vehicle management.

## Stack
- `backend/`: Java 21, Spring Boot 3.x, Gradle, Spring Data JPA, Bean Validation, Spring Security (JWT bearer tokens). H2 for local dev, PostgreSQL in production (Render).
- `frontend/`: Flutter Web (Dart). Deployed to Netlify.
- Communication: REST/JSON. The contract lives in `docs/api-contract.md` and is the single source of truth.

## Commands
- Backend run: `cd backend && ./gradlew bootRun` (port 8080). Local dev: set `SPRING_PROFILES_ACTIVE=dev`.
- Backend test: `cd backend && ./gradlew test`
- Frontend run: `cd frontend && flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8080`
- Frontend test: `cd frontend && flutter test`
- Frontend build: `cd frontend && flutter build web --dart-define=API_BASE_URL=<url>`

## Working rules
1. Read `docs/requirements.md`, `docs/api-contract.md` and (for UI work) `docs/design-guidelines.md` before changing code.
2. Work in small vertical slices (one feature, backend -> frontend). Do not build the whole app at once.
3. If an endpoint changes, update `docs/api-contract.md` FIRST, then the backend, then the frontend.
4. Never return JPA entities from controllers. Use request/response DTOs.
5. No mock or hard-coded vehicle data. All data comes from the database through the API.
6. No secrets in git. Use environment variables (see Environment variables). Commit only `.env.example` with placeholder values; `.env` files are git-ignored.
7. Do not add dependencies without saying why.
8. Do not touch files unrelated to the current task.
9. A task is NOT done until tests were run and results reported honestly (including failures).
10. Prefer simple, readable code over clever code. Explain non-obvious decisions briefly.
11. Never ask me to paste real credentials into chat, and never print secrets, passwords or tokens in output or logs.
12. Registration has no email verification: `POST /api/auth/register` creates a USER and returns an AuthResponse immediately. Do not add OTP, SMTP or any email-sending code.

## Environment variables
- Database/CORS: `DB_URL`, `DB_USER`, `DB_PASSWORD`, `CORS_ALLOWED_ORIGINS`
- Auth: `JWT_SECRET` (at least 32 bytes), `JWT_EXPIRATION_MINUTES` (default 60), `ADMIN_EMAIL`, `ADMIN_PASSWORD` (optional, seeds the first admin)

## Backend conventions
- Packages: `controller`, `service`, `repository`, `entity`, `dto`, `exception`, `security`.
- Global error handling with `@RestControllerAdvice`, using the error shape in the API contract. The security layer (401 entry point, 403 handler) must use the same shape.
- Status codes: 200 read/update, 201 create, 204 delete, 400 validation, 401 unauthenticated, 403 forbidden, 404 not found, 409 conflict (duplicate).

## Security conventions
- Passwords: BCrypt only. Never log, return or store them in plain text.
- JWT: validated on every request; secret only from `JWT_SECRET`; fail startup if it is missing or too short outside `dev`.
- Authorization is enforced on the backend (roles via method or request security); hiding UI is only a convenience.
- Login errors are generic: no account enumeration, no secret leakage.

## Frontend conventions
- Folders under `lib/`: `models`, `services` (API client), `providers` (state), `screens`, `widgets`.
- One state-management approach (Riverpod or Provider).
- Every screen handles loading, error, and empty states.
- API base URL comes only from `String.fromEnvironment('API_BASE_URL')`.
- Follow `docs/design-guidelines.md`. Use only tokens from `lib/theme/`; never hard-code colors, font sizes or spacing in widgets.
- Auth: a single auth service/provider owns the token and current user. The API client attaches `Authorization: Bearer`, and on 401 clears the session and redirects to `/login`. Public routes: `/`, `/login`, `/register`. All others require login. Role-based UI (e.g. delete only for ADMIN) is a convenience; the backend is the authority.

## Definition of done (per feature)
- [ ] Contract updated
- [ ] Backend implemented + tests passing
- [ ] Frontend implemented + works against the real backend
- [ ] Manually verified in the browser
- [ ] Committed with a clear message