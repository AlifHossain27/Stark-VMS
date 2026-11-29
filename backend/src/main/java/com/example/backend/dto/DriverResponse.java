package com.example.backend.dto;

import com.example.backend.entity.LicenseExpiryStatus;
import com.example.backend.entity.VerificationStatus;

import java.time.Instant;
import java.time.LocalDate;

public record DriverResponse(
        Long id,
        Long userId,
        String fullName,
        String phone,
        String email,
        LocalDate dateOfBirth,
        String address,
        String licenseNumber,
        LocalDate licenseExpiryDate,
        LicenseExpiryStatus licenseExpiryStatus,
        String licenseDocumentUrl,
        String licenseDocumentFileName,
        String licenseDocumentContentType,
        String profilePictureUrl,
        VerificationStatus verificationStatus,
        String rejectionReason,
        Instant submittedAt,
        Instant verifiedAt,
        String verifiedByName,
        AssignedVehicleDto assignedVehicle,
        Instant createdAt,
        Instant updatedAt
) {
}
