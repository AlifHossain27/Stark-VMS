package com.example.backend.dto;

import java.math.BigDecimal;
import java.time.LocalDate;

public record MaintenanceSummaryResponse(
        long recordCount,
        BigDecimal totalCost,
        LocalDate lastServiceDate
) {
}
