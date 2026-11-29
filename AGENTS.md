# Stark Group Vehicle Management System (VMS)

Monorepo for a course project: fleet/vehicle management. Assignment 1 is submitted; Assignment 2 (advanced fleet features, RBAC, driver onboarding) is in progress. Do not change Assignment 1 behaviour except where `docs/api-contract.md` says so.

## Stack
- `backend/`: Java 21, Spring Boot 3.x, Gradle, Spring Data JPA, Bean Validation, Spring Security (JWT bearer tokens, role-based access control). H2 for local dev, PostgreSQL in production (Render). File storage: UploadThing via its REST API, behind a `FileStorage` interface.
- `frontend/`: Flutter Web (Dart). Deployed to Netlify. Uploads files directly to UploadThing using presigned uploads from the backend.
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
5. No mock or hard-coded vehicle, driver, document or maintenance data. All data comes from the database through the API.
6. No secrets in git. Use environment variables (see Environment variables). Commit only `.env.example` with placeholder values; `.env` files are git-ignored.
7. Do not add dependencies without saying why.
8. Do not touch files unrelated to the current task.
9. A task is NOT done until tests were run and results reported honestly (including failures).
10. Prefer simple, readable code over clever code. Explain non-obvious decisions briefly.
11. Never ask me to paste real credentials into chat, and never print secrets, passwords, tokens or storage keys in output or logs.
12. Registration has no email verification: `POST /api/auth/register` creates the account and returns an AuthResponse immediately. Do not add OTP, SMTP or any email-sending code. Driver verification is manual admin approval.
13. Do not guess third-party API details (UploadThing). Read the current official docs and prove the integration with a small spike before building on it. If something cannot be verified, say so.

## Environment variables
- Database/CORS: `DB_URL`, `DB_USER`, `DB_PASSWORD`, `CORS_ALLOWED_ORIGINS`
- Auth: `JWT_SECRET` (at least 32 bytes), `JWT_EXPIRATION_MINUTES` (default 60), `ADMIN_EMAIL`, `ADMIN_PASSWORD` (needed to have any admin; only admins can create vehicles)
- Storage (backend only, never in the frontend): `UPLOADTHING_TOKEN` (from the UploadThing dashboard; add any other variable the official docs require)
- App: `APP_TIMEZONE` (default `Asia/Dhaka`), `DOCUMENT_EXPIRY_WARNING_DAYS` (default 30)

## Backend conventions
- Packages: `controller`, `service`, `repository`, `entity`, `dto`, `exception`, `security`, `storage`.
- Global error handling with `@RestControllerAdvice`, using the error shape in the API contract. The security layer (401 entry point, 403 handler) must use the same shape.
- Status codes: 200 read/update, 201 create, 204 delete, 400 validation, 401 unauthenticated, 403 forbidden, 404 not found, 409 conflict, 429 rate limited, 502 storage failure.
- Lists: every list endpoint is paged with whitelisted sort fields and page size max 100 (the only bounded exception is `GET /api/drivers/verified`, capped at 500). Build search and filters with Spring Data Specifications (or equivalent) so they combine, and avoid N+1 queries (grouped counts, fetch joins or projections).
- Dates are `LocalDate`/`Instant`; "today" and "this month" use `APP_TIMEZONE`. Money is `BigDecimal` (decimal column), never `double`. Computed fields (expiry status, document counts) are never stored.
- Dashboard numbers come from aggregate queries, not from loading and counting lists.
- Business rules live in services (driver assignment, verification lifecycle, status changes, document uniqueness), not controllers, and each rule has a test.
- Maintenance records are a history log: they never change the vehicle's status automatically, and the vehicle's status never blocks adding a record (see `docs/requirements.md`, "How maintenance works").
- Deleting parent records cleans up children (documents, maintenance, driver link, linked user) in one transaction; stored files (documents, profile pictures, driving license documents) are deleted best effort afterwards.

