package com.example.backend.service;

import com.example.backend.dto.VehicleRequest;
import com.example.backend.dto.VehicleResponse;
import com.example.backend.entity.Driver;
import com.example.backend.entity.LicenseExpiryStatus;
import com.example.backend.entity.Vehicle;
import com.example.backend.entity.VehicleStatus;
import com.example.backend.entity.VehicleType;
import com.example.backend.entity.VerificationStatus;
import com.example.backend.exception.DuplicateResourceException;
import com.example.backend.exception.ResourceNotFoundException;
import com.example.backend.repository.VehicleRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class VehicleServiceTest {

    @Mock
    private VehicleRepository vehicleRepository;

    @Mock
    private com.example.backend.repository.DriverRepository driverRepository;

    @Mock
    private com.example.backend.repository.VehicleDocumentRepository vehicleDocumentRepository;

    @Mock
    private com.example.backend.repository.MaintenanceRecordRepository maintenanceRecordRepository;

    @Mock
    private com.example.backend.storage.FileStorage fileStorage;

    @Mock
    private com.example.backend.util.ExpiryStatusCalculator expiryStatusCalculator;

    @InjectMocks
    private VehicleService vehicleService;

    private Vehicle vehicle;

    @BeforeEach
    void setUp() {
        vehicle = new Vehicle("DHAKA-METRO-GA-11-2233", "Toyota", "Hiace", "Stark Logistics", VehicleType.VAN, VehicleStatus.ACTIVE);
        vehicle.setId(1L);
        vehicle.setCreatedAt(Instant.now());
        vehicle.setUpdatedAt(Instant.now());
    }

    @Test
    void getAllVehicles_shouldReturnListOfVehicleResponse() {
        when(vehicleRepository.findAll()).thenReturn(List.of(vehicle));

        List<VehicleResponse> result = vehicleService.getAllVehicles();

        assertThat(result).hasSize(1);
        VehicleResponse first = result.get(0);
        assertThat(first.id()).isEqualTo(1L);
        assertThat(first.vehicleNumber()).isEqualTo("DHAKA-METRO-GA-11-2233");
        assertThat(first.company()).isEqualTo("Stark Logistics");
        assertThat(first.vehicleType()).isEqualTo(VehicleType.VAN);
        assertThat(first.status()).isEqualTo(VehicleStatus.ACTIVE);
    }

    @Test
    void getAllVehicles_whenEmpty_shouldReturnEmptyList() {
        when(vehicleRepository.findAll()).thenReturn(List.of());

        List<VehicleResponse> result = vehicleService.getAllVehicles();

        assertThat(result).isEmpty();
    }

    @Test
    void getVehicleById_success() {
        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle));

        VehicleResponse response = vehicleService.getVehicleById(1L);

        assertThat(response.id()).isEqualTo(1L);
        assertThat(response.brand()).isEqualTo("Toyota");
        assertThat(response.company()).isEqualTo("Stark Logistics");
    }

    @Test
    void getVehicleById_includesDriverDetailsAndRedactsPrivateFields() {
        Driver driver = new Driver();
        driver.setId(3L);
        driver.setFullName("Rahim Uddin");
        driver.setPhone("+8801700000000");
        driver.setEmail("rahim@example.com");
        driver.setProfilePictureUrl("https://example.com/rahim.png");
        driver.setLicenseNumber("DL-12345");
        driver.setLicenseExpiryDate(LocalDate.of(2027, 5, 20));
        driver.setDateOfBirth(LocalDate.of(1990, 1, 2));
        driver.setAddress("Dhaka");
        driver.setVerificationStatus(VerificationStatus.VERIFIED);
        vehicle.setDriver(driver);

        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle));
        when(expiryStatusCalculator.calculateStatus(LocalDate.of(2027, 5, 20)))
                .thenReturn(LicenseExpiryStatus.VALID);

        VehicleResponse privileged = vehicleService.getVehicleById(1L, true);
        assertThat(privileged.driver().fullName()).isEqualTo("Rahim Uddin");
        assertThat(privileged.driver().licenseExpiryDate()).isEqualTo(LocalDate.of(2027, 5, 20));
        assertThat(privileged.driver().licenseExpiryStatus()).isEqualTo(LicenseExpiryStatus.VALID);
        assertThat(privileged.driver().verificationStatus()).isEqualTo(VerificationStatus.VERIFIED);
        assertThat(privileged.driver().licenseNumber()).isEqualTo("DL-12345");
        assertThat(privileged.driver().dateOfBirth()).isEqualTo(LocalDate.of(1990, 1, 2));
        assertThat(privileged.driver().address()).isEqualTo("Dhaka");

        VehicleResponse restricted = vehicleService.getVehicleById(1L, false);
        assertThat(restricted.driver().fullName()).isEqualTo("Rahim Uddin");
        assertThat(restricted.driver().licenseExpiryStatus()).isEqualTo(LicenseExpiryStatus.VALID);
        assertThat(restricted.driver().licenseNumber()).isNull();
        assertThat(restricted.driver().dateOfBirth()).isNull();
        assertThat(restricted.driver().address()).isNull();
    }

    @Test
    void getVehicleById_notFound_shouldThrowResourceNotFoundException() {
        when(vehicleRepository.findById(99L)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> vehicleService.getVehicleById(99L))
                .isInstanceOf(ResourceNotFoundException.class)
                .hasMessageContaining("Vehicle not found with id 99");
    }

    @Test
    void createVehicle_success_withExplicitStatus() {
        VehicleRequest request = new VehicleRequest(
                "dhaka-metro-ga-11-2233",
                "Toyota",
                "Hiace",
                "Stark Logistics",
                VehicleType.VAN,
                VehicleStatus.MAINTENANCE
        );

        when(vehicleRepository.existsByVehicleNumberIgnoreCase("DHAKA-METRO-GA-11-2233")).thenReturn(false);
        when(vehicleRepository.save(any(Vehicle.class))).thenAnswer(invocation -> {
            Vehicle v = invocation.getArgument(0);
            v.setId(1L);
            v.setCreatedAt(Instant.now());
            v.setUpdatedAt(Instant.now());
            return v;
        });

        VehicleResponse response = vehicleService.createVehicle(request);

        assertThat(response.id()).isEqualTo(1L);
        assertThat(response.vehicleNumber()).isEqualTo("DHAKA-METRO-GA-11-2233");
        assertThat(response.status()).isEqualTo(VehicleStatus.MAINTENANCE);
        assertThat(response.company()).isEqualTo("Stark Logistics");
    }

    @Test
    void createVehicle_success_withDefaultStatus() {
        VehicleRequest request = new VehicleRequest(
                "dhaka-metro-ga-11-2233",
                "Toyota",
                "Hiace",
                "Stark Logistics",
                VehicleType.VAN,
                null
        );

        when(vehicleRepository.existsByVehicleNumberIgnoreCase("DHAKA-METRO-GA-11-2233")).thenReturn(false);
        when(vehicleRepository.save(any(Vehicle.class))).thenAnswer(invocation -> {
            Vehicle v = invocation.getArgument(0);
            v.setId(1L);
            v.setCreatedAt(Instant.now());
            v.setUpdatedAt(Instant.now());
            return v;
        });

        VehicleResponse response = vehicleService.createVehicle(request);

        assertThat(response.id()).isEqualTo(1L);
        assertThat(response.status()).isEqualTo(VehicleStatus.ACTIVE);
    }

    @Test
    void createVehicle_duplicateVehicleNumber_shouldThrowDuplicateResourceException() {
        VehicleRequest request = new VehicleRequest(
                "DHAKA-METRO-GA-11-2233",
                "Toyota",
                "Hiace",
                "Stark Logistics",
                VehicleType.VAN,
                VehicleStatus.ACTIVE
        );

        when(vehicleRepository.existsByVehicleNumberIgnoreCase("DHAKA-METRO-GA-11-2233")).thenReturn(true);

        assertThatThrownBy(() -> vehicleService.createVehicle(request))
                .isInstanceOf(DuplicateResourceException.class)
                .hasMessageContaining("already exists");
    }

    @Test
    void updateVehicle_success_sameNumber() {
        VehicleRequest request = new VehicleRequest(
                "DHAKA-METRO-GA-11-2233",
                "Toyota Updated",
                "Hiace Deluxe",
                "Stark Corp",
                VehicleType.VAN,
                VehicleStatus.INACTIVE
        );

        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle));
        when(vehicleRepository.existsByVehicleNumberIgnoreCaseAndIdNot("DHAKA-METRO-GA-11-2233", 1L)).thenReturn(false);
        when(vehicleRepository.save(any(Vehicle.class))).thenAnswer(invocation -> invocation.getArgument(0));

        VehicleResponse response = vehicleService.updateVehicle(1L, request);

        assertThat(response.brand()).isEqualTo("Toyota Updated");
        assertThat(response.model()).isEqualTo("Hiace Deluxe");
        assertThat(response.company()).isEqualTo("Stark Corp");
        assertThat(response.status()).isEqualTo(VehicleStatus.INACTIVE);
    }

    @Test
    void updateVehicle_duplicateFromOtherVehicle_shouldThrowDuplicateResourceException() {
        VehicleRequest request = new VehicleRequest(
                "DHAKA-METRO-BA-99-9999",
                "Toyota",
                "Hiace",
                "Stark Corp",
                VehicleType.VAN,
                VehicleStatus.ACTIVE
        );

        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle));
        when(vehicleRepository.existsByVehicleNumberIgnoreCaseAndIdNot("DHAKA-METRO-BA-99-9999", 1L)).thenReturn(true);

        assertThatThrownBy(() -> vehicleService.updateVehicle(1L, request))
                .isInstanceOf(DuplicateResourceException.class)
                .hasMessageContaining("already used by another vehicle");
    }

    @Test
    void getVehicles_pagedWithAlertCounts() {
        org.springframework.data.domain.Page<Vehicle> page = new org.springframework.data.domain.PageImpl<>(
                List.of(vehicle),
                org.springframework.data.domain.PageRequest.of(0, 10),
                1
        );
        when(vehicleRepository.findAll(any(org.springframework.data.jpa.domain.Specification.class), any(org.springframework.data.domain.Pageable.class)))
                .thenReturn(page);
        when(expiryStatusCalculator.getToday()).thenReturn(java.time.LocalDate.of(2026, 11, 26));
        when(expiryStatusCalculator.getWarningThreshold()).thenReturn(java.time.LocalDate.of(2026, 12, 26));
        when(vehicleDocumentRepository.getAlertCountsForVehicleIds(any(), any(), any()))
                .thenReturn(List.<Object[]>of(new Object[]{1L, 2L, 1L}));

        com.example.backend.dto.PagedResponse<VehicleResponse> result = vehicleService.getVehicles(
                null, null, null, null, null, null,
                org.springframework.data.domain.PageRequest.of(0, 10)
        );

        assertThat(result.content()).hasSize(1);
        VehicleResponse res = result.content().get(0);
        assertThat(res.id()).isEqualTo(1L);
        assertThat(res.expiredDocumentCount()).isEqualTo(2L);
        assertThat(res.expiringSoonDocumentCount()).isEqualTo(1L);
    }

    @Test
    void updateVehicleStatus_noOpWhenSameStatus() {
        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle));

        VehicleResponse response = vehicleService.updateVehicleStatus(1L, VehicleStatus.ACTIVE);

        assertThat(response.status()).isEqualTo(VehicleStatus.ACTIVE);
        verify(vehicleRepository, never()).save(any());
    }

    @Test
    void updateVehicleStatus_inactiveClearsDriver() {
        com.example.backend.entity.Driver driver = new com.example.backend.entity.Driver();
        driver.setId(5L);
        vehicle.setDriver(driver);
        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle));
        when(vehicleRepository.save(any(Vehicle.class))).thenAnswer(i -> i.getArgument(0));

        VehicleResponse response = vehicleService.updateVehicleStatus(1L, VehicleStatus.INACTIVE);

        assertThat(response.status()).isEqualTo(VehicleStatus.INACTIVE);
        assertThat(vehicle.getDriver()).isNull();
        verify(vehicleRepository).save(vehicle);
    }

    @Test
    void deleteVehicle_success() {
        when(vehicleRepository.existsById(1L)).thenReturn(true);
        doNothing().when(maintenanceRecordRepository).deleteByVehicleId(1L);
        when(vehicleDocumentRepository.findByVehicleId(1L)).thenReturn(List.of());
        doNothing().when(vehicleRepository).deleteById(1L);

        vehicleService.deleteVehicle(1L);

        verify(maintenanceRecordRepository).deleteByVehicleId(1L);
        verify(vehicleRepository).deleteById(1L);
    }

    @Test
    void deleteVehicle_notFound_shouldThrowResourceNotFoundException() {
        when(vehicleRepository.existsById(99L)).thenReturn(false);

        assertThatThrownBy(() -> vehicleService.deleteVehicle(99L))
                .isInstanceOf(ResourceNotFoundException.class)
                .hasMessageContaining("Vehicle not found with id 99");

        verify(vehicleRepository, never()).deleteById(any());
    }
}
