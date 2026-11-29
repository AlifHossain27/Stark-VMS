package com.example.backend.dto;

import com.example.backend.entity.LicenseExpiryStatus;

import java.time.Instant;
import java.time.LocalDate;

public record AlertResponse(
        String id,
        String type,
        Long sourceId,
        String title,
        String subtitle,
        String documentType,
        Long driverId,
        String driverName,
        String licenseNumber,
        String verificationStatus,
        LocalDate expiryDate,
        LicenseExpiryStatus expiryStatus,
        Long vehicleId,
        String vehicleNumber,
        String fileUrl,
        String fileName,
        Long fileSize,
        String contentType,
        Instant createdAt,
        Instant updatedAt
) {
}
