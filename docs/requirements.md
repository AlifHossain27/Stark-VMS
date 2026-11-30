# Requirements: Stark Group VMS

## Scenario
Build a complete full-stack Vehicle Management System for Stark Group, from the first screen to a deployed product.

## Stack
Flutter Web (frontend), Java + Spring Boot (backend), SQL database, REST APIs, GitHub, unit/API/end-to-end testing, Netlify (frontend) and Render (backend) for deployment. Spring Security + JWT for authentication and role-based access control. UploadThing for file storage: Flutter uploads files directly using presigned uploads created by the backend, and the file URL is stored in the database.

## Status
- Assignment 1: **submitted**. Its behaviour keeps working, except that vehicle add/edit/delete are now ADMIN-only (RBAC).
- Assignment 2: **in progress**, deadline 5 Dec 2026.

## Roles and permissions (RBAC)

| Role | Who | Can do |
|---|---|---|
| ADMIN | Seeded from env (`ADMIN_EMAIL`, `ADMIN_PASSWORD`) | Everything: create/update/delete vehicles, documents, maintenance and drivers; verify or reject drivers; dashboard and compliance alerts (documents and driver licenses); see all data |
| USER | Registers without the driver checkbox | Read-only: vehicle list and details, documents, maintenance history. No dashboard, no alerts |
| DRIVER | Registers with the driver checkbox | Manage own driver profile; read-only access to the one vehicle assigned to them (details and documents), add/edit that vehicle's maintenance records, and read compliance alerts for their own license and that vehicle |

The full endpoint-by-role matrix is in `docs/api-contract.md` and is the source of truth. Rules:
- Authorization is enforced on the backend for every endpoint; the UI only reflects it.
- The user's current role is read from the database on each request (a deleted or disabled user gets 401 immediately).
- Resource ownership: a DRIVER can only read the details and documents of the vehicle assigned to them, can add/edit maintenance records for that vehicle, and can only update their own profile.
- Only an admin can change a vehicle (including its driver) and documents. An admin and the assigned driver can add/edit maintenance records; only an admin deletes them. Only an admin verifies drivers.
- Every role and permission has a backend test (allowed and denied cases).

## Registration and onboarding flow
1. Register with full name, email, password and an "I am a driver" checkbox. The account is active immediately and the user is logged in (no email verification).
2. **Checkbox not marked:** role `USER`, redirected to the vehicle list.
3. **Checkbox marked:** role `DRIVER`, redirected to the driver profile page to enter all driver data: full name, phone, date of birth (18+), address, license number, license expiry date, a **profile picture** and a **driving license document** (picture or PDF). Both files are required; every driver has them.
4. Submitting sets the profile to `PENDING`. The driver sees a "waiting for admin verification" state.
5. The admin reviews all the driver's data, including the license document, and verifies it (`VERIFIED`) or rejects it with a reason (`REJECTED`). A rejected driver edits the profile and resubmits.
6. Only `VERIFIED` drivers appear in the admin's driver dropdown when adding or editing a vehicle ("None" is also an option).
7. After login, redirect by role: ADMIN to `/dashboard`; USER to `/vehicles`; DRIVER to `/driver/profile` (which also shows "My vehicle" once assigned and verified).
8. Admins can also create driver profiles directly (no login account, verified immediately, with picture and license document) so the course's driver CRUD is complete.

## Data model

### users
id, full_name, email (unique, lowercase), password_hash (BCrypt), role (ADMIN, USER, DRIVER), enabled, created_at, updated_at.

### drivers
id, user_id (nullable unique FK to users; null for admin-created drivers), full_name, phone, email (nullable), date_of_birth, address, license_number (unique, uppercase), license_expiry_date, profile_picture_url, profile_picture_key (internal), license_document_url, license_document_key (internal), license_document_name, license_document_content_type, verification_status (INCOMPLETE, PENDING, VERIFIED, REJECTED), rejection_reason (nullable), submitted_at, verified_at, verified_by (FK users, nullable), created_at, updated_at. Columns are nullable where an INCOMPLETE profile has no value yet; the service validates completeness on submit.

### vehicles
id, brand, model, vehicle_number (unique, case-insensitive, uppercase), company, vehicle_type (CAR, VAN, TRUCK, BUS, MOTORCYCLE, OTHER), status (ACTIVE, INACTIVE, MAINTENANCE, default ACTIVE), driver_id (nullable FK to drivers, unique: a driver drives at most one vehicle), created_at, updated_at.

