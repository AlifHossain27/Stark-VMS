# Deployment

Targets: **Netlify** for the Flutter Web frontend and **Render** for the Spring Boot backend.

| Part | Platform | Runtime | Build command | Run command |
|---|---|---|---|---|
| Frontend | Netlify | Flutter Web (static files) | install Flutter SDK + `flutter build web` | *none* — Netlify only serves the publish directory |
| Backend | Render | Docker (Java 21) | `./gradlew clean bootJar -x test` (inside Docker build) | `java -jar build/libs/backend-0.0.1-SNAPSHOT.jar` |

Deploy the backend first so its URL is known, then build the frontend with that URL.

> Java is not a native runtime on Render, so the backend is deployed as a Docker service. Netlify and Render read commands only from their settings (`netlify.toml` / Dockerfile can replace manual settings).

---

## 1. Backend — Render (Docker)

### 1.1 Dockerfile

Create `backend/Dockerfile` (multi-stage build, Java 21):

```dockerfile
# ---- build stage ----
FROM eclipse-temurin:21-jdk AS build
WORKDIR /app

COPY gradle gradle
COPY gradlew build.gradle settings.gradle ./
RUN chmod +x gradlew
RUN ./gradlew dependencies --no-daemon

COPY src src
RUN ./gradlew clean bootJar --no-daemon -x test

# ---- runtime stage ----
FROM eclipse-temurin:21-jre
WORKDIR /app

# Run as a non-root user.
RUN useradd --system --create-home appuser
COPY --from=build /app/build/libs/*.jar app.jar
USER appuser

EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
```

### 1.2 Render service settings

- **New** → **Web Service** → connect the Git repository.
- **Root Directory:** `backend`
- **Language:** `Docker`
- **Dockerfile Path:** `Dockerfile` (relative to the root directory)
- **Docker Command:** *(leave empty — the Dockerfile `ENTRYPOINT` is the run command)*
- **Instance type:** Free is fine for a course project.
- **Health check path:** *(leave empty, or use `/api/auth/me`, which answers `401` when the app is up)*

The build and run commands Render executes are the ones in the table at the top:
`./gradlew clean bootJar -x test` during the image build and `java -jar build/libs/backend-0.0.1-SNAPSHOT.jar` at runtime.

### 1.3 Environment variables (Render → Environment)

| Key | Value |
|---|---|
| `DB_URL` | `jdbc:postgresql://<host>:5432/<database>` from the Render PostgreSQL instance |
| `DB_USER` | PostgreSQL user |
| `DB_PASSWORD` | PostgreSQL password |
| `CORS_ALLOWED_ORIGINS` | `https://<your-site>.netlify.app` (no trailing slash; comma-separate more origins) |
| `JWT_SECRET` | random secret, **at least 32 bytes** (e.g. `openssl rand -base64 48`) |
| `JWT_EXPIRATION_MINUTES` | `60` |
| `ADMIN_EMAIL` | first admin email (optional seed) |
| `ADMIN_PASSWORD` | first admin password (optional seed) |

Notes:

- **Do not** set `SPRING_PROFILES_ACTIVE=dev` in production. The `dev` profile uses H2 and a hard-coded JWT secret.
- Render injects a `PORT` variable. Spring Boot does not read `PORT` directly: either add `server.port=${PORT:8080}` to `backend/src/main/resources/application.properties`, or set `SERVER_PORT` to the port Render exposes.
- Schema is created/updated by Hibernate (`spring.jpa.hibernate.ddl-auto=update`), so no migration step is needed.
- Never commit `backend/.env`; set the same keys in the Render dashboard (only `backend/.env.example` is in git).

### 1.4 Alternative: build and run the jar yourself

```bash
# Build (Linux / macOS / Git Bash)
cd backend
./gradlew clean bootJar -x test
```

```powershell
# Build (Windows)
cd backend
.\gradlew.bat clean bootJar -x test
```

```bash
# Run (production env vars must be exported first)
cd backend
java -jar build/libs/backend-0.0.1-SNAPSHOT.jar
```

Smoke test once deployed:

```bash
curl -i https://<your-backend>.onrender.com/api/auth/me
# Expected: HTTP 401 with the JSON error shape (the app is up and secured)
```

---

## 2. Frontend — Netlify

Netlify only builds and serves static files, so there is no run/start command. It publishes the folder produced by the build.

### 2.1 Netlify site settings

- **New site** → import the Git repository.
- **Base directory:** `frontend`
- **Build command:**

```bash
git clone https://github.com/flutter/flutter.git -b stable --depth 1 "$HOME/flutter" && export PATH="$PATH:$HOME/flutter/bin" && flutter config --enable-web && flutter build web --release --dart-define=API_BASE_URL="$API_BASE_URL"
```

The first part installs the Flutter SDK because Netlify's build image does not include it. If your build image already provides Flutter, the command collapses to:

```bash
flutter build web --release --dart-define=API_BASE_URL="$API_BASE_URL"
```

- **Publish directory:** `build/web` (relative to the base directory; `frontend/build/web` if no base directory is set)

### 2.2 Environment variable (Netlify → Site configuration → Environment variables)

| Key | Value |
|---|---|
| `API_BASE_URL` | `https://<your-backend>.onrender.com` — **no trailing slash** |

The app reads this only through `String.fromEnvironment('API_BASE_URL')`, so the value is baked in at build time. Changing it requires a redeploy.

### 2.3 SPA redirect (required for `/login`, `/dashboard`, …)

The app uses path-based URLs; a browser refresh on a sub-route must fall back to `index.html`. Add `frontend/web/_redirects` (Flutter copies `web/` into the build output):

```
/*    /index.html    200
```

Alternatively add this to a root `netlify.toml`:

```toml
[[redirects]]
  from = "/*"
  to = "/index.html"
  status = 200
```

### 2.4 Alternative: build locally

```bash
cd frontend
flutter build web --release --dart-define=API_BASE_URL=https://<your-backend>.onrender.com
```

Output: `frontend/build/web` (upload this folder to Netlify, or let Netlify build it).

---

## 3. Post-deploy checklist

1. `https://<backend>.onrender.com/api/auth/me` returns `401` JSON.
2. Sign in on `https://<site>.netlify.app/login` with the seeded admin account.
3. The dashboard loads and vehicle CRUD works (no CORS errors in the browser console).
4. Refreshing `/dashboard` or `/vehicles` does not return a Netlify 404.
5. Signed-in users are redirected from `/` to `/dashboard`; the landing page only links to `/login` and `/register`.
