package com.example.backend.dto;

public record DriverSummaryDto(
        Long id,
        String fullName,
        String phone,
        String profilePictureUrl
) {
}
