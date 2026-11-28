package com.example.backend.dto;

import com.example.backend.entity.MaintenanceType;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.math.BigDecimal;
import java.time.LocalDate;

public record MaintenanceRequest(
        @NotNull(message = "Service date is required")
        LocalDate serviceDate,

        @NotNull(message = "Maintenance type is required")
        MaintenanceType maintenanceType,

        @NotNull(message = "Cost is required")
        @DecimalMin(value = "0.00", message = "Cost must be greater than or equal to 0")
        @Digits(integer = 10, fraction = 2, message = "Cost must have at most 10 integer digits and 2 decimal places")
        BigDecimal cost,

        @NotBlank(message = "Workshop is required")
        @Size(max = 100, message = "Workshop must not exceed 100 characters")
        String workshop,

        @Size(max = 1000, message = "Notes must not exceed 1000 characters")
        String notes
) {
}
