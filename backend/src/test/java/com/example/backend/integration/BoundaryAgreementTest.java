package com.example.backend.integration;

import com.example.backend.entity.*;
import com.example.backend.repository.UserRepository;
import com.example.backend.repository.VehicleDocumentRepository;
import com.example.backend.repository.VehicleRepository;
import com.example.backend.specification.VehicleSpecifications;
import com.example.backend.util.ExpiryStatusCalculator;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

@SpringBootTest
@Transactional
class BoundaryAgreementTest {

    @Autowired
    private VehicleRepository vehicleRepository;

    @Autowired
    private VehicleDocumentRepository vehicleDocumentRepository;

    @Autowired
    private UserRepository userRepository;

    private ExpiryStatusCalculator calculator;
    private LocalDate today;
    private int warningDays;
    private User testUser;

    @BeforeEach
    void setUp() {
        vehicleDocumentRepository.deleteAll();
        vehicleRepository.deleteAll();
        userRepository.deleteAll();

        testUser = userRepository.save(new User("Test Admin", "admin@stark.com", "password", Role.ADMIN));

        ZoneId zone = ZoneId.of("Asia/Dhaka");
        Instant fixedInstant = Instant.parse("2026-11-26T10:00:00Z");
        Clock fixedClock = Clock.fixed(fixedInstant, zone);

        calculator = new ExpiryStatusCalculator("Asia/Dhaka", 30, fixedClock);
        today = calculator.getToday();
        warningDays = calculator.getWarningDays();
    }

    @Test
    void boundaryAgreement_calculator_specification_and_dashboard_agree() {
        LocalDate yesterday = today.minusDays(1);
        LocalDate dateToday = today;
        LocalDate dateTodayPlusN = today.plusDays(warningDays);
        LocalDate dateTodayPlusNPlus1 = today.plusDays(warningDays + 1);

        // 1. Calculator agreement
        assertThat(calculator.calculateStatus(yesterday)).isEqualTo(LicenseExpiryStatus.EXPIRED);
        assertThat(calculator.calculateStatus(dateToday)).isEqualTo(LicenseExpiryStatus.EXPIRING_SOON);
        assertThat(calculator.calculateStatus(dateTodayPlusN)).isEqualTo(LicenseExpiryStatus.EXPIRING_SOON);
        assertThat(calculator.calculateStatus(dateTodayPlusNPlus1)).isEqualTo(LicenseExpiryStatus.VALID);

        // 2. Persist 4 vehicles each with one document at the 4 boundaries
        Vehicle vYesterday = vehicleRepository.save(new Vehicle("V-YESTERDAY", "Toyota", "Hiace", "Co", VehicleType.VAN, VehicleStatus.ACTIVE));
        Vehicle vToday = vehicleRepository.save(new Vehicle("V-TODAY", "Toyota", "Hiace", "Co", VehicleType.VAN, VehicleStatus.ACTIVE));
        Vehicle vTodayPlusN = vehicleRepository.save(new Vehicle("V-PLUS-N", "Toyota", "Hiace", "Co", VehicleType.VAN, VehicleStatus.ACTIVE));
        Vehicle vTodayPlusNPlus1 = vehicleRepository.save(new Vehicle("V-PLUS-N-PLUS-1", "Toyota", "Hiace", "Co", VehicleType.VAN, VehicleStatus.ACTIVE));

        vehicleDocumentRepository.save(new VehicleDocument(vYesterday, DocumentType.INSURANCE, "DOC-1", today.minusMonths(6), yesterday, null, "f1.pdf", 100L, "application/pdf", "http://f1", "k1", testUser));
        vehicleDocumentRepository.save(new VehicleDocument(vToday, DocumentType.INSURANCE, "DOC-2", today.minusMonths(6), dateToday, null, "f2.pdf", 100L, "application/pdf", "http://f2", "k2", testUser));
        vehicleDocumentRepository.save(new VehicleDocument(vTodayPlusN, DocumentType.INSURANCE, "DOC-3", today.minusMonths(6), dateTodayPlusN, null, "f3.pdf", 100L, "application/pdf", "http://f3", "k3", testUser));
        vehicleDocumentRepository.save(new VehicleDocument(vTodayPlusNPlus1, DocumentType.INSURANCE, "DOC-4", today.minusMonths(6), dateTodayPlusNPlus1, null, "f4.pdf", 100L, "application/pdf", "http://f4", "k4", testUser));

        LocalDate threshold = calculator.getWarningThreshold();

        // 3. DocumentAlert filter specification agreement
        Specification<Vehicle> expiredSpec = VehicleSpecifications.build(null, null, null, null, null, LicenseExpiryStatus.EXPIRED, today, threshold);
        List<Vehicle> expiredVehicles = vehicleRepository.findAll(expiredSpec);
        assertThat(expiredVehicles).extracting(Vehicle::getVehicleNumber).containsExactly("V-YESTERDAY");

        Specification<Vehicle> expiringSoonSpec = VehicleSpecifications.build(null, null, null, null, null, LicenseExpiryStatus.EXPIRING_SOON, today, threshold);
        List<Vehicle> expiringSoonVehicles = vehicleRepository.findAll(expiringSoonSpec);
        assertThat(expiringSoonVehicles).extracting(Vehicle::getVehicleNumber).containsExactlyInAnyOrder("V-TODAY", "V-PLUS-N");

        // 4. Dashboard aggregate query agreement
        List<Object[]> stats = vehicleDocumentRepository.getDocumentDashboardStats(today, threshold);
        assertThat(stats).isNotEmpty();
        Object[] row = stats.get(0);
        long totalDocs = ((Number) row[0]).longValue();
        long noExpiryDocs = ((Number) row[1]).longValue();
        long expiredDocs = ((Number) row[2]).longValue();
        long expiringSoonDocs = ((Number) row[3]).longValue();
        long validDocs = ((Number) row[4]).longValue();

        assertThat(totalDocs).isEqualTo(4L);
        assertThat(noExpiryDocs).isEqualTo(0L);
        assertThat(expiredDocs).isEqualTo(1L); // only yesterday
        assertThat(expiringSoonDocs).isEqualTo(2L); // today and today+N
        assertThat(validDocs).isEqualTo(1L); // today+N+1
    }
}
