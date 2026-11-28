package com.example.backend.dto;

import com.example.backend.entity.LicenseExpiryStatus;

public record VerifiedDriverResponse(
        Long id,
        String fullName,
        String phone,
        String profilePictureUrl,
        LicenseExpiryStatus licenseExpiryStatus,
        Long assignedVehicleId,
        String assignedVehicleNumber
) {
}
