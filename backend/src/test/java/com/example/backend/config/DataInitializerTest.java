package com.example.backend.config;

import com.example.backend.repository.VehicleRepository;
import com.example.backend.service.AuthService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.boot.CommandLineRunner;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;

import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class DataInitializerTest {

    @Mock
    private VehicleRepository vehicleRepository;

    @Mock
    private AuthService authService;

    @Test
    void initDatabase_allowsLicenseDocumentUploadPurpose() throws Exception {
        JdbcTemplate jdbcTemplate = h2JdbcTemplate("upload_purpose_migration_test");
        jdbcTemplate.execute(
                "CREATE TABLE upload_tickets ("
                        + "id UUID PRIMARY KEY, "
                        + "purpose VARCHAR(50) NOT NULL, "
                        + "CONSTRAINT upload_tickets_purpose_check "
                        + "CHECK (purpose IN ('PROFILE_PICTURE', 'VEHICLE_DOCUMENT'))"
                        + ")"
        );
        jdbcTemplate.update(
                "INSERT INTO upload_tickets (id, purpose) VALUES (?, ?)",
                UUID.randomUUID(),
                "VEHICLE_DOCUMENT"
        );
        when(vehicleRepository.count()).thenReturn(1L);

        CommandLineRunner runner = new DataInitializer().initDatabase(
                vehicleRepository,
                authService,
                jdbcTemplate
        );
        runner.run();
        runner.run();

        jdbcTemplate.update(
                "INSERT INTO upload_tickets (id, purpose) VALUES (?, ?)",
                UUID.randomUUID(),
                "LICENSE_DOCUMENT"
        );

        Integer licenseRows = jdbcTemplate.queryForObject(
                "SELECT COUNT(*) FROM upload_tickets WHERE purpose = 'LICENSE_DOCUMENT'",
                Integer.class
        );
        assertThat(licenseRows).isEqualTo(1);
    }

    private JdbcTemplate h2JdbcTemplate(String databaseName) {
        SingleConnectionDataSource dataSource = new SingleConnectionDataSource(
                "jdbc:h2:mem:" + databaseName + ";DB_CLOSE_DELAY=-1",
                "sa",
                "",
                true
        );
        return new JdbcTemplate(dataSource);
    }
}
