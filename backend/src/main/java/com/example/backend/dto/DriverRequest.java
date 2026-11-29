package com.example.backend.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.time.LocalDate;
import java.util.UUID;

public record DriverRequest(
        @NotBlank(message = "Full name is required")
        @Size(min = 2, max = 100, message = "Full name must be between 2 and 100 characters")
        String fullName,

        @NotBlank(message = "Phone number is required")
        @Size(min = 7, max = 20, message = "Phone must be between 7 and 20 characters")
        @Pattern(regexp = "^[0-9+\\-() ]{7,20}$", message = "Phone must contain only digits, spaces, and '+ - ( )'")
        String phone,

        @NotNull(message = "Date of birth is required")
        LocalDate dateOfBirth,

        @NotBlank(message = "Address is required")
        @Size(max = 255, message = "Address must not exceed 255 characters")
        String address,

        @NotBlank(message = "License number is required")
        @Size(max = 50, message = "License number must not exceed 50 characters")
        String licenseNumber,

        @NotNull(message = "License expiry date is required")
        LocalDate licenseExpiryDate,

        UUID profilePictureUploadId,

        UUID licenseDocumentUploadId
) {
}
