package com.example.backend.service;

import com.example.backend.dto.DashboardSummaryResponse;
import com.example.backend.dto.DocumentResponse;
import com.example.backend.dto.MaintenanceResponse;
import com.example.backend.entity.MaintenanceRecord;
import com.example.backend.entity.VehicleDocument;
import com.example.backend.entity.VehicleStatus;
import com.example.backend.entity.VerificationStatus;
import com.example.backend.repository.DriverRepository;
import com.example.backend.repository.MaintenanceRecordRepository;
import com.example.backend.repository.VehicleDocumentRepository;
import com.example.backend.repository.VehicleRepository;
import com.example.backend.util.ExpiryStatusCalculator;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.YearMonth;
import java.time.format.DateTimeFormatter;
import java.util.*;

@Service
public class DashboardService {

    private static final DateTimeFormatter MONTH_FORMATTER = DateTimeFormatter.ofPattern("uuuu-MM");

    private final VehicleRepository vehicleRepository;
    private final DriverRepository driverRepository;
    private final VehicleDocumentRepository vehicleDocumentRepository;
    private final MaintenanceRecordRepository maintenanceRecordRepository;
    private final VehicleDocumentService vehicleDocumentService;
    private final ExpiryStatusCalculator expiryStatusCalculator;

    public DashboardService(VehicleRepository vehicleRepository,
                            DriverRepository driverRepository,
                            VehicleDocumentRepository vehicleDocumentRepository,
                            MaintenanceRecordRepository maintenanceRecordRepository,
                            VehicleDocumentService vehicleDocumentService,
                            ExpiryStatusCalculator expiryStatusCalculator) {
        this.vehicleRepository = vehicleRepository;
        this.driverRepository = driverRepository;
        this.vehicleDocumentRepository = vehicleDocumentRepository;
        this.maintenanceRecordRepository = maintenanceRecordRepository;
        this.vehicleDocumentService = vehicleDocumentService;
        this.expiryStatusCalculator = expiryStatusCalculator;
    }

