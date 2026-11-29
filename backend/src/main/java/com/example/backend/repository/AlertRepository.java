package com.example.backend.repository;

import com.example.backend.dto.AlertType;
import com.example.backend.entity.LicenseExpiryStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.sql.Date;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

/**
 * Reads alert identifiers from both source tables with one UNION query so the
 * unified list can be paginated and sorted on the server instead of merging
 * two independent pages in memory.
 */
@Repository
public class AlertRepository {

    public record AlertReference(AlertType type, Long sourceId) {
    }

    private static final String ALERT_ROWS = """
            WITH alert_rows AS (
                SELECT 'DOCUMENT' AS alert_type,
                       d.id AS alert_id,
                       d.expiry_date AS expiry_date,
                       COALESCE(NULLIF(TRIM(COALESCE(d.document_number, '')), ''),
                                d.file_name,
                                CAST(d.document_type AS VARCHAR(50))) AS search_text,
                       COALESCE(v.vehicle_number, '') AS secondary_text,
                       CAST(NULL AS BIGINT) AS driver_id,
                       d.vehicle_id AS vehicle_id
                FROM vehicle_documents d
                LEFT JOIN vehicles v ON v.id = d.vehicle_id
                UNION ALL
                SELECT 'DRIVER_LICENSE' AS alert_type,
                       dr.id AS alert_id,
                       dr.license_expiry_date AS expiry_date,
                       COALESCE(dr.full_name, '') AS search_text,
                       CONCAT(COALESCE(dr.license_number, ''), ' ', COALESCE(v.vehicle_number, '')) AS secondary_text,
                       dr.id AS driver_id,
                       CAST(NULL AS BIGINT) AS vehicle_id
                FROM drivers dr
                LEFT JOIN vehicles v ON v.driver_id = dr.id
            )
            """;

    private final JdbcTemplate jdbcTemplate;

    public AlertRepository(JdbcTemplate jdbcTemplate) {
        this.jdbcTemplate = jdbcTemplate;
    }

    public long count(
            LicenseExpiryStatus status,
            LocalDate today,
            LocalDate warningEnd,
            AlertType type,
            String query
    ) {
        return count(status, today, warningEnd, type, query, null, null);
    }

    public long count(
            LicenseExpiryStatus status,
            LocalDate today,
            LocalDate warningEnd,
            AlertType type,
            String query,
            Long driverId,
            Long vehicleId
    ) {
        List<Object> arguments = new ArrayList<>();
        String sql = ALERT_ROWS + "SELECT COUNT(*) FROM alert_rows"
                + buildWhere(status, today, warningEnd, type, query, driverId, vehicleId, arguments);
        Long count = jdbcTemplate.queryForObject(sql, Long.class, arguments.toArray());
        return count == null ? 0L : count;
    }

    public List<AlertReference> findReferences(
            LicenseExpiryStatus status,
            LocalDate today,
            LocalDate warningEnd,
            AlertType type,
            String query,
            String sortColumn,
            String direction,
            int limit,
            int offset
    ) {
        return findReferences(status, today, warningEnd, type, query, sortColumn, direction,
                limit, offset, null, null);
    }

    public List<AlertReference> findReferences(
            LicenseExpiryStatus status,
            LocalDate today,
            LocalDate warningEnd,
            AlertType type,
            String query,
            String sortColumn,
            String direction,
            int limit,
            int offset,
            Long driverId,
            Long vehicleId
    ) {
        List<Object> arguments = new ArrayList<>();
        String tieBreaker = "alert_type".equals(sortColumn)
                ? "alert_id " + direction
                : "alert_type " + direction + ", alert_id " + direction;
        String sql = ALERT_ROWS
                + "SELECT alert_type, alert_id FROM alert_rows"
                + buildWhere(status, today, warningEnd, type, query, driverId, vehicleId, arguments)
                + " ORDER BY " + sortColumn + " " + direction + ", " + tieBreaker
                + " LIMIT ? OFFSET ?";

        arguments.add(limit);
        arguments.add(offset);

        return jdbcTemplate.query(
                sql,
                (rs, rowNum) -> new AlertReference(
                        AlertType.valueOf(rs.getString("alert_type")),
                        rs.getLong("alert_id")
                ),
                arguments.toArray()
        );
    }

    private String buildWhere(
            LicenseExpiryStatus status,
            LocalDate today,
            LocalDate warningEnd,
            AlertType type,
            String query,
            Long driverId,
            Long vehicleId,
            List<Object> arguments
    ) {
        StringBuilder where = new StringBuilder(" WHERE 1 = 1");

        if (status == LicenseExpiryStatus.EXPIRED) {
            where.append(" AND expiry_date < ?");
            arguments.add(Date.valueOf(today));
        } else {
            where.append(" AND expiry_date >= ? AND expiry_date <= ?");
            arguments.add(Date.valueOf(today));
            arguments.add(Date.valueOf(warningEnd));
        }

        if (type != null) {
            where.append(" AND alert_type = ?");
            arguments.add(type.name());
        }

        if (query != null && !query.isBlank()) {
            where.append(" AND (LOWER(search_text) LIKE ? OR LOWER(secondary_text) LIKE ?)");
            arguments.add(query.toLowerCase(java.util.Locale.ROOT));
            arguments.add(query.toLowerCase(java.util.Locale.ROOT));
        }

        // Build the ownership predicate from the ids we actually have. Passing
        // untyped NULL parameters to "? IS NULL" is not portable to PostgreSQL.
        if (driverId != null && vehicleId != null) {
            where.append(" AND (")
                    .append("(alert_type = 'DOCUMENT' AND vehicle_id = ?)")
                    .append(" OR (alert_type = 'DRIVER_LICENSE' AND driver_id = ?)")
                    .append(")");
            arguments.add(vehicleId);
            arguments.add(driverId);
        } else if (driverId != null) {
            where.append(" AND alert_type = 'DRIVER_LICENSE' AND driver_id = ?");
            arguments.add(driverId);
        } else if (vehicleId != null) {
            where.append(" AND alert_type = 'DOCUMENT' AND vehicle_id = ?");
            arguments.add(vehicleId);
        }

        return where.toString();
    }
}
