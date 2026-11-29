package com.example.backend.dto;

public record AlertCountsResponse(
        long expiringSoon,
        long expired
) {
}
