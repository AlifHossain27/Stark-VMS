package com.example.backend.specification;

import com.example.backend.entity.*;
import com.example.backend.repository.DriverRepository;
import com.example.backend.repository.UserRepository;
import com.example.backend.repository.VehicleDocumentRepository;
import com.example.backend.repository.VehicleRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

@SpringBootTest
@Transactional
class VehicleSpecificationsTest {

    @Autowired
    private VehicleRepository vehicleRepository;

    @Autowired
    private DriverRepository driverRepository;

    @Autowired
    private VehicleDocumentRepository vehicleDocumentRepository;

    @Autowired
    private UserRepository userRepository;

    private LocalDate today;
    private LocalDate threshold;

    @BeforeEach
    void setUp() {
        vehicleDocumentRepository.deleteAll();
        vehicleRepository.deleteAll();
        driverRepository.deleteAll();
        userRepository.deleteAll();

        User testUser = userRepository.save(new User("Spec Admin", "specadmin@stark.com", "password", Role.ADMIN));

        today = LocalDate.of(2026, 11, 26);
        threshold = today.plusDays(30);

        Driver driver1 = new Driver(null, "Rahim Uddin", "rahim@stark.com");
        driver1.setVerificationStatus(VerificationStatus.VERIFIED);
        driverRepository.save(driver1);

        Vehicle v1 = new Vehicle("DHAKA-METRO-GA-11-2233", "Toyota", "Hiace", "Stark Logistics", VehicleType.VAN, VehicleStatus.ACTIVE, driver1);
        Vehicle v2 = new Vehicle("DHAKA-METRO-BA-99_99%9", "Hino", "1J", "Stark Transit", VehicleType.BUS, VehicleStatus.INACTIVE, null);
        Vehicle v3 = new Vehicle("CHATTA-METRO-CHA-55-6789", "Toyota", "Corolla", "Stark Logistics", VehicleType.CAR, VehicleStatus.MAINTENANCE, null);

        vehicleRepository.saveAll(List.of(v1, v2, v3));

        // Documents on v1: expired doc
        VehicleDocument docExpired = new VehicleDocument(v1, DocumentType.INSURANCE, "INS-1", LocalDate.now(), today.minusDays(5), "notes", "ins.pdf", 1024L, "application/pdf", "https://utfs.io/f/ins", "key1", testUser);
        // Documents on v3: expiring soon doc
        VehicleDocument docExpiringSoon = new VehicleDocument(v3, DocumentType.TAX_TOKEN, "TAX-1", LocalDate.now(), today.plusDays(10), "notes", "tax.pdf", 1024L, "application/pdf", "https://utfs.io/f/tax", "key2", testUser);

        vehicleDocumentRepository.saveAll(List.of(docExpired, docExpiringSoon));
    }

    @Test
    void search_byVehicleNumberSubstring_caseInsensitive() {
        Specification<Vehicle> spec = VehicleSpecifications.build(
                "ga-11", null, null, null, null, null, today, threshold
        );
        List<Vehicle> list = vehicleRepository.findAll(spec);
        assertThat(list).hasSize(1);
        assertThat(list.get(0).getVehicleNumber()).isEqualTo("DHAKA-METRO-GA-11-2233");
    }

    @Test
    void search_byBrand_caseInsensitive() {
        Specification<Vehicle> spec = VehicleSpecifications.build(
                "toyota", null, null, null, null, null, today, threshold
        );
        List<Vehicle> list = vehicleRepository.findAll(spec);
        assertThat(list).hasSize(2);
    }

    @Test
    void search_byModel_caseInsensitive() {
        Specification<Vehicle> spec = VehicleSpecifications.build(
                "hiace", null, null, null, null, null, today, threshold
        );
        List<Vehicle> list = vehicleRepository.findAll(spec);
        assertThat(list).hasSize(1);
        assertThat(list.get(0).getModel()).isEqualTo("Hiace");
    }

    @Test
    void search_byCompany() {
        Specification<Vehicle> spec = VehicleSpecifications.build(
                "transit", null, null, null, null, null, today, threshold
        );
        List<Vehicle> list = vehicleRepository.findAll(spec);
        assertThat(list).hasSize(1);
        assertThat(list.get(0).getCompany()).isEqualTo("Stark Transit");
    }