## RBAC and security conventions
- Roles: `ADMIN`, `USER`, `DRIVER`. The permission matrix in `docs/api-contract.md` is the source of truth. Enforce it on the backend (for example `@PreAuthorize` or request matchers, plus service-level ownership checks). Default deny: a new endpoint is ADMIN-only until the contract says otherwise.
- Ownership: a DRIVER can only read their own profile and the vehicle assigned to them (and that vehicle's documents and maintenance). Any other vehicle returns 403 `ACCESS_DENIED`.
- The authentication filter loads the user from the database on every request and takes the role from there (not from the token claim). A deleted or disabled user gets 401.
- Role is never accepted from client input (registration only takes `registerAsDriver`; admins are seeded).
- Every endpoint has role tests: allowed roles succeed, other roles get 403, no token gets 401. Add driver ownership tests (own vehicle vs another).
- Passwords: BCrypt only. Never log, return or store them in plain text.
- JWT: validated on every request; secret only from `JWT_SECRET`; fail startup if it is missing or too short outside `dev`.
- Login errors are generic: no account enumeration, no secret leakage.
- Driver personal data (date of birth, address, license number, driving license document) is returned only to admins and to the driver themselves. The license document fields never appear in vehicle responses (including the driver summary), `GET /api/drivers/verified`, or any response to a USER. Add tests for this.

## File upload conventions (backend)
- All provider access goes through the `FileStorage` interface (presign, delete); the UploadThing implementation reads `UPLOADTHING_TOKEN`. Tests mock `FileStorage`.
- `POST /api/uploads/presign` validates purpose, role, type and size, creates an `upload_tickets` row (single use, 15 minutes, tied to user and purpose), rate limits to 20 per user per hour, and returns the shape in the contract. Purposes: `PROFILE_PICTURE` (JPEG/PNG, 2 MB; ADMIN, DRIVER), `LICENSE_DOCUMENT` (PDF/JPEG/PNG, 5 MB; ADMIN, DRIVER), `VEHICLE_DOCUMENT` (PDF/JPEG/PNG, 5 MB; ADMIN).
- Domain endpoints accept an `uploadId`, never a file URL. The backend takes `fileUrl`, name, size and type from the ticket, marks it used, and stores the URL (and internal file key) in the database. Unknown, expired, used, foreign or wrong-purpose tickets return 400 `UPLOAD_INVALID`.
- Never expose file keys, the token or provider details in API responses, errors or logs. Replacing or deleting a record deletes the old file by key, best effort.

## Frontend conventions
- Folders under `lib/`: `models`, `services` (API client), `providers` (state), `screens`, `widgets`.
- One state-management approach (Riverpod or Provider).
- Every screen handles loading, error, and empty states.
- API base URL comes only from `String.fromEnvironment('API_BASE_URL')`.
- Follow `docs/design-guidelines.md`. Use only tokens from `lib/theme/`; never hard-code colors, font sizes or spacing in widgets.
- Auth: a single auth service/provider owns the token and current user (including role and `driverVerificationStatus`). The API client attaches `Authorization: Bearer`, and on 401 clears the session and redirects to `/login`. Public routes: `/`, `/login`, `/register`.
- Role-based routing (go_router redirects): ADMIN lands on `/dashboard`; USER lands on `/vehicles`; DRIVER lands on `/driver/profile`. Registration with the driver checkbox goes to `/driver/profile`, without it to `/vehicles`. A USER visiting `/dashboard` or `/alerts` is redirected to `/vehicles`. A DRIVER visiting admin routes is redirected to `/driver/profile`. Navigation items and action buttons are shown per role: the dashboard, alerts and drivers pages, and every create, edit, delete or status control, are ADMIN only; USER and the assigned DRIVER can read vehicles, documents and maintenance. This is a convenience; the backend is the authority.
- Driver profile screen: form for all driver data with a required profile picture and a required driving license document (picker, preview or file card, replace), shows the verification status (INCOMPLETE, PENDING, REJECTED with reason, VERIFIED), locks fields (including the license number, expiry and document) while VERIFIED as the contract says, and shows "My vehicle" read-only when assigned.
- Admin driver review: list with search and verification filter (pending first), detail view with all data, the picture and the driving license document (an Open link in a new tab; no in-app PDF preview), Verify and Reject (reason required) actions. Admin create and edit driver forms include the same two uploads.
- Vehicle form (admin): driver dropdown loaded from `GET /api/drivers/verified` with a "None" option; drivers on another vehicle are disabled; show server errors (`DRIVER_ALREADY_ASSIGNED`, etc.) under the field.
- Maintenance UI: history table with summary, filters and paging; Add, Edit and Delete only for ADMIN. After saving a record on a vehicle whose status is still `MAINTENANCE`, offer "Mark vehicle as Active" as a separate explicit action that calls `PATCH /api/vehicles/{id}/status`; saving a record never changes the status by itself. Never compute money with floating point (validate the cost with a 2-decimal pattern before sending).
- Uploads (Flutter Web): pick files with `file_picker` using bytes, check type and size on the client with the same rules as the contract (profile picture JPEG/PNG up to 2 MB; driving license and vehicle documents PDF/JPEG/PNG up to 5 MB), call `POST /api/uploads/presign` with the right purpose (`PROFILE_PICTURE`, `LICENSE_DOCUMENT`, `VEHICLE_DOCUMENT`), then upload `multipart/form-data` to the returned URL using the returned method (currently `PUT`) with the file as the part named `file` (plus any returned `fields` and `headers`). Send the `uploadId` to the domain endpoint only after the storage upload succeeds. Show an uploading state and clear errors. Never put the UploadThing token in the app, and never send the bearer token to the storage URL. Open stored files with `url_launcher` in a new tab.
- Lists use server-side pagination, sorting, filtering and search: send params to the API, never filter or sort a page on the client. Search input is debounced (about 300 ms), and changing a filter resets to page 0. Keep list state (query, filters, page) in the provider so returning from a detail screen keeps it.
- Show expiry status and verification status with the badge mapping in `docs/design-guidelines.md`. Use the status from the API; do not recompute it on the client.
- Deployment: Netlify hosts the Flutter web build. `frontend/web/_redirects` must contain `/*    /index.html   200` so deep links and refreshes work. The backend CORS allow-list must include the exact Netlify origin and allow PATCH.

## Definition of done (per feature)
- [ ] Contract updated
- [ ] Backend implemented + tests passing (including role and ownership tests)
- [ ] Frontend implemented + works against the real backend
- [ ] Manually verified in the browser as each relevant role
- [ ] Committed with a clear message