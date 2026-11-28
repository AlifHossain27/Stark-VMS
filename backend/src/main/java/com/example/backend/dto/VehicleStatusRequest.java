package com.example.backend.dto;

import com.example.backend.entity.VehicleStatus;
import jakarta.validation.constraints.NotNull;

public record VehicleStatusRequest(
        @NotNull(message = "Status is required")
        VehicleStatus status
) {
}
