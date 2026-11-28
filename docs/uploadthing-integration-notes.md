# UploadThing Integration Notes

Verified technical reference for UploadThing REST API integration in Stark VMS.

## 1. Documentation & References
- **OpenAPI Specification**: `https://docs.uploadthing.com/api-reference/openapi-spec`
- **Uploading Files (Non-JS & REST)**: `https://docs.uploadthing.com/getting-started/appdir` (section on custom/REST integrations)
- **UTApi Reference**: `https://docs.uploadthing.com/api-reference/ut-api`

## 2. Authentication & Configuration
- **Token Format**: The environment variable `UPLOADTHING_TOKEN` (v7+) is a Base64-encoded JSON string containing `apiKey` (`sk_live_...`), `appId`, and `regions`.
- **Parsing**: The backend decodes this Base64 string at startup or service initialization:
  - If it is Base64 JSON, it extracts `apiKey` and `appId`.
  - If a raw API key is provided directly, it is used as `apiKey`.
- **API Headers**: All calls to `api.uploadthing.com` use:
  - `x-uploadthing-api-key: <apiKey>`
  - `Content-Type: application/json`

## 3. Endpoints & Verified Behavior

### A. Create Presigned Upload
- **Endpoint**: `POST https://api.uploadthing.com/v7/prepareUpload`
- **Headers**:
  - `x-uploadthing-api-key: <apiKey>`
  - `Content-Type: application/json`
- **Request Body**:
  ```json
  {
    "fileName": "example.png",
    "fileSize": 1048576,
    "fileType": "image/png",
    "acl": "public-read"
  }
  ```
- **Response (HTTP 200)**:
  ```json
  {
    "url": "https://<region>.ingest.uploadthing.com/<fileKey>?expires=1794924773839&x-ut-identifier=<appId>&x-ut-file-name=...&signature=...",
    "key": "<fileKey>"
  }
  ```
- **Expiration**: The signed URL contains an `expires` query parameter (epoch milliseconds). The ticket validity is `min(now + 15m, expiresAt)`.

### B. Client Direct Upload
- **Target URL**: The `url` returned by `prepareUpload`.
- **HTTP Method**: `PUT`
- **Format**: `multipart/form-data` with the file under field `"file"`.
  - When uploading from a browser (or Flutter Web using `http.MultipartRequest` or `FormData`), the file is attached to a `FormData` object with field name `"file"`.
  - The ingest server runs Fastify and returns `415 Unsupported Media Type` if sent as `application/octet-stream` or raw binary; `multipart/form-data` is accepted with HTTP 200.
- **CORS**: The ingest server responds to `OPTIONS` preflight with:
  - `access-control-allow-origin: *`
  - `access-control-allow-methods: PUT, HEAD, POST`
  - `access-control-allow-headers: *`
  Direct uploads work from any origin (including localhost and Netlify).

### C. File Access (Public CDN)
- **URL Format**: `https://utfs.io/f/<key>` (and `https://<appId>.ufs.sh/f/<key>`).
- **Immediate Availability**: Once the `PUT` upload completes with HTTP 200, the file is immediately accessible publicly without any extra polling, completion webhook, or callback step.

### D. File Deletion
- **Endpoint**: `POST https://api.uploadthing.com/v6/deleteFiles`
- **Headers**:
  - `x-uploadthing-api-key: <apiKey>`
  - `Content-Type: application/json`
- **Request Body**:
  ```json
  {
    "fileKeys": ["<fileKey>"]
  }
  ```
- **Response (HTTP 200)**:
  ```json
  {
    "success": true,
    "deletedCount": 1
  }
  ```
- Once deleted, requests to the CDN URL immediately return HTTP 404.

## 4. Mapping to Stark VMS Contract (`POST /api/uploads/presign`)

```json
{
  "uploadId": "7b1c2f0e-6a3e-4c53-9a0c-2f6f0f9f4d11",
  "uploadUrl": "<response.url>",
  "method": "PUT",
  "headers": {},
  "fields": null,
  "fileUrl": "https://utfs.io/f/<response.key>",
  "expiresAt": "2026-11-17T08:30:00Z"
}
```
Client upload instructions:
Send `multipart/form-data` with `PUT` to `uploadUrl` containing the file in part named `"file"`.