    @Test
    void search_wildcardCharactersMatchedLiterally() {
        // v2 vehicleNumber is "DHAKA-METRO-BA-99_99%9"
        Specification<Vehicle> spec = VehicleSpecifications.build(
                "99_99%9", null, null, null, null, null, today, threshold
        );
        List<Vehicle> list = vehicleRepository.findAll(spec);
        assertThat(list).hasSize(1);
        assertThat(list.get(0).getVehicleNumber()).isEqualTo("DHAKA-METRO-BA-99_99%9");

        // Should not match when wildcard is not literal
        Specification<Vehicle> specNoMatch = VehicleSpecifications.build(
                "99X99", null, null, null, null, null, today, threshold
        );
        assertThat(vehicleRepository.findAll(specNoMatch)).isEmpty();
    }

    @Test
    void filter_status() {
        Specification<Vehicle> spec = VehicleSpecifications.build(
                null, VehicleStatus.INACTIVE, null, null, null, null, today, threshold
        );
        List<Vehicle> list = vehicleRepository.findAll(spec);
        assertThat(list).hasSize(1);
        assertThat(list.get(0).getStatus()).isEqualTo(VehicleStatus.INACTIVE);
    }

    @Test
    void filter_vehicleType() {
        Specification<Vehicle> spec = VehicleSpecifications.build(
                null, null, VehicleType.BUS, null, null, null, today, threshold
        );
        List<Vehicle> list = vehicleRepository.findAll(spec);
        assertThat(list).hasSize(1);
        assertThat(list.get(0).getVehicleType()).isEqualTo(VehicleType.BUS);
    }

    @Test
    void filter_companyExactCaseInsensitive() {
        Specification<Vehicle> spec = VehicleSpecifications.build(
                null, null, null, "stark logistics", null, null, today, threshold
        );
        List<Vehicle> list = vehicleRepository.findAll(spec);
        assertThat(list).hasSize(2);
    }

    @Test
    void filter_driverAssigned_true() {
        Specification<Vehicle> spec = VehicleSpecifications.build(
                null, null, null, null, true, null, today, threshold
        );
        List<Vehicle> list = vehicleRepository.findAll(spec);
        assertThat(list).hasSize(1);
        assertThat(list.get(0).getDriver()).isNotNull();
    }

    @Test
    void filter_driverAssigned_false() {
        Specification<Vehicle> spec = VehicleSpecifications.build(
                null, null, null, null, false, null, today, threshold
        );
        List<Vehicle> list = vehicleRepository.findAll(spec);
        assertThat(list).hasSize(2);
        assertThat(list).allMatch(v -> v.getDriver() == null);
    }

    @Test
    void filter_documentAlert_expired() {
        Specification<Vehicle> spec = VehicleSpecifications.build(
                null, null, null, null, null, LicenseExpiryStatus.EXPIRED, today, threshold
        );
        List<Vehicle> list = vehicleRepository.findAll(spec);
        assertThat(list).hasSize(1);
        assertThat(list.get(0).getVehicleNumber()).isEqualTo("DHAKA-METRO-GA-11-2233");
    }

    @Test
    void filter_documentAlert_expiringSoon() {
        Specification<Vehicle> spec = VehicleSpecifications.build(
                null, null, null, null, null, LicenseExpiryStatus.EXPIRING_SOON, today, threshold
        );
        List<Vehicle> list = vehicleRepository.findAll(spec);
        assertThat(list).hasSize(1);
        assertThat(list.get(0).getVehicleNumber()).isEqualTo("CHATTA-METRO-CHA-55-6789");
    }

    @Test
    void combinedFilters_allMustMatch() {
        Specification<Vehicle> spec = VehicleSpecifications.build(
                "toyota", VehicleStatus.ACTIVE, VehicleType.VAN, "Stark Logistics", true, LicenseExpiryStatus.EXPIRED, today, threshold
        );
        List<Vehicle> list = vehicleRepository.findAll(spec);
        assertThat(list).hasSize(1);

        // Change one filter to non-matching
        Specification<Vehicle> specNoMatch = VehicleSpecifications.build(
                "toyota", VehicleStatus.MAINTENANCE, VehicleType.VAN, "Stark Logistics", true, LicenseExpiryStatus.EXPIRED, today, threshold
        );
        assertThat(vehicleRepository.findAll(specNoMatch)).isEmpty();
    }
}
