package com.example.backend.storage;

import java.time.Instant;

public record PresignedUpload(
        String uploadUrl,
        String fileKey,
        String fileUrl,
        Instant expiresAt
) {
}
