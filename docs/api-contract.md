# API Contract

Base path: `/api`. All bodies are JSON (`Content-Type: application/json`).
JSON fields are camelCase; database columns are snake_case.

## Authentication

Protected endpoints require `Authorization: Bearer <accessToken>`.

**Public endpoints:** `POST /api/auth/register`, `POST /api/auth/login`, and the health endpoint. Everything else requires a valid token.

| Endpoint | Roles |
|---|---|
| `GET /api/auth/me` | USER, ADMIN |
| `GET /api/vehicles`, `GET /api/vehicles/{id}` | USER, ADMIN |
| `POST /api/vehicles`, `PUT /api/vehicles/{id}` | USER, ADMIN |
| `DELETE /api/vehicles/{id}` | ADMIN only |

Missing, invalid or expired token: **401**. Valid token but insufficient role: **403**. Both use the standard error shape below (the security filter must not return Spring's default HTML or empty body).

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
| `role` | string | `ADMIN` or `USER` |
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
    "role": "USER",
    "createdAt": "2026-11-16T12:00:00Z"
  }
}
```

### POST /api/auth/register
Creates a USER account and logs the user in immediately.
```json
{ "fullName": "Tony Stark", "email": "tony@stark.com", "password": "Passw0rdX" }
```
Rules: `fullName` required 2-100 chars; `email` required, valid, max 150, trimmed and lowercased; `password` required 8-72 chars with at least one letter and one digit.
- **201** `AuthResponse` (the user is logged in; role is always `USER`)
- **400** validation error
- **409** email already registered (`code: EMAIL_ALREADY_REGISTERED`)

### POST /api/auth/login
```json
{ "email": "tony@stark.com", "password": "Passw0rdX" }
```
- **200** `AuthResponse`
- **401** `INVALID_CREDENTIALS` (same message for unknown email and wrong password)

### GET /api/auth/me
- **200** User object
- **401** missing/invalid/expired token

### Seeded admin
On startup, if env `ADMIN_EMAIL` and `ADMIN_PASSWORD` are set and no user with that email exists, create an ADMIN user.

## Vehicles

### Vehicle object

| JSON field | DB column | Type | Rules |
|---|---|---|---|
| `id` | `id` | number | server-generated, read-only |
| `brand` | `brand` | string | required, max 50 |
| `model` | `model` | string | required, max 50 |
| `vehicleNumber` | `vehicle_number` | string | required, 3-20 chars, trimmed, stored UPPERCASE, **unique** (case-insensitive) |
| `company` | `company` | string | required, max 100 |
| `vehicleType` | `vehicle_type` | string (enum) | required, one of `CAR`, `VAN`, `TRUCK`, `BUS`, `MOTORCYCLE`, `OTHER` |
| `status` | `status` | string (enum) | required, one of `ACTIVE`, `INACTIVE`, `MAINTENANCE`; defaults to `ACTIVE` on create |
| `createdAt` | `created_at` | string (ISO-8601) | server-generated, read-only |
| `updatedAt` | `updated_at` | string (ISO-8601) | server-generated, read-only |

### GET /api/vehicles
List all vehicles (Assignment 2 adds search/filter/sort/pagination query params).
- **200**
```json
[
  {
    "id": 1,
    "brand": "Toyota",
    "model": "Hiace",
    "vehicleNumber": "DHAKA-METRO-GA-11-2233",
    "company": "Stark Logistics",
    "vehicleType": "VAN",
    "status": "ACTIVE",
    "createdAt": "2026-11-09T12:00:00Z",
    "updatedAt": "2026-11-09T12:00:00Z"
  }
]
```
- **401** not authenticated

### GET /api/vehicles/{id}
- **200** vehicle object
- **401**, **404**

### POST /api/vehicles
Request body: vehicle fields without `id`, `createdAt`, `updatedAt`.
```json
{
  "brand": "Toyota",
  "model": "Hiace",
  "vehicleNumber": "dhaka-metro-ga-11-2233",
  "company": "Stark Logistics",
  "vehicleType": "VAN",
  "status": "ACTIVE"
}
```
- **201** created vehicle object (with `Location: /api/vehicles/{id}` header)
- **400** validation error (including unknown `vehicleType` or `status`)
- **401** not authenticated
- **409** duplicate vehicle number

### PUT /api/vehicles/{id}
Full update, same body as POST.
- **200** updated vehicle object
- **400**, **401**, **404**
- **409** vehicle number already used by a *different* vehicle (keeping its own number must succeed)

### DELETE /api/vehicles/{id}
ADMIN only.
- **204** no content
- **401** not authenticated, **403** not an ADMIN, **404** not found

## Error shape (all errors, including 401 and 403)

```json
{
  "timestamp": "2026-11-16T12:00:00Z",
  "status": 409,
  "error": "Conflict",
  "code": "EMAIL_ALREADY_REGISTERED",
  "message": "An account with this email already exists",
  "fieldErrors": { "email": "already registered" }
}
```
- `code` is an optional machine-readable value for the frontend. Used by auth errors: `INVALID_CREDENTIALS`, `EMAIL_ALREADY_REGISTERED`, `TOKEN_EXPIRED`, `ACCESS_DENIED`.
- For 400, `fieldErrors` maps each invalid field to a message. For 404/409 it may be omitted.
- Messages must never reveal passwords, tokens, stack traces or SQL.

## CORS
Allowed origins come from env var `CORS_ALLOWED_ORIGINS` (comma-separated). Allow methods GET, POST, PUT, DELETE, OPTIONS and headers `Authorization`, `Content-Type`.

## Acceptance criteria
### Vehicles (Assignment 1)
1. List screen shows real DB rows (vehicle number, brand, model, company, type, status); empty state when none.
2. Adding a vehicle persists it and it appears in the list after refresh.
3. Adding a duplicate vehicle number (any letter case, extra spaces) shows a clear error on the form.
4. Editing keeps data consistent; saving without changing the number does not trigger a duplicate error.
5. Deleting asks for confirmation, then removes the row from DB and UI.
6. Status is shown as a badge and can be set on the add/edit form.
7. No mock data remains in the frontend.

### Authentication
1. A new user can register and lands logged in immediately.
2. Registering an email that already exists shows a clear error on the form.
3. Wrong credentials show one generic error; no hint whether the email exists.
4. Without a token, all `/api/vehicles` calls return 401 and the UI redirects to login.
5. A USER cannot delete vehicles (403 from the API, delete button hidden in the UI); an ADMIN can.
6. An expired token logs the user out and redirects to login with a clear message.
7. No password or secret appears in logs, responses or git.