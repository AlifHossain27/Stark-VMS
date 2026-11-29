package com.example.backend.repository;

import com.example.backend.dto.AlertType;
import com.example.backend.entity.DocumentType;
import com.example.backend.entity.Driver;
import com.example.backend.entity.LicenseExpiryStatus;
import com.example.backend.entity.Role;
import com.example.backend.entity.User;
import com.example.backend.entity.Vehicle;
import com.example.backend.entity.VehicleDocument;
import com.example.backend.entity.VehicleStatus;
import com.example.backend.entity.VehicleType;
import com.example.backend.entity.VerificationStatus;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

@SpringBootTest
@Transactional
class AlertRepositoryTest {

    @Autowired
    private AlertRepository alertRepository;

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private DriverRepository driverRepository;

    @Autowired
    private VehicleRepository vehicleRepository;

    @Autowired
    private VehicleDocumentRepository vehicleDocumentRepository;

    private final LocalDate today = LocalDate.of(2026, 11, 29);
    private final LocalDate warningEnd = today.plusDays(30);

    @BeforeEach
    void setUp() {
        User admin = userRepository.save(
                new User("Alert Admin", "alert-admin-repo@stark.com", "hash", Role.ADMIN)
        );

        Driver expiredDriver = driver("Alert Expired Driver", "ALRT-DL-EXPIRED", today.minusDays(4));
        Driver soonDriver = driver("Alert Soon Driver", "ALRT-DL-SOON", today.plusDays(7));
        driverRepository.saveAll(List.of(expiredDriver, soonDriver));

        Vehicle vehicle = vehicleRepository.save(new Vehicle(
                "ALRT-VEHICLE-001", "Toyota", "Hiace", "Stark Logistics",
                VehicleType.VAN, VehicleStatus.ACTIVE, soonDriver
        ));

        vehicleDocumentRepository.saveAll(List.of(
                document(vehicle, admin, "ALRT-DOC-EXPIRED", today.minusDays(10)),
                document(vehicle, admin, "ALRT-DOC-SOON", today.plusDays(3))
        ));

        User scopeUser = userRepository.save(
                new User("Scope Driver User", "scope-driver-repo@stark.com", "hash", Role.DRIVER)
        );
        Driver ownDriver = driver("Scope Own Driver", "SCOPE-DL-OWN", today.plusDays(4));
        ownDriver.setUser(scopeUser);
        Driver otherDriver = driver("Scope Other Driver", "SCOPE-DL-OTHER", today.plusDays(5));
        driverRepository.saveAll(List.of(ownDriver, otherDriver));

        Vehicle ownVehicle = vehicleRepository.save(new Vehicle(
                "SCOPE-VEHICLE-OWN", "Toyota", "Hiace", "Stark Logistics",
                VehicleType.VAN, VehicleStatus.ACTIVE, ownDriver
        ));
        Vehicle otherVehicle = vehicleRepository.save(new Vehicle(
                "SCOPE-VEHICLE-OTHER", "Toyota", "Hiace", "Stark Logistics",
                VehicleType.VAN, VehicleStatus.ACTIVE, otherDriver
        ));
        vehicleDocumentRepository.saveAll(List.of(
                document(ownVehicle, admin, "SCOPE-DOC-OWN", today.plusDays(2)),
                document(otherVehicle, admin, "SCOPE-DOC-OTHER", today.plusDays(3))
        ));

        User unassignedUser = userRepository.save(
                new User("Unassigned Scope User", "scope-unassigned-repo@stark.com", "hash", Role.DRIVER)
        );
        Driver unassignedDriver = driver(
                "Scope Unassigned Driver", "SCOPE-DL-UNASSIGNED", today.plusDays(6)
        );
        unassignedDriver.setUser(unassignedUser);
        driverRepository.save(unassignedDriver);
    }

    @Test
    void expiredAlerts_includeDocumentsAndDriverLicenses() {
        long count = alertRepository.count(
                LicenseExpiryStatus.EXPIRED, today, warningEnd, null, "%alrt%"
        );
        List<AlertRepository.AlertReference> references = alertRepository.findReferences(
                LicenseExpiryStatus.EXPIRED, today, warningEnd, null,
                "%alrt%", "expiry_date", "ASC", 10, 0
        );

        assertThat(count).isEqualTo(2L);
        assertThat(references).hasSize(2);
        assertThat(references).extracting(AlertRepository.AlertReference::type)
                .containsExactlyInAnyOrder(AlertType.DOCUMENT, AlertType.DRIVER_LICENSE);
    }

    @Test
    void expiringSoonAlerts_canBeFilteredByType() {
        List<AlertRepository.AlertReference> licenseReferences = alertRepository.findReferences(
                LicenseExpiryStatus.EXPIRING_SOON, today, warningEnd,
                AlertType.DRIVER_LICENSE, "%alrt%", "expiry_date", "ASC", 10, 0
        );

        assertThat(licenseReferences).hasSize(1);
        assertThat(licenseReferences.get(0).type()).isEqualTo(AlertType.DRIVER_LICENSE);
        assertThat(alertRepository.count(
                LicenseExpiryStatus.EXPIRING_SOON, today, warningEnd,
                AlertType.DRIVER_LICENSE, "%alrt%"
        )).isEqualTo(1L);
    }

