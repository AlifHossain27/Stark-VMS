package com.example.backend.dto;

public record AssignedVehicleDto(
        Long id,
        String vehicleNumber,
        String brand,
        String model
) {
}
