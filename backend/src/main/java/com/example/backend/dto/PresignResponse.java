package com.example.backend.dto;

import java.time.Instant;
import java.util.Map;
import java.util.UUID;

public record PresignResponse(
        UUID uploadId,
        String uploadUrl,
        String method,
        Map<String, String> headers,
        Map<String, String> fields,
        String fileUrl,
        Instant expiresAt
) {
}
