package com.example.backend.dto;

import com.example.backend.entity.Vehicle;
import com.example.backend.entity.VehicleStatus;
import com.example.backend.entity.VehicleType;
import com.example.backend.util.ExpiryStatusCalculator;

import java.time.Instant;

public record VehicleResponse(
        Long id,
        String vehicleNumber,
        String brand,
        String model,
        String company,
        VehicleType vehicleType,
        VehicleStatus status,
        DriverSummaryDto driver,
        long expiredDocumentCount,
        long expiringSoonDocumentCount,
        Instant createdAt,
        Instant updatedAt
) {
    public VehicleResponse(Long id, String vehicleNumber, String brand, String model, String company, VehicleType vehicleType, VehicleStatus status, Instant createdAt, Instant updatedAt) {
        this(id, vehicleNumber, brand, model, company, vehicleType, status, null, 0L, 0L, createdAt, updatedAt);
    }

    public static VehicleResponse fromEntity(Vehicle vehicle) {
        return fromEntity(vehicle, 0L, 0L);
    }

    public static VehicleResponse fromEntity(Vehicle vehicle, long expiredCount, long expiringSoonCount) {
        return fromEntity(vehicle, expiredCount, expiringSoonCount, null, false);
    }

    public static VehicleResponse fromEntity(
            Vehicle vehicle,
            long expiredCount,
            long expiringSoonCount,
            ExpiryStatusCalculator expiryStatusCalculator,
            boolean includePrivateDriverDetails
    ) {
        DriverSummaryDto driverDto = null;
        if (vehicle.getDriver() != null) {
            driverDto = DriverSummaryDto.fromEntity(
                    vehicle.getDriver(),
                    expiryStatusCalculator,
                    includePrivateDriverDetails
            );
        }
        return new VehicleResponse(
                vehicle.getId(),
                vehicle.getVehicleNumber(),
                vehicle.getBrand(),
                vehicle.getModel(),
                vehicle.getCompany(),
                vehicle.getVehicleType(),
                vehicle.getStatus(),
                driverDto,
                expiredCount,
                expiringSoonCount,
                vehicle.getCreatedAt(),
                vehicle.getUpdatedAt()
        );
    }
}