    @Transactional(readOnly = true)
    public DashboardSummaryResponse getSummary() {
        LocalDate today = expiryStatusCalculator.getToday();
        LocalDate warningThreshold = expiryStatusCalculator.getWarningThreshold();
        LocalDate startOfMonth = expiryStatusCalculator.getStartOfMonth();
        LocalDate endOfMonth = expiryStatusCalculator.getEndOfMonth();
        LocalDate startOf6Months = expiryStatusCalculator.getStartOfMonthsAgo(5);
        LocalDate endOf6Months = endOfMonth;

        // 1. Vehicles
        long totalVehicles = vehicleRepository.count();
        List<Object[]> vehicleStatusCounts = vehicleRepository.getVehicleStatusCounts();
        Map<VehicleStatus, Long> vehicleMap = new EnumMap<>(VehicleStatus.class);
        if (vehicleStatusCounts != null) {
            for (Object[] row : vehicleStatusCounts) {
                if (row != null && row.length >= 2 && row[0] instanceof VehicleStatus status && row[1] instanceof Number count) {
                    vehicleMap.put(status, count.longValue());
                }
            }
        }
        DashboardSummaryResponse.VehiclesSummary vehiclesSummary = new DashboardSummaryResponse.VehiclesSummary(
                totalVehicles,
                vehicleMap.getOrDefault(VehicleStatus.ACTIVE, 0L),
                vehicleMap.getOrDefault(VehicleStatus.INACTIVE, 0L),
                vehicleMap.getOrDefault(VehicleStatus.MAINTENANCE, 0L)
        );

        // 2. Drivers
        long totalDrivers = driverRepository.count();
        List<Object[]> driverStatusCounts = driverRepository.getDriverStatusCounts();
        Map<VerificationStatus, Long> driverMap = new EnumMap<>(VerificationStatus.class);
        if (driverStatusCounts != null) {
            for (Object[] row : driverStatusCounts) {
                if (row != null && row.length >= 2 && row[0] instanceof VerificationStatus status && row[1] instanceof Number count) {
                    driverMap.put(status, count.longValue());
                }
            }
        }
        long assignedDrivers = vehicleRepository.countByDriverIsNotNull();
        long availableDrivers = driverRepository.countAvailableDrivers(today);

        DashboardSummaryResponse.DriversSummary driversSummary = new DashboardSummaryResponse.DriversSummary(
                totalDrivers,
                driverMap.getOrDefault(VerificationStatus.VERIFIED, 0L),
                driverMap.getOrDefault(VerificationStatus.PENDING, 0L),
                driverMap.getOrDefault(VerificationStatus.REJECTED, 0L),
                driverMap.getOrDefault(VerificationStatus.INCOMPLETE, 0L),
                assignedDrivers,
                availableDrivers
        );

        // 3. Documents
        List<Object[]> docStats = vehicleDocumentRepository.getDocumentDashboardStats(today, warningThreshold);
        long totalDocs = 0L;
        long noExpiryDocs = 0L;
        long expiredDocs = 0L;
        long expiringSoonDocs = 0L;
        long validDocs = 0L;

        if (docStats != null && !docStats.isEmpty() && docStats.get(0) != null) {
            Object[] row = docStats.get(0);
            totalDocs = row[0] instanceof Number ? ((Number) row[0]).longValue() : 0L;
            noExpiryDocs = row[1] instanceof Number ? ((Number) row[1]).longValue() : 0L;
            expiredDocs = row[2] instanceof Number ? ((Number) row[2]).longValue() : 0L;
            expiringSoonDocs = row[3] instanceof Number ? ((Number) row[3]).longValue() : 0L;
            validDocs = row[4] instanceof Number ? ((Number) row[4]).longValue() : 0L;
        }

        DashboardSummaryResponse.DocumentsSummary documentsSummary = new DashboardSummaryResponse.DocumentsSummary(
                totalDocs,
                validDocs,
                expiringSoonDocs,
                expiredDocs,
                noExpiryDocs,
                expiryStatusCalculator.getWarningDays()
        );

        // 4. Maintenance
        List<Object[]> totalMaint = maintenanceRecordRepository.getTotalMaintenanceSummary();
        long totalMaintRecords = 0L;
        BigDecimal totalMaintCost = BigDecimal.ZERO.setScale(2, RoundingMode.HALF_UP);
        if (totalMaint != null && !totalMaint.isEmpty() && totalMaint.get(0) != null) {
            Object[] row = totalMaint.get(0);
            totalMaintRecords = row[0] instanceof Number ? ((Number) row[0]).longValue() : 0L;
            if (row[1] instanceof BigDecimal bd) {
                totalMaintCost = bd.setScale(2, RoundingMode.HALF_UP);
            } else if (row[1] instanceof Number num) {
                totalMaintCost = BigDecimal.valueOf(num.doubleValue()).setScale(2, RoundingMode.HALF_UP);
            }
        }

        List<Object[]> thisMonthMaint = maintenanceRecordRepository.getThisMonthMaintenanceSummary(startOfMonth, endOfMonth);
        long recordsThisMonth = 0L;
        BigDecimal costThisMonth = BigDecimal.ZERO.setScale(2, RoundingMode.HALF_UP);
        if (thisMonthMaint != null && !thisMonthMaint.isEmpty() && thisMonthMaint.get(0) != null) {
            Object[] row = thisMonthMaint.get(0);
            recordsThisMonth = row[0] instanceof Number ? ((Number) row[0]).longValue() : 0L;
            if (row[1] instanceof BigDecimal bd) {
                costThisMonth = bd.setScale(2, RoundingMode.HALF_UP);
            } else if (row[1] instanceof Number num) {
                costThisMonth = BigDecimal.valueOf(num.doubleValue()).setScale(2, RoundingMode.HALF_UP);
            }
        }

        // Monthly stats for exactly 6 months
        List<Object[]> monthlyStatsRows = maintenanceRecordRepository.getMonthlyMaintenanceStats(startOf6Months, endOf6Months);
        Map<YearMonth, DashboardSummaryResponse.MonthlyMaintenance> monthlyMap = new HashMap<>();
        if (monthlyStatsRows != null) {
            for (Object[] row : monthlyStatsRows) {
                if (row != null && row.length >= 4 && row[0] instanceof Number yearNum && row[1] instanceof Number monthNum) {
                    YearMonth ym = YearMonth.of(yearNum.intValue(), monthNum.intValue());
                    long c = row[2] instanceof Number ? ((Number) row[2]).longValue() : 0L;
                    BigDecimal cost = BigDecimal.ZERO.setScale(2, RoundingMode.HALF_UP);
                    if (row[3] instanceof BigDecimal bd) {
                        cost = bd.setScale(2, RoundingMode.HALF_UP);
                    } else if (row[3] instanceof Number n) {
                        cost = BigDecimal.valueOf(n.doubleValue()).setScale(2, RoundingMode.HALF_UP);
                    }
                    monthlyMap.put(ym, new DashboardSummaryResponse.MonthlyMaintenance(ym.format(MONTH_FORMATTER), c, cost));
                }
            }
        }

        List<DashboardSummaryResponse.MonthlyMaintenance> monthlyList = new ArrayList<>(6);
        YearMonth currentYm = YearMonth.from(today);
        for (int i = 5; i >= 0; i--) {
            YearMonth targetMonth = currentYm.minusMonths(i);
            DashboardSummaryResponse.MonthlyMaintenance entry = monthlyMap.get(targetMonth);
            if (entry != null) {
                monthlyList.add(entry);
            } else {
                monthlyList.add(new DashboardSummaryResponse.MonthlyMaintenance(
                        targetMonth.format(MONTH_FORMATTER), 0L, BigDecimal.ZERO.setScale(2, RoundingMode.HALF_UP)
                ));
            }
        }

        DashboardSummaryResponse.MaintenanceStats maintenanceStats = new DashboardSummaryResponse.MaintenanceStats(
                totalMaintRecords,
                recordsThisMonth,
                costThisMonth,
                totalMaintCost,
                monthlyList
        );

        // 5. Recent maintenance (limit 5)
        List<MaintenanceRecord> recentMaintRecords = maintenanceRecordRepository.findTop5ByOrderByServiceDateDescIdDesc();
        List<MaintenanceResponse> recentMaintenance = recentMaintRecords != null
                ? recentMaintRecords.stream().map(MaintenanceResponse::fromEntity).toList()
                : List.of();

        // 6. Expiring documents (limit 5)
        List<VehicleDocument> expiringDocEntities = vehicleDocumentRepository
                .findTop5ByExpiryDateLessThanEqualAndExpiryDateIsNotNullOrderByExpiryDateAscIdAsc(warningThreshold);
        List<DocumentResponse> expiringDocuments = expiringDocEntities != null
                ? expiringDocEntities.stream().map(vehicleDocumentService::toResponse).toList()
                : List.of();

        return new DashboardSummaryResponse(
                vehiclesSummary,
                driversSummary,
                documentsSummary,
                maintenanceStats,
                recentMaintenance,
                expiringDocuments
        );
    }
}
