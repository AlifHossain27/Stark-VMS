# API Contract

Base path: `/api`. All bodies are JSON (`Content-Type: application/json`).
JSON fields are camelCase; database columns are snake_case. Dates are ISO-8601 (`2026-12-01`), timestamps are ISO-8601 UTC.

## Authentication and RBAC

Protected endpoints require `Authorization: Bearer <accessToken>`.

**Public endpoints:** `POST /api/auth/register`, `POST /api/auth/login`, and the health endpoint. Everything else requires a valid token.

### Roles
- `ADMIN`: full access. Only admins create, update or delete vehicles, documents and drivers, delete maintenance records, and verify drivers.
- `USER`: read-only on vehicles, documents and maintenance; no dashboard or alerts.
- `DRIVER`: manages their own driver profile; read-only access to the one vehicle assigned to them (its details and documents), can add and edit maintenance records for that vehicle, and has read-only compliance alerts for their own license and that vehicle's documents.

### Permission matrix
"assigned" means the vehicle currently assigned to the calling driver; any other vehicle returns 403 `ACCESS_DENIED`.

| Endpoint | ADMIN | USER | DRIVER |
|---|---|---|---|
| `GET /api/auth/me` | yes | yes | yes |
| `GET /api/vehicles` (list) | yes | yes | no |
| `GET /api/vehicles/{id}` | yes | yes | assigned only |
| `POST`, `PUT`, `PATCH .../status`, `DELETE` on `/api/vehicles` | yes | no | no |
| `GET /api/vehicles/{id}/documents`, `.../documents/{docId}` | yes | yes | assigned only |
| `POST`, `PUT`, `DELETE` on `/api/vehicles/{id}/documents` | yes | no | no |
| `GET /api/vehicles/{id}/maintenance` (list, one, summary) | yes | yes | assigned only |
| `POST`, `PUT` on `/api/vehicles/{id}/maintenance` | yes | no | assigned only |
| `DELETE` on `/api/vehicles/{id}/maintenance` | yes | no | no |
| `GET /api/documents/alerts` | yes | no | no |
| `GET /api/alerts`, `GET /api/alerts/counts` | yes | no | own license + assigned vehicle only |
| `GET /api/dashboard/summary` | yes | no | no |
| `GET /api/drivers/me`, `PUT /api/drivers/me` | no | no | yes |
| `GET /api/drivers`, `GET /api/drivers/{id}`, `GET /api/drivers/verified` | yes | no | no |
| `POST`, `PUT`, `DELETE` on `/api/drivers`, `POST .../verify`, `POST .../reject` | yes | no | no |
| `POST /api/uploads/presign` | any purpose | no | `PROFILE_PICTURE` and `LICENSE_DOCUMENT` only |