    @Test
    void search_matchesVehicleNumberForDocumentsAndLicenseNumberForDrivers() {
        List<AlertRepository.AlertReference> byVehicle = alertRepository.findReferences(
                LicenseExpiryStatus.EXPIRED, today, warningEnd,
                AlertType.DOCUMENT, "%alrt-vehicle-001%", "expiry_date", "ASC", 10, 0
        );
        List<AlertRepository.AlertReference> byLicense = alertRepository.findReferences(
                LicenseExpiryStatus.EXPIRED, today, warningEnd,
                AlertType.DRIVER_LICENSE, "%alrt-dl-expired%", "expiry_date", "ASC", 10, 0
        );

        assertThat(byVehicle).hasSize(1);
        assertThat(byLicense).hasSize(1);
    }

    @Test
    void driverScope_returnsOnlyOwnLicenseAndAssignedVehicleDocuments() {
        Driver ownDriver = driverRepository.findByUserId(
                userRepository.findByEmailIgnoreCase("scope-driver-repo@stark.com").orElseThrow().getId()
        ).orElseThrow();
        Vehicle ownVehicle = vehicleRepository.findByVehicleNumberIgnoreCase("SCOPE-VEHICLE-OWN")
                .orElseThrow();
        Long ownDocumentId = vehicleDocumentRepository.findByVehicleId(ownVehicle.getId()).stream()
                .filter(document -> "SCOPE-DOC-OWN".equals(document.getDocumentNumber()))
                .findFirst()
                .orElseThrow()
                .getId();

        long count = alertRepository.count(
                LicenseExpiryStatus.EXPIRING_SOON, today, warningEnd, null, "%scope%",
                ownDriver.getId(), ownVehicle.getId()
        );
        List<AlertRepository.AlertReference> references = alertRepository.findReferences(
                LicenseExpiryStatus.EXPIRING_SOON, today, warningEnd, null,
                "%scope%", "expiry_date", "ASC", 10, 0,
                ownDriver.getId(), ownVehicle.getId()
        );

        assertThat(count).isEqualTo(2L);
        assertThat(references).hasSize(2);
        assertThat(references).extracting(AlertRepository.AlertReference::type)
                .containsExactlyInAnyOrder(AlertType.DOCUMENT, AlertType.DRIVER_LICENSE);
        assertThat(references)
                .filteredOn(reference -> reference.type() == AlertType.DOCUMENT)
                .extracting(AlertRepository.AlertReference::sourceId)
                .containsExactly(ownDocumentId);
        assertThat(references)
                .filteredOn(reference -> reference.type() == AlertType.DRIVER_LICENSE)
                .extracting(AlertRepository.AlertReference::sourceId)
                .containsExactly(ownDriver.getId());
    }

    @Test
    void driverScope_withoutAssignedVehicle_returnsOnlyOwnLicense() {
        Driver unassignedDriver = driverRepository.findByUserId(
                userRepository.findByEmailIgnoreCase("scope-unassigned-repo@stark.com").orElseThrow().getId()
        ).orElseThrow();

        long count = alertRepository.count(
                LicenseExpiryStatus.EXPIRING_SOON, today, warningEnd, null, "%scope%",
                unassignedDriver.getId(), null
        );
        List<AlertRepository.AlertReference> references = alertRepository.findReferences(
                LicenseExpiryStatus.EXPIRING_SOON, today, warningEnd, null,
                "%scope%", "expiry_date", "ASC", 10, 0,
                unassignedDriver.getId(), null
        );

        assertThat(count).isEqualTo(1L);
        assertThat(references).hasSize(1);
        assertThat(references.get(0).type()).isEqualTo(AlertType.DRIVER_LICENSE);
        assertThat(references.get(0).sourceId()).isEqualTo(unassignedDriver.getId());
    }

    private Driver driver(String name, String licenseNumber, LocalDate expiryDate) {
        Driver driver = new Driver(null, name, licenseNumber.toLowerCase() + "@stark.com");
        driver.setVerificationStatus(VerificationStatus.VERIFIED);
        driver.setLicenseNumber(licenseNumber);
        driver.setLicenseExpiryDate(expiryDate);
        driver.setLicenseDocumentUrl("https://utfs.io/f/" + licenseNumber + ".pdf");
        driver.setLicenseDocumentName(licenseNumber + ".pdf");
        driver.setLicenseDocumentContentType("application/pdf");
        return driver;
    }

    private VehicleDocument document(
            Vehicle vehicle,
            User uploader,
            String documentNumber,
            LocalDate expiryDate
    ) {
        return new VehicleDocument(
                vehicle,
                DocumentType.INSURANCE,
                documentNumber,
                expiryDate.minusMonths(1),
                expiryDate,
                "alert fixture",
                documentNumber + ".pdf",
                1024L,
                "application/pdf",
                "https://utfs.io/f/" + documentNumber + ".pdf",
                "alert-key-" + documentNumber,
                uploader
        );
    }
}
