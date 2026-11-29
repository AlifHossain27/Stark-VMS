package com.example.backend.config;

import com.example.backend.entity.Vehicle;
import com.example.backend.entity.VehicleStatus;
import com.example.backend.entity.VehicleType;
import com.example.backend.repository.VehicleRepository;
import com.example.backend.service.AuthService;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.util.List;
import java.util.Locale;

@Configuration
public class DataInitializer {

    private static final String UPLOAD_PURPOSE_CHECK_SQL =
            "ALTER TABLE upload_tickets ADD CONSTRAINT upload_tickets_purpose_check "
                    + "CHECK (purpose IN ('PROFILE_PICTURE', 'LICENSE_DOCUMENT', 'VEHICLE_DOCUMENT'))";

    @Bean
    public CommandLineRunner initDatabase(VehicleRepository vehicleRepository, AuthService authService, org.springframework.jdbc.core.JdbcTemplate jdbcTemplate) {
        return args -> {
            try {
                jdbcTemplate.execute("ALTER TABLE users DROP CONSTRAINT IF EXISTS users_role_check");
                jdbcTemplate.execute("ALTER TABLE users ADD CONSTRAINT users_role_check CHECK (role IN ('ADMIN', 'USER', 'DRIVER'))");
            } catch (Exception ignored) {
            }

            ensureUploadPurposeConstraintIsCurrent(jdbcTemplate);

            authService.seedAdminIfConfigured();

            if (vehicleRepository.count() == 0) {
                Vehicle v1 = new Vehicle(
                        "DHAKA-METRO-GA-11-2233",
                        "Toyota",
                        "Hiace",
                        "Stark Logistics",
                        VehicleType.VAN,
                        VehicleStatus.ACTIVE
                );
                Vehicle v2 = new Vehicle(
                        "DHAKA-METRO-BA-12-3456",
                        "Hino",
                        "1J",
                        "Stark Transit",
                        VehicleType.BUS,
                        VehicleStatus.ACTIVE
                );
                Vehicle v3 = new Vehicle(
                        "DHAKA-METRO-CHA-55-6789",
                        "Honda",
                        "Civic",
                        "Stark Industries",
                        VehicleType.CAR,
                        VehicleStatus.MAINTENANCE
                );
                vehicleRepository.saveAll(List.of(v1, v2, v3));
            }
        };
    }

    private void ensureUploadPurposeConstraintIsCurrent(org.springframework.jdbc.core.JdbcTemplate jdbcTemplate) {
        List<String> checkConstraints = jdbcTemplate.queryForList(
                "SELECT constraint_name FROM information_schema.table_constraints "
                        + "WHERE UPPER(table_name) = 'UPLOAD_TICKETS' "
                        + "AND UPPER(constraint_type) = 'CHECK'",
                String.class
        );

        for (String constraintName : checkConstraints) {
            String clause = jdbcTemplate.queryForObject(
                    "SELECT check_clause FROM information_schema.check_constraints "
                            + "WHERE constraint_name = ?",
                    String.class,
                    constraintName
            );
            if (clause != null
                    && clause.toLowerCase(Locale.ROOT).contains("purpose")
                    && constraintName.matches("[A-Za-z0-9_]+")) {
                jdbcTemplate.execute(
                        "ALTER TABLE upload_tickets DROP CONSTRAINT IF EXISTS \"" + constraintName + "\""
                );
            }
        }

        jdbcTemplate.execute(
                "ALTER TABLE upload_tickets DROP CONSTRAINT IF EXISTS upload_tickets_purpose_check"
        );
        jdbcTemplate.execute(UPLOAD_PURPOSE_CHECK_SQL);
    }
}
