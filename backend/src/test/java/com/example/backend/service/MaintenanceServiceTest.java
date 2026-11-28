package com.example.backend.service;

import com.example.backend.dto.MaintenanceRequest;
import com.example.backend.dto.MaintenanceResponse;
import com.example.backend.dto.MaintenanceSummaryResponse;
import com.example.backend.dto.PagedResponse;
import com.example.backend.entity.MaintenanceRecord;
import com.example.backend.entity.MaintenanceType;
import com.example.backend.entity.Vehicle;
import com.example.backend.entity.VehicleStatus;
import com.example.backend.entity.VehicleType;
import com.example.backend.exception.BadRequestException;
import com.example.backend.exception.ResourceNotFoundException;
import com.example.backend.repository.MaintenanceRecordRepository;
import com.example.backend.repository.VehicleRepository;
import com.example.backend.util.ExpiryStatusCalculator;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class MaintenanceServiceTest {

    @Mock
    private MaintenanceRecordRepository maintenanceRecordRepository;

    @Mock
    private VehicleRepository vehicleRepository;

    @Mock
    private ExpiryStatusCalculator expiryStatusCalculator;

    @InjectMocks
    private MaintenanceService maintenanceService;

    private Vehicle vehicle;
    private MaintenanceRecord record;
    private LocalDate today;

    @BeforeEach
    void setUp() {
        today = LocalDate.of(2026, 11, 26);
        lenient().when(expiryStatusCalculator.getToday()).thenReturn(today);

        vehicle = new Vehicle("DHAKA-METRO-GA-11-2233", "Toyota", "Hiace", "Stark Logistics", VehicleType.VAN, VehicleStatus.ACTIVE);
        vehicle.setId(1L);

        record = new MaintenanceRecord(vehicle, today.minusDays(5), MaintenanceType.OIL_CHANGE, new BigDecimal("4500.00"), "Rahim Workshop", "Regular oil change");
        record.setId(10L);
        record.setCreatedAt(Instant.now());
        record.setUpdatedAt(Instant.now());
    }

    @Test
    void createRecord_success() {
        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle));
        when(maintenanceRecordRepository.save(any(MaintenanceRecord.class))).thenReturn(record);

        MaintenanceRequest request = new MaintenanceRequest(
                today.minusDays(5), MaintenanceType.OIL_CHANGE, new BigDecimal("4500.00"), "Rahim Workshop", "Regular oil change"
        );

        MaintenanceResponse response = maintenanceService.createRecord(1L, request);
        assertThat(response.id()).isEqualTo(10L);
        assertThat(response.cost()).isEqualByComparingTo("4500.00");
        assertThat(response.workshop()).isEqualTo("Rahim Workshop");
    }

    @Test
    void createRecord_futureDate_throwsBadRequest() {
        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle));

        MaintenanceRequest request = new MaintenanceRequest(
                today.plusDays(1), MaintenanceType.OIL_CHANGE, new BigDecimal("4500.00"), "Rahim Workshop", null
        );

        assertThatThrownBy(() -> maintenanceService.createRecord(1L, request))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("future");
    }

    @Test
    void createRecord_negativeCost_throwsBadRequest() {
        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle));

        MaintenanceRequest request = new MaintenanceRequest(
                today, MaintenanceType.OIL_CHANGE, new BigDecimal("-10.00"), "Rahim Workshop", null
        );

        assertThatThrownBy(() -> maintenanceService.createRecord(1L, request))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining(">= 0");
    }

    @Test
    void createRecord_moreThanTwoDecimals_throwsBadRequest() {
        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle));

        MaintenanceRequest request = new MaintenanceRequest(
                today, MaintenanceType.OIL_CHANGE, new BigDecimal("4500.555"), "Rahim Workshop", null
        );

        assertThatThrownBy(() -> maintenanceService.createRecord(1L, request))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("decimal places");
    }

    @Test
    void createRecord_tooManyIntegerDigits_throwsBadRequest() {
        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle));

        MaintenanceRequest request = new MaintenanceRequest(
                today, MaintenanceType.OIL_CHANGE, new BigDecimal("123456789012.00"), "Rahim Workshop", null
        );

        assertThatThrownBy(() -> maintenanceService.createRecord(1L, request))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("integer digits");
    }

    @Test
    void getMaintenanceHistory_success() {
        when(vehicleRepository.existsById(1L)).thenReturn(true);
        Page<MaintenanceRecord> page = new PageImpl<>(List.of(record), PageRequest.of(0, 10), 1);
        when(maintenanceRecordRepository.findAll(any(Specification.class), any(Pageable.class))).thenReturn(page);

        PagedResponse<MaintenanceResponse> response = maintenanceService.getMaintenanceHistory(
                1L, null, null, null, PageRequest.of(0, 10)
        );

        assertThat(response.content()).hasSize(1);
        assertThat(response.totalElements()).isEqualTo(1);
    }

    @Test
    void getMaintenanceHistory_fromAfterTo_throwsBadRequest() {
        when(vehicleRepository.existsById(1L)).thenReturn(true);

        assertThatThrownBy(() -> maintenanceService.getMaintenanceHistory(
                1L, null, today.plusDays(5), today, PageRequest.of(0, 10)
        ))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("cannot be after");
    }

    @Test
    void getSummary_withRecords() {
        when(vehicleRepository.existsById(1L)).thenReturn(true);
        when(maintenanceRecordRepository.getVehicleMaintenanceSummary(1L))
                .thenReturn(List.<Object[]>of(new Object[]{5L, new BigDecimal("48250.00"), today.minusDays(2)}));

        MaintenanceSummaryResponse summary = maintenanceService.getSummary(1L);
        assertThat(summary.recordCount()).isEqualTo(5L);
        assertThat(summary.totalCost()).isEqualByComparingTo("48250.00");
        assertThat(summary.lastServiceDate()).isEqualTo(today.minusDays(2));
    }

    @Test
    void getSummary_noRecords_returnsZeros() {
        when(vehicleRepository.existsById(1L)).thenReturn(true);
        when(maintenanceRecordRepository.getVehicleMaintenanceSummary(1L))
                .thenReturn(List.of());

        MaintenanceSummaryResponse summary = maintenanceService.getSummary(1L);
        assertThat(summary.recordCount()).isEqualTo(0L);
        assertThat(summary.totalCost()).isEqualByComparingTo("0.00");
        assertThat(summary.lastServiceDate()).isNull();
    }

    @Test
    void deleteRecord_success() {
        when(vehicleRepository.existsById(1L)).thenReturn(true);
        when(maintenanceRecordRepository.findByIdAndVehicleId(10L, 1L)).thenReturn(Optional.of(record));

        maintenanceService.deleteRecord(1L, 10L);
        verify(maintenanceRecordRepository).delete(record);
    }

    @Test
    void deleteRecord_notFound_throwsNotFound() {
        when(vehicleRepository.existsById(1L)).thenReturn(true);
        when(maintenanceRecordRepository.findByIdAndVehicleId(99L, 1L)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> maintenanceService.deleteRecord(1L, 99L))
                .isInstanceOf(ResourceNotFoundException.class);
    }
}
