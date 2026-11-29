package com.example.backend.service;

import com.example.backend.dto.AlertCountsResponse;
import com.example.backend.dto.AlertResponse;
import com.example.backend.dto.AlertType;
import com.example.backend.dto.DocumentResponse;
import com.example.backend.dto.PagedResponse;
import com.example.backend.entity.DocumentType;
import com.example.backend.entity.Driver;
import com.example.backend.entity.LicenseExpiryStatus;
import com.example.backend.entity.Role;
import com.example.backend.entity.User;
import com.example.backend.entity.Vehicle;
import com.example.backend.entity.VehicleDocument;
import com.example.backend.entity.VerificationStatus;
import com.example.backend.exception.BadRequestException;
import com.example.backend.repository.AlertRepository;
import com.example.backend.repository.DriverRepository;
import com.example.backend.repository.UserRepository;
import com.example.backend.repository.VehicleDocumentRepository;
import com.example.backend.repository.VehicleRepository;
import com.example.backend.util.ExpiryStatusCalculator;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.security.access.AccessDeniedException;

import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AlertServiceTest {

    @Mock
    private AlertRepository alertRepository;

    @Mock
    private VehicleDocumentRepository vehicleDocumentRepository;

    @Mock
    private DriverRepository driverRepository;

    @Mock
    private VehicleRepository vehicleRepository;

    @Mock
    private UserRepository userRepository;

    @Mock
    private VehicleDocumentService vehicleDocumentService;

    @Mock
    private ExpiryStatusCalculator expiryStatusCalculator;

    @InjectMocks
    private AlertService alertService;

    private final PageRequest pageable = PageRequest.of(0, 20, Sort.by("expiryDate").ascending());
    private final LocalDate today = LocalDate.of(2026, 11, 29);
    private final LocalDate warningEnd = today.plusDays(30);

    @BeforeEach
    void setUp() {
        User admin = new User("Admin", "admin@stark.com", "hash", Role.ADMIN);
        admin.setId(1L);
        lenient().when(userRepository.findByEmailIgnoreCase("admin@stark.com"))
                .thenReturn(Optional.of(admin));

        User driverUser = new User("Driver User", "driver@stark.com", "hash", Role.DRIVER);
        driverUser.setId(7L);
        lenient().when(userRepository.findByEmailIgnoreCase("driver@stark.com"))
                .thenReturn(Optional.of(driverUser));
        lenient().when(driverRepository.findByUserId(7L))
                .thenReturn(Optional.of(driver()));
        lenient().when(vehicleRepository.findByDriverUserId(7L))
                .thenReturn(Optional.of(assignedVehicle()));

        User regularUser = new User("Regular User", "user@stark.com", "hash", Role.USER);
        lenient().when(userRepository.findByEmailIgnoreCase("user@stark.com"))
                .thenReturn(Optional.of(regularUser));
    }

    @Test
    void getAlerts_mapsDocumentsAndDriverLicensesInRepositoryOrder() {
        when(expiryStatusCalculator.getToday()).thenReturn(today);
        when(expiryStatusCalculator.getWarningThreshold()).thenReturn(warningEnd);
        when(alertRepository.findReferences(
                eq(LicenseExpiryStatus.EXPIRED), eq(today), eq(warningEnd),
                isNull(), isNull(), eq("expiry_date"), eq("ASC"), eq(20), eq(0),
                isNull(), isNull()
        )).thenReturn(List.of(
                new AlertRepository.AlertReference(AlertType.DOCUMENT, 11L),
                new AlertRepository.AlertReference(AlertType.DRIVER_LICENSE, 5L)
        ));
        when(alertRepository.count(
                eq(LicenseExpiryStatus.EXPIRED), eq(today), eq(warningEnd),
                isNull(), isNull(), isNull(), isNull()
        )).thenReturn(2L);

        VehicleDocument document = new VehicleDocument();
        document.setId(11L);
        DocumentResponse documentResponse = new DocumentResponse(
                11L, 3L, "DHAKA-METRO-GA-11-2233", DocumentType.INSURANCE,
                "INS-2026", LocalDate.of(2026, 1, 1), today.minusDays(2),
                LicenseExpiryStatus.EXPIRED, null, "insurance.pdf", 2048L,
                "application/pdf", "https://utfs.io/f/insurance.pdf", "Admin",
                today.minusDays(10).atStartOfDay().toInstant(ZoneOffset.UTC),
                today.atStartOfDay().toInstant(ZoneOffset.UTC)
        );
        when(vehicleDocumentRepository.findAllWithRelationsByIdIn(List.of(11L)))
                .thenReturn(List.of(document));
        when(vehicleDocumentService.toResponse(document)).thenReturn(documentResponse);

        Driver driver = driver();
        when(driverRepository.findAllById(List.of(5L))).thenReturn(List.of(driver));
        Vehicle assignedVehicle = assignedVehicle();
        when(vehicleRepository.findAllByDriverIds(List.of(5L)))
                .thenReturn(List.of(assignedVehicle));
        when(expiryStatusCalculator.calculateStatus(driver.getLicenseExpiryDate()))
                .thenReturn(LicenseExpiryStatus.EXPIRING_SOON);

        PagedResponse<AlertResponse> result = alertService.getAlerts(
                LicenseExpiryStatus.EXPIRED, null, null, pageable, "admin@stark.com"
        );

        assertThat(result.content()).extracting(AlertResponse::id)
                .containsExactly("DOCUMENT-11", "DRIVER_LICENSE-5");
        assertThat(result.content().get(0).title()).isEqualTo("INS-2026");
        assertThat(result.content().get(0).documentType()).isEqualTo("INSURANCE");

        AlertResponse licenseAlert = result.content().get(1);
        assertThat(licenseAlert.type()).isEqualTo("DRIVER_LICENSE");
        assertThat(licenseAlert.driverName()).isEqualTo("Rahim Uddin");
        assertThat(licenseAlert.licenseNumber()).isEqualTo("DL-12345");
        assertThat(licenseAlert.expiryStatus()).isEqualTo(LicenseExpiryStatus.EXPIRING_SOON);
        assertThat(licenseAlert.vehicleId()).isEqualTo(9L);
        assertThat(licenseAlert.vehicleNumber()).isEqualTo("DHAKA-METRO-GA-11-2233");
        assertThat(licenseAlert.fileUrl()).isEqualTo("https://utfs.io/f/license.pdf");
        assertThat(licenseAlert.fileSize()).isNull();
        assertThat(result.totalElements()).isEqualTo(2L);
    }

    @Test
    void getAlerts_driver_isScopedToOwnLicenseAndAssignedVehicle() {
        when(expiryStatusCalculator.getToday()).thenReturn(today);
        when(expiryStatusCalculator.getWarningThreshold()).thenReturn(warningEnd);
        when(alertRepository.findReferences(
                eq(LicenseExpiryStatus.EXPIRED), eq(today), eq(warningEnd),
                eq(AlertType.DOCUMENT), isNull(), eq("expiry_date"), eq("ASC"), eq(20), eq(0),
                eq(5L), eq(9L)
        )).thenReturn(List.of(new AlertRepository.AlertReference(AlertType.DOCUMENT, 11L)));
        when(alertRepository.count(
                eq(LicenseExpiryStatus.EXPIRED), eq(today), eq(warningEnd),
                eq(AlertType.DOCUMENT), isNull(), eq(5L), eq(9L)
        )).thenReturn(1L);

        VehicleDocument document = new VehicleDocument();
        document.setId(11L);
        DocumentResponse documentResponse = new DocumentResponse(
                11L, 9L, "DHAKA-METRO-GA-11-2233", DocumentType.INSURANCE,
                "INS-2026", LocalDate.of(2026, 1, 1), today.minusDays(2),
                LicenseExpiryStatus.EXPIRED, null, "insurance.pdf", 2048L,
                "application/pdf", "https://utfs.io/f/insurance.pdf", "Admin",
                today.minusDays(10).atStartOfDay().toInstant(ZoneOffset.UTC),
                today.atStartOfDay().toInstant(ZoneOffset.UTC)
        );
        when(vehicleDocumentRepository.findAllWithRelationsByIdIn(List.of(11L)))
                .thenReturn(List.of(document));
        when(vehicleDocumentService.toResponse(document)).thenReturn(documentResponse);

        PagedResponse<AlertResponse> result = alertService.getAlerts(
                LicenseExpiryStatus.EXPIRED, AlertType.DOCUMENT, null, pageable,
                "driver@stark.com"
        );

        assertThat(result.content()).extracting(AlertResponse::id)
                .containsExactly("DOCUMENT-11");
        assertThat(result.content().get(0).vehicleId()).isEqualTo(9L);
        assertThat(result.totalElements()).isEqualTo(1L);
        verify(alertRepository).findReferences(
                eq(LicenseExpiryStatus.EXPIRED), eq(today), eq(warningEnd),
                eq(AlertType.DOCUMENT), isNull(), eq("expiry_date"), eq("ASC"), eq(20), eq(0),
                eq(5L), eq(9L)
        );
    }

    @Test
    void getAlerts_driver_canReadOwnLicenseDetails() {
        when(expiryStatusCalculator.getToday()).thenReturn(today);
        when(expiryStatusCalculator.getWarningThreshold()).thenReturn(warningEnd);
        when(alertRepository.findReferences(
                eq(LicenseExpiryStatus.EXPIRING_SOON), eq(today), eq(warningEnd),
                eq(AlertType.DRIVER_LICENSE), isNull(), eq("expiry_date"), eq("ASC"), eq(20), eq(0),
                eq(5L), eq(9L)
        )).thenReturn(List.of(new AlertRepository.AlertReference(AlertType.DRIVER_LICENSE, 5L)));
        when(alertRepository.count(
                eq(LicenseExpiryStatus.EXPIRING_SOON), eq(today), eq(warningEnd),
                eq(AlertType.DRIVER_LICENSE), isNull(), eq(5L), eq(9L)
        )).thenReturn(1L);

        Driver driver = driver();
        when(driverRepository.findAllById(List.of(5L))).thenReturn(List.of(driver));
        when(vehicleRepository.findAllByDriverIds(List.of(5L)))
                .thenReturn(List.of(assignedVehicle()));
        when(expiryStatusCalculator.calculateStatus(driver.getLicenseExpiryDate()))
                .thenReturn(LicenseExpiryStatus.EXPIRING_SOON);

        PagedResponse<AlertResponse> result = alertService.getAlerts(
                LicenseExpiryStatus.EXPIRING_SOON, AlertType.DRIVER_LICENSE, null, pageable,
                "driver@stark.com"
        );

        assertThat(result.content()).hasSize(1);
        AlertResponse alert = result.content().get(0);
        assertThat(alert.driverId()).isEqualTo(5L);
        assertThat(alert.licenseNumber()).isEqualTo("DL-12345");
        assertThat(alert.fileUrl()).isEqualTo("https://utfs.io/f/license.pdf");
        assertThat(alert.vehicleId()).isEqualTo(9L);
    }

    @Test
    void getAlerts_emptyReferences_skipsEntityLookups() {
        when(expiryStatusCalculator.getToday()).thenReturn(today);
        when(expiryStatusCalculator.getWarningThreshold()).thenReturn(warningEnd);
        when(alertRepository.findReferences(
                any(), any(), any(), any(), any(), any(), any(), anyInt(), anyInt(),
                isNull(), isNull()
        )).thenReturn(List.of());
        when(alertRepository.count(
                eq(LicenseExpiryStatus.EXPIRED), eq(today), eq(warningEnd),
                isNull(), isNull(), isNull(), isNull()
        )).thenReturn(0L);

        PagedResponse<AlertResponse> result = alertService.getAlerts(
                LicenseExpiryStatus.EXPIRED, null, null, pageable, "admin@stark.com"
        );

        assertThat(result.content()).isEmpty();
        assertThat(result.totalElements()).isZero();
        verify(vehicleDocumentRepository, never()).findAllWithRelationsByIdIn(any());
        verify(driverRepository, never()).findAllById(any());
    }

    @Test
    void getAlerts_invalidStatus_throwsBadRequest() {
        assertThatThrownBy(() -> alertService.getAlerts(
                LicenseExpiryStatus.VALID, null, null, pageable, "admin@stark.com"
        ))
                .isInstanceOf(BadRequestException.class)
                .extracting(exception -> ((BadRequestException) exception).getCode())
                .isEqualTo("INVALID_STATUS");

        verify(alertRepository, never()).findReferences(
                any(), any(), any(), any(), any(), any(), any(), anyInt(), anyInt(),
                any(), any()
        );
    }

    @Test
    void getAlerts_user_isDenied() {
        assertThatThrownBy(() -> alertService.getAlerts(
                LicenseExpiryStatus.EXPIRED, null, null, pageable, "user@stark.com"
        )).isInstanceOf(AccessDeniedException.class);
    }

    @Test
    void getCounts_countsDocumentsAndLicensesWithoutFilters() {
        when(expiryStatusCalculator.getToday()).thenReturn(today);
        when(expiryStatusCalculator.getWarningThreshold()).thenReturn(warningEnd);
        when(alertRepository.count(
                eq(LicenseExpiryStatus.EXPIRING_SOON), eq(today), eq(warningEnd),
                isNull(), isNull(), isNull(), isNull()
        )).thenReturn(3L);
        when(alertRepository.count(
                eq(LicenseExpiryStatus.EXPIRED), eq(today), eq(warningEnd),
                isNull(), isNull(), isNull(), isNull()
        )).thenReturn(1L);

        AlertCountsResponse result = alertService.getCounts("admin@stark.com");

        assertThat(result.expiringSoon()).isEqualTo(3L);
        assertThat(result.expired()).isEqualTo(1L);
        verify(alertRepository).count(
                eq(LicenseExpiryStatus.EXPIRING_SOON), eq(today), eq(warningEnd),
                isNull(), isNull(), isNull(), isNull()
        );
        verify(alertRepository).count(
                eq(LicenseExpiryStatus.EXPIRED), eq(today), eq(warningEnd),
                isNull(), isNull(), isNull(), isNull()
        );
    }

    @Test
    void getCounts_driver_usesOwnLicenseAndAssignedVehicleScope() {
        when(expiryStatusCalculator.getToday()).thenReturn(today);
        when(expiryStatusCalculator.getWarningThreshold()).thenReturn(warningEnd);
        when(alertRepository.count(
                eq(LicenseExpiryStatus.EXPIRING_SOON), eq(today), eq(warningEnd),
                isNull(), isNull(), eq(5L), eq(9L)
        )).thenReturn(2L);
        when(alertRepository.count(
                eq(LicenseExpiryStatus.EXPIRED), eq(today), eq(warningEnd),
                isNull(), isNull(), eq(5L), eq(9L)
        )).thenReturn(1L);

        AlertCountsResponse result = alertService.getCounts("driver@stark.com");

        assertThat(result.expiringSoon()).isEqualTo(2L);
        assertThat(result.expired()).isEqualTo(1L);
        verify(alertRepository).count(
                eq(LicenseExpiryStatus.EXPIRING_SOON), eq(today), eq(warningEnd),
                isNull(), isNull(), eq(5L), eq(9L)
        );
        verify(alertRepository).count(
                eq(LicenseExpiryStatus.EXPIRED), eq(today), eq(warningEnd),
                isNull(), isNull(), eq(5L), eq(9L)
        );
    }

    private Driver driver() {
        Driver driver = new Driver();
        driver.setId(5L);
        driver.setFullName("Rahim Uddin");
        driver.setLicenseNumber("DL-12345");
        driver.setLicenseExpiryDate(today.plusDays(5));
        driver.setVerificationStatus(VerificationStatus.VERIFIED);
        driver.setLicenseDocumentUrl("https://utfs.io/f/license.pdf");
        driver.setLicenseDocumentName("license.pdf");
        driver.setLicenseDocumentContentType("application/pdf");
        return driver;
    }

    private Vehicle assignedVehicle() {
        Vehicle vehicle = new Vehicle();
        vehicle.setId(9L);
        vehicle.setVehicleNumber("DHAKA-METRO-GA-11-2233");
        vehicle.setDriver(driver());
        return vehicle;
    }
}
