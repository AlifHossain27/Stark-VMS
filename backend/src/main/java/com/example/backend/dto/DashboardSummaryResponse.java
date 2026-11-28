package com.example.backend.dto;

import java.math.BigDecimal;
import java.util.List;

public record DashboardSummaryResponse(
        VehiclesSummary vehicles,
        DriversSummary drivers,
        DocumentsSummary documents,
        MaintenanceStats maintenance,
        List<MaintenanceResponse> recentMaintenance,
        List<DocumentResponse> expiringDocuments
) {
    public record VehiclesSummary(
            long total,
            long active,
            long inactive,
            long maintenance
    ) {
    }

    public record DriversSummary(
            long total,
            long verified,
            long pending,
            long rejected,
            long incomplete,
            long assigned,
            long available
    ) {
    }

    public record DocumentsSummary(
            long total,
            long valid,
            long expiringSoon,
            long expired,
            long noExpiry,
            int expiringSoonDays
    ) {
    }

    public record MonthlyMaintenance(
            String month,
            long count,
            BigDecimal totalCost
    ) {
    }

    public record MaintenanceStats(
            long totalRecords,
            long recordsThisMonth,
            BigDecimal costThisMonth,
            BigDecimal totalCost,
            List<MonthlyMaintenance> monthly
    ) {
    }
}
