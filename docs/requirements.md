# Requirements: Stark Group VMS

## Scenario
Build a complete full-stack Vehicle Management System for Stark Group, from the first screen to a deployed product.

## Stack
Flutter Web (frontend), Java + Spring Boot (backend), SQL database, REST APIs, GitHub, unit/API/end-to-end testing, Netlify (frontend) and Render (backend) for deployment. Added for authentication: Spring Security, JWT.

## Vehicle data model
| Field | Notes |
|---|---|
| id | primary key, generated |
| brand | e.g. Toyota |
| model | e.g. Hiace |
| vehicle_number | unique, case-insensitive |
| company | company that owns/operates the vehicle |
| vehicle_type | CAR, VAN, TRUCK, BUS, MOTORCYCLE, OTHER |
| status | ACTIVE, INACTIVE, MAINTENANCE (default ACTIVE) |
| created_at | set automatically |
| updated_at | updated automatically |

## Authentication and access (added scope, not part of the graded assignments)
Users must sign in to use the VMS. The landing page stays public.

### Features
- Register with full name, email and password. The account is active immediately and the user is logged in after registering (no email verification).
- Login with email and password; receive a JWT access token.
- Current user endpoint, logout, and automatic logout when the token expires.
- Roles: ADMIN and USER. USER can view, add and edit vehicles; only ADMIN can delete. The first ADMIN is seeded from environment variables.

### Data model
**users:** id, full_name, email (unique, lowercase), password_hash (BCrypt), role (ADMIN|USER), enabled, created_at, updated_at.

### Security requirements
- Passwords hashed with BCrypt; never stored, logged or returned in plain text.
- JWT secret and admin credentials come from environment variables, never from git.
- Generic login errors (no account enumeration on login); 401 for unauthenticated, 403 for forbidden.
- Known trade-off: the token is kept in browser storage (localStorage), which is exposed to XSS. Accepted for this course project and documented.
- Known trade-off: without email verification, anyone can register with any email address, and registration reveals whether an email is already taken (409). Accepted for this course project.
- Out of scope: email verification, OTP, refresh tokens, forgot/reset password, account lockout, social login.

## Assignment 1: Rebuild the Stark Group VMS (deadline 22 Nov 2026)
- Vehicle List
- Add/Register Vehicle
- Edit Vehicle
- Delete Vehicle
- Flutter Web frontend + Spring Boot backend + SQL database + REST API integration
- Duplicate Vehicle Number validation
- Real database-backed data instead of mock vehicle data

## Assignment 2: Advanced Fleet Management Features (deadline 5 Dec 2026)
1. Vehicle Document Upload: Registration, Tax Token, Insurance, Fitness Certificate and other relevant documents.
2. Document Expiry Tracking: store expiry dates; show expired / expiring-soon indicators.
3. Vehicle Maintenance Management: service/maintenance date, type, cost, workshop/vendor, notes.
4. Maintenance History: previous maintenance records per vehicle.
5. Vehicle Status Management: ACTIVE, INACTIVE, MAINTENANCE (the `status` field already exists; add the status-change workflow and any rules, e.g. MAINTENANCE while a service is open).
6. Vehicle Search: primarily by Vehicle Number and other relevant fields (brand, model, company).
7. Filtering, Sorting & Pagination: server-side.
8. Driver Management: driver CRUD with relevant driver information.
9. Driver-Vehicle Assignment: assign or change a driver for a vehicle.
10. Dashboard & Summary: total vehicles, active vehicles, vehicles under maintenance, document expiry and maintenance statistics.

## Grading focus (from course description)
Understanding requirements, guiding AI effectively, reviewing generated work, and verifying that the finished solution meets the business need.