### vehicle_documents
id, vehicle_id (FK), document_type (REGISTRATION, TAX_TOKEN, INSURANCE, FITNESS_CERTIFICATE, OTHER), document_number (nullable), issue_date (nullable), expiry_date (nullable only for OTHER), notes (nullable), file_name, file_size, content_type, file_url, file_key (internal), uploaded_by (FK users), created_at, updated_at. At most one document per (vehicle, type) for the four named types; OTHER can repeat.

### maintenance_records
id, vehicle_id (FK), service_date, maintenance_type (ROUTINE_SERVICE, REPAIR, INSPECTION, OIL_CHANGE, TIRE_REPLACEMENT, BATTERY, OTHER), cost (decimal(12,2)), workshop, notes (nullable), created_at, updated_at.

### upload_tickets
id (UUID, the `uploadId`), user_id (FK), purpose (PROFILE_PICTURE, LICENSE_DOCUMENT, VEHICLE_DOCUMENT), file_name, file_size, content_type, file_key, file_url, expires_at, used_at (nullable), created_at.

Add indexes for what is searched and filtered: `vehicles.vehicle_number`, `vehicles.status`, `vehicle_documents.expiry_date`, `maintenance_records(vehicle_id, service_date)`, `drivers.verification_status`.

## File uploads (Flutter uploads, URL stored)
- The UploadThing token lives only in backend environment variables. The Flutter app never contains it.
- Flow: Flutter calls `POST /api/uploads/presign` (name, size, type, purpose) -> uploads the bytes directly to UploadThing as the response describes -> sends the `uploadId` with the profile or document request -> the backend validates the upload ticket (exists, same user, same purpose, not expired, not used), then stores `file_url` (and the internal `file_key`) in the database.
- The client never sends a file URL; the backend takes the URL from the ticket, so users cannot attach arbitrary external links.
- Limits: profile pictures JPEG/PNG up to 2 MB; driving license documents and vehicle documents PDF/JPEG/PNG up to 5 MB. The size is part of the signed upload, so the provider rejects mismatches. Type is checked on the declared content type; the client also checks type and size before uploading.
- Presign is rate limited (20 per user per hour).
- Replacing or deleting a record deletes the old file from UploadThing by key, best effort. Unused tickets can leave orphan files; cleanup is out of scope.
- UploadThing has no Java SDK. The backend calls its REST API. Do not guess endpoints or shapes: read the current docs (https://docs.uploadthing.com/api-reference/openapi-spec, "Uploading Files", "UTApi") and prove with a small spike that (a) the backend can create a presigned upload, (b) a Flutter Web browser upload to it works (including CORS from the Netlify origin), and (c) the backend can delete a file.
- Privacy trade-off (accepted): stored URLs are public. Anyone who has a link can open the file (profile pictures, driving license documents, vehicle documents). Signed, expiring URLs are not used because the URL is stored for later use. The API limits exposure by returning driving license document fields only to admins and to the driver themselves (never in vehicle responses or to USER), but the link itself is not secret. The driving license scan is the most sensitive file; if the provider plan supports private files, serving it through signed URLs is the recommended hardening.
- File access goes through a `FileStorage` interface (presign, delete) so tests can mock it and the provider can be swapped.

## Security requirements
- Passwords hashed with BCrypt; never stored, logged or returned in plain text.
- JWT secret, admin credentials and the storage token come from environment variables, never from git.
- Generic login errors (no account enumeration on login); 401 for unauthenticated, 403 for forbidden.
- Known trade-off: the token is kept in browser storage (localStorage), which is exposed to XSS. Accepted.
- Known trade-off: without email verification, anyone can register with any email and registration reveals whether an email is taken (409). Accepted. Driver verification is manual admin approval, not email verification.
- Sensitive driver data (date of birth, address, license number, license document) is visible only to admins and to the driver themselves.
- Out of scope: email verification, refresh tokens, forgot/reset password, account lockout, social login, UI for changing user roles (new admins are seeded or set in the database).

## Assignment 1: Rebuild the Stark Group VMS (submitted)
Vehicle list, add, edit, delete, duplicate vehicle number validation, Flutter Web + Spring Boot + SQL + REST integration, real database-backed data.

## Assignment 2: Extend the Stark Group VMS with Advanced Fleet Management Features (deadline 5 Dec 2026)

Objective: extend the core VMS into a more realistic fleet-management product by adding ten advanced features and verifying the complete full-stack workflow.

1. **Vehicle Document Upload:** Registration, Tax Token, Insurance, Fitness Certificate and other relevant documents, uploaded from Flutter to UploadThing, URL stored in the database (admin uploads).
2. **Expiry Tracking:** expiry dates; EXPIRED / EXPIRING_SOON / VALID indicators per document and driver license and counts on vehicles; unified alerts list across vehicle documents and driver licenses (admin sees all), with a driver-scoped view for their own license and assigned vehicle.
3. **Vehicle Maintenance Management:** service date, type, cost, workshop/vendor and notes (admin and assigned driver write). See "How maintenance works" below.
4. **Maintenance History:** previous records per vehicle, paged, newest first, with total cost and last service date (admin, user, and the assigned driver can read).
5. **Vehicle Status Management:** ACTIVE, INACTIVE, MAINTENANCE; admin changes status; INACTIVE clears the driver.
6. **Vehicle Search:** primarily by vehicle number, also brand, model and company; case-insensitive; debounced in the UI.
7. **Filtering, Sorting & Pagination:** server-side. Filters: status, type, company, driver assigned, document alert. Page sizes 10, 25, 50.
8. **Driver Management:** drivers self-register and submit a profile with a profile picture and a driving license document; admins list, search, review, verify, reject, create, edit and delete drivers.
9. **Driver-Vehicle Assignment:** the admin picks a verified driver (or None) in the add/edit vehicle form; business rules below.
10. **Dashboard & Summary:** vehicle counts by status, driver counts (including pending verifications), document expiry statistics, maintenance counts and costs (this month, total, last 6 months), recent maintenance, expiring documents. Visible to ADMIN only.

### How maintenance works
Maintenance is the **service history** of a vehicle: a log of work that has already been done. It records what happened; it does not schedule future work.

**Who:** an ADMIN and the DRIVER assigned to the vehicle add and edit records. Only an ADMIN deletes records. USER is read-only; the assigned DRIVER can also read the history and summary.

**A record** has: service date (when the work was done, never in the future), type (routine service, repair, inspection, oil change, tire replacement, battery, other), cost (BDT, 2 decimals, 0 or more), workshop or vendor (required) and notes (optional).

**Typical flow**
1. A vehicle needs service. The admin sets its status to `MAINTENANCE` (vehicle form or the quick status control). The dashboard's "under maintenance" count includes it.
2. The work is done. The admin or the assigned driver opens the vehicle's Maintenance tab and adds a record with the date, type, cost, workshop and notes.
3. After saving, if the vehicle is still `MAINTENANCE`, the UI offers "Mark vehicle as Active" to an admin. This is a separate, explicit action (the normal status change); saving a record never changes the status by itself.
4. The Maintenance tab shows the history newest first, with filters (type, date range) and a summary: number of records, total cost and last service date.
5. The dashboard shows maintenance counts and costs: records this month, cost this month, total cost, the last 6 months and the 5 most recent records.

**Rules**
- Records and status are independent. Records can be added to any vehicle, including `INACTIVE` ones, because history is history.
- An admin can edit a record to fix mistakes, or delete it.
- Deleting a vehicle deletes its records.
- Money is stored as a decimal, never floating point; currency (BDT) is implied.

**Out of scope for maintenance:** scheduled or upcoming service and reminders, mileage-based service intervals, invoice or photo attachments, open/closed work-order states, parts inventory.

### Business rules
- A driver can be assigned to at most one vehicle; a vehicle has at most one driver.
- Only VERIFIED drivers with an unexpired license can be assigned, and not to an INACTIVE vehicle.
- Setting a vehicle INACTIVE, or rejecting a driver, clears the assignment.
- A driver who is assigned cannot be deleted until unassigned. Deleting a driver also deletes their user account.
- A verified driver can edit phone, address, profile picture, license expiry date and license document; only an admin changes the locked identity fields (full name, date of birth and license number). Renewing the license keeps the driver verified.
- Every driver has a profile picture and a driving license document.
- Deleting a vehicle deletes its documents (stored files, best effort) and maintenance records.
- Each vehicle has at most one document per named type; renew by updating with a new file.
- Expiry window: `DOCUMENT_EXPIRY_WARNING_DAYS` (default 30). "Today" uses `APP_TIMEZONE` (default Asia/Dhaka).
- Money is stored as decimal, never floating point; currency (BDT) is implied, not stored.

### Out of scope for Assignment 2
Email/SMS reminders, file version history, virus scanning, bulk upload, image thumbnails or in-app PDF preview (open in a new tab instead), multi-currency, role-management UI, orphan file cleanup, maintenance scheduling and attachments (see above).

## Grading focus (from course description)
Understanding requirements, guiding AI effectively, reviewing generated work, and verifying that the finished solution meets the business need.