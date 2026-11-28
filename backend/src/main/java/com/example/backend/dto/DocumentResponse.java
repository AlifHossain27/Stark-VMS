package com.example.backend.dto;

import com.example.backend.entity.DocumentType;
import com.example.backend.entity.LicenseExpiryStatus;

import java.time.Instant;
import java.time.LocalDate;

public record DocumentResponse(
        Long id,
        Long vehicleId,
        String vehicleNumber,
        DocumentType documentType,
        String documentNumber,
        LocalDate issueDate,
        LocalDate expiryDate,
        LicenseExpiryStatus expiryStatus,
        String notes,
        String fileName,
        Long fileSize,
        String contentType,
        String fileUrl,
        String uploadedByName,
        Instant createdAt,
        Instant updatedAt
) {
}
