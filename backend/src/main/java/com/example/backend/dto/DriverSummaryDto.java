package com.example.backend.dto;

import com.example.backend.entity.Driver;
import com.example.backend.entity.LicenseExpiryStatus;
import com.example.backend.entity.VerificationStatus;
import com.example.backend.util.ExpiryStatusCalculator;
import com.fasterxml.jackson.annotation.JsonInclude;

import java.time.LocalDate;

@JsonInclude(JsonInclude.Include.NON_NULL)
public record DriverSummaryDto(
        Long id,
        String fullName,
        String phone,
        String email,
        String profilePictureUrl,
        LocalDate licenseExpiryDate,
        LicenseExpiryStatus licenseExpiryStatus,
        VerificationStatus verificationStatus,
        String licenseNumber,
        LocalDate dateOfBirth,
        String address
) {
    public DriverSummaryDto(Long id, String fullName, String phone, String profilePictureUrl) {
        this(id, fullName, phone, null, profilePictureUrl, null, null, null, null, null, null);
    }

    public static DriverSummaryDto fromEntity(
            Driver driver,
            ExpiryStatusCalculator expiryStatusCalculator,
            boolean includePrivateDetails
    ) {
        LicenseExpiryStatus expiryStatus = expiryStatusCalculator == null
                ? null
                : expiryStatusCalculator.calculateStatus(driver.getLicenseExpiryDate());

        return new DriverSummaryDto(
                driver.getId(),
                driver.getFullName(),
                driver.getPhone(),
                driver.getEmail(),
                driver.getProfilePictureUrl(),
                driver.getLicenseExpiryDate(),
                expiryStatus,
                driver.getVerificationStatus(),
                includePrivateDetails ? driver.getLicenseNumber() : null,
                includePrivateDetails ? driver.getDateOfBirth() : null,
                includePrivateDetails ? driver.getAddress() : null
        );
    }
}