Rules:
- Missing, invalid or expired token: **401**. Valid token but not allowed (role or ownership): **403** `ACCESS_DENIED`. Both use the standard error shape below (never Spring's default HTML or empty body).
- Authorization is enforced on the backend for every endpoint. The role used for a request is read from the database on each request (not trusted from the token), and a user who no longer exists or is disabled gets 401.

### JWT
- Algorithm HS256, secret from env `JWT_SECRET` (at least 32 bytes).
- Claims: `sub` (user id), `email`, `role`, `iss` = `stark-vms`, `iat`, `exp`.
- Lifetime from env `JWT_EXPIRATION_MINUTES` (default 60). No refresh tokens.

### User object

| Field | Type | Notes |
|---|---|---|
| `id` | number | read-only |
| `fullName` | string | |
| `email` | string | lowercase |
| `role` | string | `ADMIN`, `USER` or `DRIVER` |
| `driverVerificationStatus` | string or null | `null` unless role is `DRIVER`; otherwise `INCOMPLETE`, `PENDING`, `VERIFIED` or `REJECTED` |
| `createdAt` | string (ISO-8601) | |

### AuthResponse
```json
{
  "accessToken": "eyJhbGciOi...",
  "tokenType": "Bearer",
  "expiresIn": 3600,
  "user": {
    "id": 1,
    "fullName": "Tony Stark",
    "email": "tony@stark.com",
    "role": "DRIVER",
    "driverVerificationStatus": "INCOMPLETE",
    "createdAt": "2026-11-16T12:00:00Z"
  }
}
```

### POST /api/auth/register
Creates an account and logs the user in immediately.
```json
{ "fullName": "Tony Stark", "email": "tony@stark.com", "password": "Passw0rdX", "registerAsDriver": true }
```
Rules: `fullName` required 2-100 chars; `email` required, valid, max 150, trimmed and lowercased; `password` required 8-72 chars with at least one letter and one digit; `registerAsDriver` optional boolean, default `false`.
- `registerAsDriver = false`: role is `USER`.
- `registerAsDriver = true`: role is `DRIVER`, and an empty driver profile is created in the same transaction with `verificationStatus = INCOMPLETE`, `fullName` and `email` copied from the account.
- Admins are never created here (seeded only).
- **201** `AuthResponse`, **400** validation error, **409** `EMAIL_ALREADY_REGISTERED`

### POST /api/auth/login
```json
{ "email": "tony@stark.com", "password": "Passw0rdX" }
```
- **200** `AuthResponse`
- **401** `INVALID_CREDENTIALS` (same message for unknown email and wrong password)

### GET /api/auth/me
- **200** User object, **401**

### Seeded admin
On startup, if env `ADMIN_EMAIL` and `ADMIN_PASSWORD` are set and no user with that email exists, create an ADMIN user. Without a seeded admin nobody can create vehicles.

## Common conventions

### Pagination and sorting (all endpoints marked "paged")
Query params: `page` (0-based, default 0), `size` (default 10, min 1, max 100), `sort` (`field,direction`, e.g. `createdAt,desc`).
Invalid `page`, `size`, or an unknown/non-whitelisted `sort` field returns **400** (`INVALID_PAGE_PARAMS` or `INVALID_SORT`).

Paged response:
```json
{
  "content": [ ],
  "page": 0,
  "size": 10,
  "totalElements": 42,
  "totalPages": 5,
  "first": true,
  "last": false
}
```

### Expiry status (documents and driver licenses)
Computed on the server using the timezone from env `APP_TIMEZONE` (default `Asia/Dhaka`) and the window from env `DOCUMENT_EXPIRY_WARNING_DAYS` (default 30). Never stored.

| Value | Rule |
|---|---|
| `EXPIRED` | `expiryDate` is before today |
| `EXPIRING_SOON` | `expiryDate` is today or within the next N days |
| `VALID` | `expiryDate` is later than today + N days |
| `NO_EXPIRY` | `expiryDate` is null (only for document type `OTHER`) |

### Search
`q` is trimmed and matched case-insensitively as a substring against the fields listed for each endpoint. Empty `q` means no search.

## File uploads (Flutter uploads, backend stores the URL)

Flutter uploads the file directly to UploadThing using a presigned upload created by the backend. The UploadThing token never leaves the backend. The database stores the resulting file URL (and the provider file key, which is internal and never returned by the API, so the backend can delete files later). Stored URLs are public (`public-read`): anyone who has a link can open the file.

Flow:
1. `POST /api/uploads/presign` with the file's name, size, type and purpose.
2. Flutter uploads the bytes as described in the response (see below).
3. Flutter calls the domain endpoint (driver profile, vehicle document) with the `uploadId`. The backend looks up the upload, checks it, and stores `fileUrl` in the database.

### POST /api/uploads/presign
```json
{
  "purpose": "PROFILE_PICTURE",
  "fileName": "me.jpg",
  "fileSize": 245000,
  "contentType": "image/jpeg"
}
```
Rules per `purpose`:

| Purpose | Allowed types | Max size | Who |
|---|---|---|---|
| `PROFILE_PICTURE` | `image/jpeg`, `image/png` | 2 MB | ADMIN, DRIVER |
| `LICENSE_DOCUMENT` | `application/pdf`, `image/jpeg`, `image/png` | 5 MB | ADMIN, DRIVER |
| `VEHICLE_DOCUMENT` | `application/pdf`, `image/jpeg`, `image/png` | 5 MB | ADMIN |

- **200**
```json
{
  "uploadId": "7b1c2f0e-6a3e-4c53-9a0c-2f6f0f9f4d11",
  "uploadUrl": "https://...",
  "method": "PUT",
  "headers": { },
  "fields": null,
  "fileUrl": "https://...",
  "expiresAt": "2026-11-17T08:30:00Z"
}
```
How the client uploads: send `multipart/form-data` to `uploadUrl` using the returned `method` (currently `PUT`), with any `fields` entries first and the file as the last part named `file`. Include the returned `headers`. Do not send the bearer token to this external URL. This matches UploadThing v7's documented browser upload (`PUT` with `FormData` containing `file`); the backend maps UploadThing's response into this shape.
- `uploadId` is single-use, tied to the user and purpose, and valid for 15 minutes.
- **400** invalid purpose, size or type, **401**, **403** role not allowed for this purpose
- **429** `UPLOAD_LIMIT` (more than 20 presign requests per user per hour)
- **502** `STORAGE_ERROR` (provider failed)

Any endpoint that accepts an `uploadId` returns **400** `UPLOAD_INVALID` if it is unknown, expired, already used, created by another user, or for a different purpose.

## Vehicles

### Vehicle object

| JSON field | DB column | Type | Rules |
|---|---|---|---|
| `id` | `id` | number | read-only |
| `brand` | `brand` | string | required, max 50 |
| `model` | `model` | string | required, max 50 |
| `vehicleNumber` | `vehicle_number` | string | required, 3-30 chars, trimmed, stored UPPERCASE, **unique** (case-insensitive) |
| `company` | `company` | string | required, max 100 |
| `vehicleType` | `vehicle_type` | string (enum) | required: `CAR`, `VAN`, `TRUCK`, `BUS`, `MOTORCYCLE`, `OTHER` |
| `status` | `status` | string (enum) | `ACTIVE`, `INACTIVE`, `MAINTENANCE`; defaults to `ACTIVE` on create |
| `driverId` | `driver_id` | number or null | **request only**; id of a VERIFIED driver, or `null` for none |
| `driver` | | object or null | **response only**: see [Vehicle driver summary](#vehicle-driver-summary) |
| `expiredDocumentCount` | | number | response only, computed |
| `expiringSoonDocumentCount` | | number | response only, computed |
| `createdAt` / `updatedAt` | | string | read-only |

Counts must be computed without one query per vehicle (no N+1).

### GET /api/vehicles (paged) — ADMIN, USER
Query params (all optional): `q` (matches `vehicleNumber`, `brand`, `model`, `company`), `status`, `vehicleType`, `company` (exact, case-insensitive), `driverAssigned` (`true`/`false`), `documentAlert` (`EXPIRED` or `EXPIRING_SOON`: vehicles with at least one document in that state), `page`, `size`, `sort`.
Sortable: `vehicleNumber`, `brand`, `model`, `company`, `vehicleType`, `status`, `createdAt`. Default `createdAt,desc`. Filters combine with AND.
- **200** paged vehicle objects
```json
{
  "content": [
    {
      "id": 1,
      "brand": "Toyota",
      "model": "Hiace",
      "vehicleNumber": "DHAKA-METRO-GA-11-2233",
      "company": "Stark Logistics",
      "vehicleType": "VAN",
      "status": "ACTIVE",
      "driver": {
        "id": 3,
        "fullName": "Rahim Uddin",
        "phone": "+8801700000000",
        "email": "rahim@example.com",
        "profilePictureUrl": "https://...",
        "licenseExpiryDate": "2027-05-20",
        "licenseExpiryStatus": "VALID",
        "verificationStatus": "VERIFIED"
      },
      "expiredDocumentCount": 0,
      "expiringSoonDocumentCount": 1,
      "createdAt": "2026-11-09T12:00:00Z",
      "updatedAt": "2026-11-09T12:00:00Z"
    }
  ],
  "page": 0, "size": 10, "totalElements": 1, "totalPages": 1, "first": true, "last": true
}
```
- **400**, **401**, **403** (DRIVER)

### Vehicle driver summary

When a vehicle has an assigned driver, the `driver` object in every vehicle response contains:

| JSON field | Type | Rules |
|---|---|---|
| `id` | number | read-only |
| `fullName` | string | required |
| `phone` | string or null | |
| `email` | string or null | |
| `profilePictureUrl` | string or null | read-only |
| `licenseExpiryDate` | date or null | read-only, copied from the driver profile |
| `licenseExpiryStatus` | string | read-only: `VALID`, `EXPIRING_SOON`, `EXPIRED`, `NO_EXPIRY` |
| `verificationStatus` | string | read-only: `INCOMPLETE`, `PENDING`, `VERIFIED`, `REJECTED` |

`licenseNumber`, `dateOfBirth` and `address` are included only for an ADMIN or for the DRIVER assigned to that vehicle. For other callers they are omitted. The license document fields (`licenseDocumentUrl`, `licenseDocumentFileName`, `licenseDocumentContentType`) are **never** included in the vehicle driver summary for anyone. The vehicle details UI must not recompute `licenseExpiryStatus`; it uses the value from the API.

### GET /api/vehicles/{id} — ADMIN, USER, DRIVER (assigned only)
- **200** vehicle object (with the same driver summary as above), **401**, **403**, **404**

### POST /api/vehicles — ADMIN
```json
{
  "brand": "Toyota",
  "model": "Hiace",
  "vehicleNumber": "dhaka-metro-ga-11-2233",
  "company": "Stark Logistics",
  "vehicleType": "VAN",
  "status": "ACTIVE",
  "driverId": 3
}
```
`driverId` is optional (omitted or `null` = no driver). The admin form offers a dropdown of verified drivers (see `GET /api/drivers/verified`) plus "None".
- **201** vehicle object (with `Location: /api/vehicles/{id}`)
- **400** validation error (including unknown enum values, or `driverId` that does not exist: `fieldErrors.driverId`)
- **401**, **403**
- **409** duplicate vehicle number, or an assignment rule (see below)

### PUT /api/vehicles/{id} — ADMIN
Full update, same body as POST. `driverId` set to a driver assigns or changes the driver; `null` removes the driver.
- **200**, **400**, **401**, **403**, **404**
- **409** vehicle number used by a *different* vehicle, or an assignment rule

Assignment rules (409 codes):
- `DRIVER_NOT_VERIFIED`: the driver's `verificationStatus` is not `VERIFIED`.
- `DRIVER_LICENSE_EXPIRED`: the driver's license is expired.
- `DRIVER_ALREADY_ASSIGNED`: the driver is on a *different* vehicle (put that vehicle's number in `message`). Keeping the vehicle's own current driver is fine.
- `VEHICLE_INACTIVE`: the vehicle's status is `INACTIVE` and a `driverId` was sent.
Changing a vehicle's status to `INACTIVE` clears its driver.

### PATCH /api/vehicles/{id}/status — ADMIN
```json
{ "status": "MAINTENANCE" }
```
- **200** vehicle object (same value is a no-op 200), **400**, **401**, **403**, **404**
- `INACTIVE` clears the driver.

### DELETE /api/vehicles/{id} — ADMIN
Also deletes the vehicle's documents (stored files best effort) and maintenance records, and frees its driver.
- **204**, **401**, **403**, **404**

## Drivers

A driver is a profile, normally linked to a user account with role `DRIVER` (self-registered). Admins can also create driver profiles directly; those have no login account and are verified immediately.

### Verification lifecycle
`INCOMPLETE` (registered as driver, profile not submitted) → driver submits → `PENDING` → admin verifies → `VERIFIED`, or admin rejects → `REJECTED` (with a reason) → driver edits and resubmits → `PENDING`.
- A driver may edit all fields while `INCOMPLETE`, `PENDING` or `REJECTED`. Saving sets `PENDING`, sets `submittedAt`, and clears `rejectionReason`.
- While `VERIFIED`, a driver may change `phone`, `address`, the profile picture, `licenseExpiryDate` and `licenseDocumentUploadId` (including the license document). These updates keep the driver `VERIFIED`; they do not restart verification. Attempting to change `fullName`, `dateOfBirth` or `licenseNumber` returns 409 `PROFILE_LOCKED`. Only an admin can change those locked identity fields.
- Only `VERIFIED` drivers can be assigned to vehicles. Rejecting a `VERIFIED` driver unassigns them.

### Driver object

| JSON field | DB column | Type | Rules |
|---|---|---|---|
| `id` | `id` | number | read-only |
| `userId` | `user_id` | number or null | read-only; null for admin-created drivers |
| `fullName` | `full_name` | string | required, 2-100 |
| `phone` | `phone` | string | required, 7-20 chars, digits and `+ - ( )` and spaces only |
| `email` | `email` | string or null | copied from the account for self-registered drivers (read-only for them); optional for admin-created drivers |
| `dateOfBirth` | `date_of_birth` | date | required, driver must be at least 18 |
| `address` | `address` | string | required, max 255 |
| `licenseNumber` | `license_number` | string | required, max 50, trimmed, stored UPPERCASE, **unique** (case-insensitive) |
| `licenseExpiryDate` | `license_expiry_date` | date | required |
| `licenseExpiryStatus` | | string | read-only, computed |
| `licenseDocumentUrl` | `license_document_url` | string or null | read-only; set via `licenseDocumentUploadId`; the driving license picture or PDF |
| `licenseDocumentFileName` | `license_document_name` | string or null | read-only, sanitized original name |
| `licenseDocumentContentType` | `license_document_content_type` | string or null | read-only: `application/pdf`, `image/jpeg` or `image/png` |
| `profilePictureUrl` | `profile_picture_url` | string or null | read-only; set via `profilePictureUploadId` |
| `verificationStatus` | `verification_status` | string | read-only: `INCOMPLETE`, `PENDING`, `VERIFIED`, `REJECTED` |
| `rejectionReason` | `rejection_reason` | string or null | read-only |
| `submittedAt`, `verifiedAt` | | string or null | read-only |
| `verifiedByName` | | string or null | read-only |
| `assignedVehicle` | | object or null | read-only: `{ "id", "vehicleNumber", "brand", "model" }` |
| `createdAt` / `updatedAt` | | string | read-only |

Write body (driver and admin): `fullName`, `phone`, `dateOfBirth`, `address`, `licenseNumber`, `licenseExpiryDate`, `profilePictureUploadId`, `licenseDocumentUploadId`.
- Every driver must have a profile picture and a driving license document. `profilePictureUploadId` (purpose `PROFILE_PICTURE`) and `licenseDocumentUploadId` (purpose `LICENSE_DOCUMENT`), both from `POST /api/uploads/presign`, are **required** when the driver does not have that file yet, and optional afterwards (omit to keep the current file). Replacing a file deletes the old one from storage, best effort.
- The license document fields are returned only to an ADMIN and to the driver themselves (through `GET /api/drivers/me` and the admin driver endpoints). They are never included in the vehicle driver summary, in `GET /api/drivers/verified`, or in any response to a USER.

### GET /api/drivers/me — DRIVER
- **200** own driver profile, **401**, **403** (not a driver)

### PUT /api/drivers/me — DRIVER
Complete or update the own profile. All write-body fields are required except the two upload ids when that file already exists. `email` cannot be changed.
- **200** driver object (status `PENDING` unless the driver was `VERIFIED`; a verified driver stays `VERIFIED`, including after renewing the license expiry date or document)
- **400** validation error (including missing profile picture, missing license document, under 18, or `UPLOAD_INVALID`)
- **401**, **403**
- **409** `DUPLICATE_LICENSE_NUMBER`, `PROFILE_LOCKED`

### GET /api/drivers (paged) — ADMIN
Query params: `q` (matches `fullName`, `phone`, `email`, `licenseNumber`), `verificationStatus`, `available` (`true` = VERIFIED, unexpired license, not assigned), `page`, `size`, `sort`.
Sortable: `fullName`, `licenseExpiryDate`, `verificationStatus`, `submittedAt`, `createdAt`. Default `submittedAt,desc` with nulls last (so pending reviews come first when filtered).
- **200**, **400**, **401**, **403**

### GET /api/drivers/{id} — ADMIN
- **200** (includes the license document fields so the admin can review them), **401**, **403**, **404**

### GET /api/drivers/verified — ADMIN
Compact list for the vehicle form dropdown: all `VERIFIED` drivers, sorted by `fullName`, capped at 500.
- **200**
```json
[
  {
    "id": 3,
    "fullName": "Rahim Uddin",
    "phone": "+8801700000000",
    "profilePictureUrl": "https://...",
    "licenseExpiryStatus": "VALID",
    "assignedVehicleId": null,
    "assignedVehicleNumber": null
  }
]
```
The UI disables drivers assigned to a different vehicle and shows an "expired license" hint; the backend still enforces the rules.

### POST /api/drivers — ADMIN
Create a driver profile with no login account. Same body as above; `profilePictureUploadId` and `licenseDocumentUploadId` required. The profile is created `VERIFIED` (`verifiedBy` = the admin).
- **201** (`Location` header), **400**, **401**, **403**, **409** `DUPLICATE_LICENSE_NUMBER`

### PUT /api/drivers/{id} — ADMIN
Full update of any profile, including locked fields and the license document. Does not change `verificationStatus`.
- **200**, **400**, **401**, **403**, **404**, **409** `DUPLICATE_LICENSE_NUMBER` (only when used by a different driver)

### POST /api/drivers/{id}/verify — ADMIN
Only when status is `PENDING`.
- **200** driver object (`VERIFIED`, `verifiedAt` and `verifiedByName` set)
- **401**, **403**, **404**, **409** `INVALID_STATE`

### POST /api/drivers/{id}/reject — ADMIN
```json
{ "reason": "License number does not match the photo" }
```
`reason` required, 5-500 chars. Allowed when status is `PENDING` or `VERIFIED`. Unassigns the driver from any vehicle.
- **200** driver object (`REJECTED`), **400**, **401**, **403**, **404**, **409** `INVALID_STATE`

### DELETE /api/drivers/{id} — ADMIN
Deletes the profile, the linked user account (if any), and the profile picture and license document files (best effort).
- **204**, **401**, **403**, **404**
- **409** `DRIVER_ASSIGNED` (remove the driver from the vehicle first)

## Vehicle documents

Files are uploaded by Flutter through the upload flow above; the backend stores the file URL.

### Document object

| Field | Type | Notes |
|---|---|---|
| `id` | number | read-only |
| `vehicleId` | number | read-only |
| `vehicleNumber` | string | read-only |
| `documentType` | string (enum) | `REGISTRATION`, `TAX_TOKEN`, `INSURANCE`, `FITNESS_CERTIFICATE`, `OTHER` |
| `documentNumber` | string or null | optional, max 50 |
| `issueDate` | date or null | optional; not after `expiryDate` when both given |
| `expiryDate` | date or null | **required** for the four named types, optional for `OTHER` |
| `expiryStatus` | string | read-only, computed |
| `notes` | string or null | optional, max 500 |
| `fileName` | string | sanitized original name |
| `fileSize` | number | bytes |
| `contentType` | string | `application/pdf`, `image/jpeg` or `image/png` |
| `fileUrl` | string | public URL of the stored file |
| `uploadedByName` | string | read-only |
| `createdAt` / `updatedAt` | string | read-only |

Each vehicle has at most one document of each of the four named types; `OTHER` can repeat. To renew, update the document with a new `uploadId`.

### GET /api/vehicles/{vehicleId}/documents — ADMIN, USER, DRIVER (assigned only)
Optional `documentType` filter. Not paged. Sorted by `documentType`, then `expiryDate`.
- **200** array, **401**, **403**, **404**

### GET /api/vehicles/{vehicleId}/documents/{id} — ADMIN, USER, DRIVER (assigned only)
- **200**, **401**, **403**, **404**

### POST /api/vehicles/{vehicleId}/documents — ADMIN
```json
{
  "uploadId": "7b1c2f0e-6a3e-4c53-9a0c-2f6f0f9f4d11",
  "documentType": "INSURANCE",
  "documentNumber": "INS-2026-001",
  "issueDate": "2026-01-01",
  "expiryDate": "2026-12-31",
  "notes": "Comprehensive cover"
}
```
`fileUrl`, `fileName`, `fileSize` and `contentType` come from the upload record, not from the client.
- **201** document object (`Location` header)
- **400** validation error, `UPLOAD_INVALID`
- **401**, **403**, **404** vehicle not found
- **409** `DOCUMENT_ALREADY_EXISTS`

### PUT /api/vehicles/{vehicleId}/documents/{id} — ADMIN
Same body; `uploadId` optional (if present, it replaces the file and the old file is deleted from storage, best effort).
- **200**, **400**, **401**, **403**, **404**, **409** `DOCUMENT_ALREADY_EXISTS` (when changing `documentType` into one that exists)

### DELETE /api/vehicles/{vehicleId}/documents/{id} — ADMIN
Deletes the row and attempts to delete the stored file; a storage failure is logged and does not block the delete.
- **204**, **401**, **403**, **404**

### GET /api/documents/alerts (paged) — ADMIN
Query params: `status` (`EXPIRED` or `EXPIRING_SOON`, required), `page`, `size`. Sorted by `expiryDate` ascending.
- **200** paged document objects, **400**, **401**, **403**. This document-only endpoint is retained for Assignment 1 compatibility.

### GET /api/alerts (paged) — ADMIN, DRIVER (scoped)
Unified compliance alerts for vehicle documents **and** driver licenses. Both kinds use the expiry rules and warning window from "Expiry status" above.

An ADMIN sees all alerts. A DRIVER sees only their own `DRIVER_LICENSE` alert and `DOCUMENT` alerts for the vehicle currently assigned to them. A DRIVER without an assigned vehicle sees only their own license alert. Alerts for any other driver or vehicle are never returned and never counted.

Query params:
- `status` (`EXPIRED` or `EXPIRING_SOON`, required)
- `type` (optional: `DOCUMENT`, `DRIVER_LICENSE`; omit for both)
- `q` (optional; case-insensitive substring of the title, reference number or vehicle number)
- `page`, `size`, `sort` (sortable fields: `expiryDate`, `type`; default `expiryDate,asc`)

- **200** paged alert objects, **400**, **401**, **403**

Alert object:

| Field | Type | Notes |
|---|---|---|
| `id` | string | Stable composite id, e.g. `DOCUMENT-12` or `DRIVER_LICENSE-3` |
| `type` | string | `DOCUMENT` or `DRIVER_LICENSE` |
| `sourceId` | number | Document id or driver id |
| `title` | string | Document number/file name, or driver full name |
| `subtitle` | string or null | Document type, or license number |
| `documentType` | string or null | Set for `DOCUMENT` alerts |
| `driverId` | number or null | Set for `DRIVER_LICENSE` alerts |
| `driverName` | string or null | Set for `DRIVER_LICENSE` alerts |
| `licenseNumber` | string or null | Set for `DRIVER_LICENSE` alerts; returned to ADMIN and to the DRIVER for their own alert only |
| `verificationStatus` | string or null | Set for `DRIVER_LICENSE` alerts |
| `expiryDate` | date | Never null for an alert |
| `expiryStatus` | string | `EXPIRED` or `EXPIRING_SOON`, computed by the server |
| `vehicleId` / `vehicleNumber` | number/string or null | Vehicle for a document, or the driver's assigned vehicle |
| `fileUrl` / `fileName` / `contentType` | string or null | Stored document or driving license file |
| `fileSize` | number or null | Bytes; null for a driver license |
| `createdAt` / `updatedAt` | string | Read-only |

File keys, storage provider details and the UploadThing token are never returned.

### GET /api/alerts/counts — ADMIN, DRIVER (scoped)
Returns sidebar counts for the unified compliance alerts. Uses the same expiry rules and warning window as `GET /api/alerts`; counts both vehicle documents and driver licenses, with no search or type filter. A DRIVER's counts use the same ownership scope as `GET /api/alerts`.
- **200** `{ "expiringSoon": 3, "expired": 1 }`
- **401**, **403**

## Maintenance

Maintenance records are the **service history** of a vehicle: a log of work that has already been done. They do not schedule future work.

Rules:
- An ADMIN or the DRIVER assigned to the vehicle can create and edit records. Only an ADMIN deletes records. USER is read-only. A DRIVER writing to any other vehicle gets 403 `ACCESS_DENIED`.
- Records never change the vehicle's `status` automatically, and the vehicle's status never blocks adding a record (records can be added for `ACTIVE`, `MAINTENANCE` and `INACTIVE` vehicles). The admin sets the status separately with `PATCH /api/vehicles/{id}/status` or the vehicle form.
- `serviceDate` is the date the work was done, so it cannot be in the future.
- An admin or the assigned driver may edit a record to correct mistakes.
- Deleting a vehicle deletes its records.

### Maintenance record object

| Field | DB column | Type | Rules |
|---|---|---|---|
| `id` | `id` | number | read-only |
| `vehicleId` | `vehicle_id` | number | read-only |
| `vehicleNumber` | | string | read-only |
| `serviceDate` | `service_date` | date | required, not in the future |
| `maintenanceType` | `maintenance_type` | string (enum) | required: `ROUTINE_SERVICE`, `REPAIR`, `INSPECTION`, `OIL_CHANGE`, `TIRE_REPLACEMENT`, `BATTERY`, `OTHER` |
| `cost` | `cost` | number | required, 0 or more, at most 2 decimals (decimal in the database, never floating point) |
| `workshop` | `workshop` | string | required, max 100 (workshop or vendor) |
| `notes` | `notes` | string or null | optional, max 1000 |
| `createdAt` / `updatedAt` | | string | read-only |

Costs use one implied currency (BDT).

### GET /api/vehicles/{vehicleId}/maintenance (paged, the history) — ADMIN, USER, DRIVER (assigned only)
Query params: `maintenanceType`, `from`, `to` (inclusive service date range; `from` after `to` returns 400), `page`, `size`, `sort`.
Sortable: `serviceDate`, `cost`, `maintenanceType`, `createdAt`. Default `serviceDate,desc`.
- **200**, **400**, **401**, **403**, **404**

### GET /api/vehicles/{vehicleId}/maintenance/summary — ADMIN, USER, DRIVER (assigned only)
- **200** `{ "recordCount": 7, "totalCost": 48250.00, "lastServiceDate": "2026-10-28" }` (`lastServiceDate` null when none)

### GET /api/vehicles/{vehicleId}/maintenance/{recordId} — ADMIN, USER, DRIVER (assigned only)
- **200**, **401**, **403**, **404**

### POST /api/vehicles/{vehicleId}/maintenance — ADMIN, DRIVER (assigned only)
- **201** (`Location` header), **400**, **401**, **403**, **404**

### PUT /api/vehicles/{vehicleId}/maintenance/{recordId} — ADMIN, DRIVER (assigned only)
- **200**, **400**, **401**, **403**, **404**

### DELETE /api/vehicles/{vehicleId}/maintenance/{recordId} — ADMIN
- **204**, **401**, **403**, **404**

## Dashboard

### GET /api/dashboard/summary — ADMIN
All numbers come from aggregate queries. `monthly` has exactly 6 entries (current month and the 5 before, oldest first, zero months included). "This month" uses `APP_TIMEZONE`.
- **200**
```json
{
  "vehicles": { "total": 42, "active": 30, "inactive": 5, "maintenance": 7 },
  "drivers": {
    "total": 20, "verified": 15, "pending": 3, "rejected": 1, "incomplete": 1,
    "assigned": 12, "available": 3
  },
  "documents": {
    "total": 96, "valid": 80, "expiringSoon": 9, "expired": 5, "noExpiry": 2,
    "expiringSoonDays": 30
  },
  "maintenance": {
    "totalRecords": 120,
    "recordsThisMonth": 6,
    "costThisMonth": 18500.00,
    "totalCost": 412300.50,
    "monthly": [ { "month": "2026-06", "count": 4, "totalCost": 9200.00 } ]
  },
  "recentMaintenance": [ ],
  "expiringDocuments": [ ]
}
```
- `drivers.available` = VERIFIED, unexpired license, not assigned.
- `recentMaintenance`: the 5 latest records by `serviceDate`. `expiringDocuments`: up to 5 documents that are `EXPIRED` or `EXPIRING_SOON`, soonest first.
- **401**, **403** (USER, DRIVER)

## Error shape (all errors, including 401 and 403)

```json
{
  "timestamp": "2026-11-17T12:00:00Z",
  "status": 409,
  "error": "Conflict",
  "code": "DRIVER_ALREADY_ASSIGNED",
  "message": "This driver is already assigned to vehicle DHAKA-METRO-GA-11-2233",
  "fieldErrors": { "driverId": "already assigned" }
}
```
- `code` is an optional machine-readable value. Codes: `INVALID_CREDENTIALS`, `EMAIL_ALREADY_REGISTERED`, `TOKEN_EXPIRED`, `ACCESS_DENIED`, `INVALID_PAGE_PARAMS`, `INVALID_SORT`, `INVALID_STATUS`, `INVALID_ALERT_TYPE`, `DUPLICATE_LICENSE_NUMBER`, `PROFILE_LOCKED`, `INVALID_STATE`, `DRIVER_ASSIGNED`, `DRIVER_ALREADY_ASSIGNED`, `DRIVER_NOT_VERIFIED`, `DRIVER_LICENSE_EXPIRED`, `VEHICLE_INACTIVE`, `DOCUMENT_ALREADY_EXISTS`, `UPLOAD_INVALID`, `UPLOAD_LIMIT`, `STORAGE_ERROR`.
- For 400, `fieldErrors` maps each invalid field to a message. For 404/409 it may be omitted.
- Messages must never reveal passwords, tokens, storage keys, provider credentials, stack traces or SQL.

## CORS
Allowed origins come from env var `CORS_ALLOWED_ORIGINS` (comma-separated). Allow methods GET, POST, PUT, PATCH, DELETE, OPTIONS and headers `Authorization`, `Content-Type`. The UploadThing upload itself goes from the browser to UploadThing, so that provider must accept the Netlify origin (verify in the spike).

## Acceptance criteria
### Assignment 1 (submitted)
1. Vehicle list, add, edit, delete, duplicate vehicle number rejection and real database data keep working, now restricted to ADMIN for add, edit and delete.
2. Register and login work; without a token `/api/**` returns 401 and the UI redirects to login; an expired token logs the user out.

### RBAC and drivers
1. Registering with the "I am a driver" box checked creates a DRIVER and lands on the driver profile form; unchecked creates a USER and lands on the vehicle list.
2. A driver cannot submit the profile without a profile picture, a driving license document (PDF, JPEG or PNG), date of birth (18+), address, phone and a unique license number; both files upload from Flutter and their URLs are stored.
3. After submission the driver sees "pending verification". The admin sees pending drivers, can open all their data including the license document, and verify or reject with a reason; a rejected driver sees the reason, can edit and resubmit.
4. A verified driver can edit phone, address, picture, license expiry date and license document; changing the full name, date of birth or license number is rejected with `PROFILE_LOCKED`. Renewing the license keeps the driver verified.
5. USER cannot create, update or delete vehicles, documents or maintenance (403 from the API, controls hidden in the UI). A DRIVER cannot change vehicles or documents, but can add and edit maintenance records on their assigned vehicle; only an ADMIN deletes maintenance records. A DRIVER can read only their assigned vehicle; any other vehicle returns 403.
6. The admin's add/edit vehicle form has a driver dropdown of verified drivers plus "None"; assignment rule violations show clear messages.
7. Deleting a user or driver revokes access immediately (the next request returns 401).
8. The license document is visible only to the admin and the driver themselves: it never appears in vehicle responses, the verified-drivers dropdown, or any response to a USER.

### Assignment 2
1. **Documents:** an admin uploads a PDF/JPEG/PNG (max 5 MB) from Flutter with a type and expiry date; the URL is saved and the file opens from the list. A second document of the same named type is rejected.
2. **Expiry tracking:** each document and driver license shows an EXPIRED / EXPIRING_SOON / VALID badge; vehicle rows show counts; the alerts list includes both expired and soon-expiring vehicle documents and driver licenses.
3. **Maintenance:** an admin or the assigned driver adds and edits records; only an admin deletes them. Invalid cost or a future date is rejected. USER and DRIVER (own vehicle) can read them. Adding a record does not change the vehicle's status.
4. **History:** each vehicle has a paged history, newest first, with total cost and last service date.
5. **Status:** admin changes status from the UI; `INACTIVE` clears the driver.
6. **Search:** typing finds vehicles by vehicle number (and brand, model, company), case-insensitively, debounced.
7. **Filtering, sorting, pagination:** handled by the server and reflected in the UI.
8. **Driver management:** admin list with search and verification filter, view, verify, reject, create, edit, delete (blocked while assigned).
9. **Assignment:** via the vehicle form dropdown; unverified drivers, expired licenses and drivers on another vehicle are rejected.
10. **Dashboard:** real counts for vehicles, drivers (including pending verifications), documents and maintenance; no fake numbers. ADMIN only.