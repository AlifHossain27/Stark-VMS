package com.example.backend.dto;

import com.example.backend.entity.MaintenanceRecord;
import com.example.backend.entity.MaintenanceType;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Instant;
import java.time.LocalDate;

public record MaintenanceResponse(
        Long id,
        Long vehicleId,
        String vehicleNumber,
        LocalDate serviceDate,
        MaintenanceType maintenanceType,
        BigDecimal cost,
        String workshop,
        String notes,
        Instant createdAt,
        Instant updatedAt
) {
    public static MaintenanceResponse fromEntity(MaintenanceRecord record) {
        BigDecimal formattedCost = record.getCost() != null
                ? record.getCost().setScale(2, RoundingMode.HALF_UP)
                : BigDecimal.ZERO.setScale(2, RoundingMode.HALF_UP);

        return new MaintenanceResponse(
                record.getId(),
                record.getVehicle().getId(),
                record.getVehicle().getVehicleNumber(),
                record.getServiceDate(),
                record.getMaintenanceType(),
                formattedCost,
                record.getWorkshop(),
                record.getNotes(),
                record.getCreatedAt(),
                record.getUpdatedAt()
        );
    }
}
