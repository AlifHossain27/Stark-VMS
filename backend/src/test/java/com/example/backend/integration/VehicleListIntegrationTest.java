package com.example.backend.integration;

import com.example.backend.dto.PagedResponse;
import com.example.backend.dto.VehicleResponse;
import com.example.backend.entity.*;
import com.example.backend.repository.DriverRepository;
import com.example.backend.repository.VehicleDocumentRepository;
import com.example.backend.repository.VehicleRepository;
import com.example.backend.service.VehicleService;
import jakarta.persistence.EntityManagerFactory;
import org.hibernate.SessionFactory;
import org.hibernate.stat.Statistics;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.data.domain.PageRequest;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

@SpringBootTest
@Transactional
class VehicleListIntegrationTest {

    @Autowired
    private VehicleService vehicleService;

    @Autowired
    private VehicleRepository vehicleRepository;

    @Autowired
    private DriverRepository driverRepository;

    @Autowired
    private VehicleDocumentRepository vehicleDocumentRepository;

    @Autowired
    private com.example.backend.repository.UserRepository userRepository;

    @Autowired
    private EntityManagerFactory entityManagerFactory;

    private Statistics statistics;

    @BeforeEach
    void setUp() {
        vehicleDocumentRepository.deleteAll();
        vehicleRepository.deleteAll();
        driverRepository.deleteAll();
        userRepository.deleteAll();

        User testUser = userRepository.save(new User("Test Admin", "admin@stark.com", "password", Role.ADMIN));

        SessionFactory sessionFactory = entityManagerFactory.unwrap(SessionFactory.class);
        statistics = sessionFactory.getStatistics();
        statistics.setStatisticsEnabled(true);

        List<Vehicle> vehicles = new ArrayList<>();
        List<Driver> drivers = new ArrayList<>();
        List<VehicleDocument> documents = new ArrayList<>();

        for (int i = 1; i <= 60; i++) {
            Driver driver = new Driver(null, "Driver " + i, "driver" + i + "@stark.com");
            driver.setVerificationStatus(VerificationStatus.VERIFIED);
            drivers.add(driver);
        }
        driverRepository.saveAll(drivers);

        for (int i = 1; i <= 60; i++) {
            Driver d = drivers.get(i - 1);
            Vehicle v = new Vehicle(
                    "DHAKA-METRO-GA-" + (1000 + i),
                    "Toyota",
                    "Hiace",
                    "Stark Logistics",
                    VehicleType.VAN,
                    VehicleStatus.ACTIVE,
                    d
            );
            vehicles.add(v);
        }
        vehicleRepository.saveAll(vehicles);

        for (int i = 0; i < 60; i++) {
            Vehicle v = vehicles.get(i);
            VehicleDocument doc = new VehicleDocument(
                    v,
                    DocumentType.INSURANCE,
                    "INS-" + i,
                    LocalDate.now().minusMonths(6),
                    LocalDate.now().plusDays(i % 40 - 10),
                    null,
                    "doc.pdf",
                    1024L,
                    "application/pdf",
                    "https://utfs.io/f/doc" + i,
                    "key" + i,
                    testUser
            );
            documents.add(doc);
        }
        vehicleDocumentRepository.saveAll(documents);
    }

    @Test
    void vehicleList_noNPlusOne_constantQueriesForSize5AndSize50() {
        statistics.clear();
        PagedResponse<VehicleResponse> page5 = vehicleService.getVehicles(
                null, null, null, null, null, null, PageRequest.of(0, 5)
        );
        assertThat(page5.content()).hasSize(5);
        long queriesForSize5 = statistics.getPrepareStatementCount();

        statistics.clear();
        PagedResponse<VehicleResponse> page50 = vehicleService.getVehicles(
                null, null, null, null, null, null, PageRequest.of(0, 50)
        );
        assertThat(page50.content()).hasSize(50);
        long queriesForSize50 = statistics.getPrepareStatementCount();

        // Must be identical statement count and small constant bound (count query + page query + grouped alert count query = 3 queries)
        assertThat(queriesForSize5).isEqualTo(queriesForSize50);
        assertThat(queriesForSize5).isLessThanOrEqualTo(3L);

        // Verify driver and counts are populated without additional queries
        assertThat(page5.content().get(0).driver()).isNotNull();
        assertThat(page5.content().get(0).driver().fullName()).isNotEmpty();
    }
}
