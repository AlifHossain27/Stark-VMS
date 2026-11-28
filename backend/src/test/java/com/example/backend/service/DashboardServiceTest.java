package com.example.backend.service;

import com.example.backend.dto.DashboardSummaryResponse;
import com.example.backend.dto.DocumentResponse;
import com.example.backend.entity.*;
import com.example.backend.repository.DriverRepository;
import com.example.backend.repository.MaintenanceRecordRepository;
import com.example.backend.repository.VehicleDocumentRepository;
import com.example.backend.repository.VehicleRepository;
import com.example.backend.util.ExpiryStatusCalculator;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class DashboardServiceTest {

    @Mock
    private VehicleRepository vehicleRepository;

    @Mock
    private DriverRepository driverRepository;

    @Mock
    private VehicleDocumentRepository vehicleDocumentRepository;

    @Mock
    private MaintenanceRecordRepository maintenanceRecordRepository;

    @Mock
    private VehicleDocumentService vehicleDocumentService;

    @Mock
    private ExpiryStatusCalculator expiryStatusCalculator;

    @InjectMocks
    private DashboardService dashboardService;

    private LocalDate today;
    private LocalDate warningThreshold;
    private LocalDate startOfMonth;
    private LocalDate endOfMonth;
    private LocalDate startOf6Months;

    @BeforeEach
    void setUp() {
        today = LocalDate.of(2026, 11, 26);
        warningThreshold = today.plusDays(30);
        startOfMonth = today.withDayOfMonth(1);
        endOfMonth = today.withDayOfMonth(today.lengthOfMonth());
        startOf6Months = today.minusMonths(5).withDayOfMonth(1);

        when(expiryStatusCalculator.getToday()).thenReturn(today);
        when(expiryStatusCalculator.getWarningThreshold()).thenReturn(warningThreshold);
        when(expiryStatusCalculator.getStartOfMonth()).thenReturn(startOfMonth);
        when(expiryStatusCalculator.getEndOfMonth()).thenReturn(endOfMonth);
        when(expiryStatusCalculator.getStartOfMonthsAgo(5)).thenReturn(startOf6Months);
        when(expiryStatusCalculator.getWarningDays()).thenReturn(30);
    }

    @Test
    void getSummary_withPopulatedData() {
        // Vehicles
        when(vehicleRepository.count()).thenReturn(42L);
        when(vehicleRepository.getVehicleStatusCounts()).thenReturn(List.<Object[]>of(
                new Object[]{VehicleStatus.ACTIVE, 30L},
                new Object[]{VehicleStatus.INACTIVE, 5L},
                new Object[]{VehicleStatus.MAINTENANCE, 7L}
        ));

        // Drivers
        when(driverRepository.count()).thenReturn(20L);
        when(driverRepository.getDriverStatusCounts()).thenReturn(List.<Object[]>of(
                new Object[]{VerificationStatus.VERIFIED, 15L},
                new Object[]{VerificationStatus.PENDING, 3L},
                new Object[]{VerificationStatus.REJECTED, 1L},
                new Object[]{VerificationStatus.INCOMPLETE, 1L}
        ));
        when(vehicleRepository.countByDriverIsNotNull()).thenReturn(12L);
        when(driverRepository.countAvailableDrivers(today)).thenReturn(3L);

        // Documents: total, noExpiry, expired, expiringSoon, valid
        when(vehicleDocumentRepository.getDocumentDashboardStats(today, warningThreshold)).thenReturn(List.<Object[]>of(
                new Object[]{96L, 2L, 5L, 9L, 80L}
        ));

        // Maintenance
        when(maintenanceRecordRepository.getTotalMaintenanceSummary()).thenReturn(List.<Object[]>of(
                new Object[]{120L, new BigDecimal("412300.50")}
        ));
        when(maintenanceRecordRepository.getThisMonthMaintenanceSummary(startOfMonth, endOfMonth)).thenReturn(List.<Object[]>of(
                new Object[]{6L, new BigDecimal("18500.00")}
        ));

        // Monthly stats: June, August, November
        when(maintenanceRecordRepository.getMonthlyMaintenanceStats(startOf6Months, endOfMonth)).thenReturn(List.<Object[]>of(
                new Object[]{2026, 6, 4L, new BigDecimal("9200.00")},
                new Object[]{2026, 8, 2L, new BigDecimal("5000.00")},
                new Object[]{2026, 11, 6L, new BigDecimal("18500.00")}
        ));

        DashboardSummaryResponse response = dashboardService.getSummary();

        // Check vehicles
        assertThat(response.vehicles().total()).isEqualTo(42L);
        assertThat(response.vehicles().active()).isEqualTo(30L);
        assertThat(response.vehicles().inactive()).isEqualTo(5L);
        assertThat(response.vehicles().maintenance()).isEqualTo(7L);

        // Check drivers
        assertThat(response.drivers().total()).isEqualTo(20L);
        assertThat(response.drivers().verified()).isEqualTo(15L);
        assertThat(response.drivers().pending()).isEqualTo(3L);
        assertThat(response.drivers().rejected()).isEqualTo(1L);
        assertThat(response.drivers().incomplete()).isEqualTo(1L);
        assertThat(response.drivers().assigned()).isEqualTo(12L);
        assertThat(response.drivers().available()).isEqualTo(3L);

        // Check documents
        assertThat(response.documents().total()).isEqualTo(96L);
        assertThat(response.documents().valid()).isEqualTo(80L);
        assertThat(response.documents().expiringSoon()).isEqualTo(9L);
        assertThat(response.documents().expired()).isEqualTo(5L);
        assertThat(response.documents().noExpiry()).isEqualTo(2L);
        assertThat(response.documents().expiringSoonDays()).isEqualTo(30);

        // Check maintenance stats
        assertThat(response.maintenance().totalRecords()).isEqualTo(120L);
        assertThat(response.maintenance().recordsThisMonth()).isEqualTo(6L);
        assertThat(response.maintenance().costThisMonth()).isEqualByComparingTo("18500.00");
        assertThat(response.maintenance().totalCost()).isEqualByComparingTo("412300.50");

        // Check exactly 6 monthly entries oldest first
        assertThat(response.maintenance().monthly()).hasSize(6);
        assertThat(response.maintenance().monthly().get(0).month()).isEqualTo("2026-06");
        assertThat(response.maintenance().monthly().get(0).count()).isEqualTo(4L);
        assertThat(response.maintenance().monthly().get(0).totalCost()).isEqualByComparingTo("9200.00");

        // Month with 0 records (July 2026)
        assertThat(response.maintenance().monthly().get(1).month()).isEqualTo("2026-07");
        assertThat(response.maintenance().monthly().get(1).count()).isEqualTo(0L);
        assertThat(response.maintenance().monthly().get(1).totalCost()).isEqualByComparingTo("0.00");

        // Month November 2026 (index 5)
        assertThat(response.maintenance().monthly().get(5).month()).isEqualTo("2026-11");
        assertThat(response.maintenance().monthly().get(5).count()).isEqualTo(6L);
        assertThat(response.maintenance().monthly().get(5).totalCost()).isEqualByComparingTo("18500.00");
    }

    @Test
    void getSummary_emptyDatabase_returnsZerosAndEmptyArrays() {
        when(vehicleRepository.count()).thenReturn(0L);
        when(vehicleRepository.getVehicleStatusCounts()).thenReturn(List.of());
        when(driverRepository.count()).thenReturn(0L);
        when(driverRepository.getDriverStatusCounts()).thenReturn(List.of());
        when(vehicleRepository.countByDriverIsNotNull()).thenReturn(0L);
        when(driverRepository.countAvailableDrivers(today)).thenReturn(0L);
        when(vehicleDocumentRepository.getDocumentDashboardStats(today, warningThreshold)).thenReturn(List.of());
        when(maintenanceRecordRepository.getTotalMaintenanceSummary()).thenReturn(List.of());
        when(maintenanceRecordRepository.getThisMonthMaintenanceSummary(startOfMonth, endOfMonth)).thenReturn(List.of());
        when(maintenanceRecordRepository.getMonthlyMaintenanceStats(startOf6Months, endOfMonth)).thenReturn(List.of());

        DashboardSummaryResponse response = dashboardService.getSummary();

        assertThat(response.vehicles().total()).isEqualTo(0L);
        assertThat(response.drivers().total()).isEqualTo(0L);
        assertThat(response.documents().total()).isEqualTo(0L);
        assertThat(response.maintenance().totalRecords()).isEqualTo(0L);
        assertThat(response.maintenance().totalCost()).isEqualByComparingTo("0.00");
        assertThat(response.maintenance().monthly()).hasSize(6);
        assertThat(response.maintenance().monthly()).allMatch(m -> m.count() == 0L && m.totalCost().compareTo(BigDecimal.ZERO) == 0);
        assertThat(response.recentMaintenance()).isEmpty();
        assertThat(response.expiringDocuments()).isEmpty();
    }
}
