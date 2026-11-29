package com.example.backend.service;

import com.example.backend.dto.AlertCountsResponse;
import com.example.backend.dto.AlertResponse;
import com.example.backend.dto.AlertType;
import com.example.backend.dto.DocumentResponse;
import com.example.backend.dto.PagedResponse;
import com.example.backend.entity.Driver;
import com.example.backend.entity.LicenseExpiryStatus;
import com.example.backend.entity.Role;
import com.example.backend.entity.User;
import com.example.backend.entity.Vehicle;
import com.example.backend.entity.VehicleDocument;
import com.example.backend.exception.BadRequestException;
import com.example.backend.repository.AlertRepository;
import com.example.backend.repository.DriverRepository;
import com.example.backend.repository.UserRepository;
import com.example.backend.repository.VehicleDocumentRepository;
import com.example.backend.repository.VehicleRepository;
import com.example.backend.util.ExpiryStatusCalculator;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
public class AlertService {

    private final AlertRepository alertRepository;
    private final VehicleDocumentRepository vehicleDocumentRepository;
    private final DriverRepository driverRepository;
    private final VehicleRepository vehicleRepository;
    private final UserRepository userRepository;
    private final VehicleDocumentService vehicleDocumentService;
    private final ExpiryStatusCalculator expiryStatusCalculator;

    public AlertService(
            AlertRepository alertRepository,
            VehicleDocumentRepository vehicleDocumentRepository,
            DriverRepository driverRepository,
            VehicleRepository vehicleRepository,
            UserRepository userRepository,
            VehicleDocumentService vehicleDocumentService,
            ExpiryStatusCalculator expiryStatusCalculator
    ) {
        this.alertRepository = alertRepository;
        this.vehicleDocumentRepository = vehicleDocumentRepository;
        this.driverRepository = driverRepository;
        this.vehicleRepository = vehicleRepository;
        this.userRepository = userRepository;
        this.vehicleDocumentService = vehicleDocumentService;
        this.expiryStatusCalculator = expiryStatusCalculator;
    }

    @Transactional(readOnly = true)
    public PagedResponse<AlertResponse> getAlerts(
            LicenseExpiryStatus status,
            AlertType type,
            String query,
            Pageable pageable,
            String userEmail
    ) {
        if (status != LicenseExpiryStatus.EXPIRED && status != LicenseExpiryStatus.EXPIRING_SOON) {
            throw new BadRequestException(
                    "INVALID_STATUS",
                    "Alert status must be EXPIRED or EXPIRING_SOON",
                    Map.of("status", "must be EXPIRED or EXPIRING_SOON")
            );
        }

        AlertScope scope = resolveScope(userEmail);
        LocalDate today = expiryStatusCalculator.getToday();
        LocalDate warningEnd = expiryStatusCalculator.getWarningThreshold();
        String searchPattern = buildSearchPattern(query);

        Sort.Order order = pageable.getSort().stream().findFirst().orElse(null);
        String sortColumn = resolveSortColumn(order);
        String direction = order == null ? "ASC" : order.getDirection().name();

        List<AlertRepository.AlertReference> references = alertRepository.findReferences(
                status,
                today,
                warningEnd,
                type,
                searchPattern,
                sortColumn,
                direction,
                pageable.getPageSize(),
                (int) pageable.getOffset(),
                scope.driverId(),
                scope.vehicleId()
        );

        long totalElements = alertRepository.count(
                status, today, warningEnd, type, searchPattern,
                scope.driverId(), scope.vehicleId()
        );
        List<AlertResponse> content = buildAlerts(references);

        Page<AlertResponse> page = new PageImpl<>(content, pageable, totalElements);
        return PagedResponse.fromPage(page);
    }

    @Transactional(readOnly = true)
    public AlertCountsResponse getCounts(String userEmail) {
        AlertScope scope = resolveScope(userEmail);
        LocalDate today = expiryStatusCalculator.getToday();
        LocalDate warningEnd = expiryStatusCalculator.getWarningThreshold();

        return new AlertCountsResponse(
                alertRepository.count(
                        LicenseExpiryStatus.EXPIRING_SOON, today, warningEnd, null, null,
                        scope.driverId(), scope.vehicleId()
                ),
                alertRepository.count(
                        LicenseExpiryStatus.EXPIRED, today, warningEnd, null, null,
                        scope.driverId(), scope.vehicleId()
                )
        );
    }

    private AlertScope resolveScope(String userEmail) {
        if (userEmail == null || userEmail.isBlank()) {
            throw new AccessDeniedException("User not found");
        }

        User user = userRepository.findByEmailIgnoreCase(userEmail.trim().toLowerCase())
                .orElseThrow(() -> new AccessDeniedException("User not found"));
        if (!user.isEnabled()) {
            throw new AccessDeniedException("User account is disabled");
        }

        if (user.getRole() == Role.ADMIN) {
            return new AlertScope(null, null);
        }

        if (user.getRole() == Role.DRIVER) {
            Driver driver = driverRepository.findByUserId(user.getId())
                    .orElseThrow(() -> new AccessDeniedException("Driver profile not found"));
            Vehicle vehicle = vehicleRepository.findByDriverUserId(user.getId()).orElse(null);
            Long vehicleId = vehicle == null ? null : vehicle.getId();
            return new AlertScope(driver.getId(), vehicleId);
        }

        throw new AccessDeniedException("Role is not allowed to view alerts");
    }

    private String buildSearchPattern(String query) {
        if (query == null || query.isBlank()) {
            return null;
        }
        return "%" + query.trim().toLowerCase(Locale.ROOT) + "%";
    }

    private String resolveSortColumn(Sort.Order order) {
        if (order == null) {
            return "expiry_date";
        }
        return switch (order.getProperty()) {
            case "type" -> "alert_type";
            case "expiryDate" -> "expiry_date";
            default -> "expiry_date";
        };
    }

    private List<AlertResponse> buildAlerts(List<AlertRepository.AlertReference> references) {
        if (references == null || references.isEmpty()) {
            return List.of();
        }

        List<Long> documentIds = references.stream()
                .filter(ref -> ref.type() == AlertType.DOCUMENT)
                .map(AlertRepository.AlertReference::sourceId)
                .toList();
        List<Long> driverIds = references.stream()
                .filter(ref -> ref.type() == AlertType.DRIVER_LICENSE)
                .map(AlertRepository.AlertReference::sourceId)
                .toList();

        Map<Long, DocumentResponse> documents = loadDocuments(documentIds);
        Map<Long, Driver> drivers = loadDrivers(driverIds);
        Map<Long, Vehicle> vehiclesByDriver = loadVehiclesByDriver(driverIds);

        List<AlertResponse> alerts = new ArrayList<>(references.size());
        for (AlertRepository.AlertReference reference : references) {
            if (reference.type() == AlertType.DOCUMENT) {
                DocumentResponse document = documents.get(reference.sourceId());
                if (document != null) {
                    alerts.add(toDocumentAlert(document));
                }
            } else {
                Driver driver = drivers.get(reference.sourceId());
                if (driver != null) {
                    alerts.add(toLicenseAlert(driver, vehiclesByDriver.get(driver.getId())));
                }
            }
        }
        return alerts;
    }

    private Map<Long, DocumentResponse> loadDocuments(List<Long> ids) {
        if (ids.isEmpty()) {
            return Map.of();
        }
        Map<Long, DocumentResponse> result = new HashMap<>();
        for (VehicleDocument document : vehicleDocumentRepository.findAllWithRelationsByIdIn(ids)) {
            result.put(document.getId(), vehicleDocumentService.toResponse(document));
        }
        return result;
    }

    private Map<Long, Driver> loadDrivers(List<Long> ids) {
        if (ids.isEmpty()) {
            return Map.of();
        }
        return driverRepository.findAllById(ids).stream()
                .collect(Collectors.toMap(Driver::getId, Function.identity()));
    }

    private Map<Long, Vehicle> loadVehiclesByDriver(List<Long> driverIds) {
        if (driverIds.isEmpty()) {
            return Map.of();
        }
        Map<Long, Vehicle> result = new HashMap<>();
        for (Vehicle vehicle : vehicleRepository.findAllByDriverIds(driverIds)) {
            if (vehicle.getDriver() != null) {
                result.put(vehicle.getDriver().getId(), vehicle);
            }
        }
        return result;
    }

    private AlertResponse toDocumentAlert(DocumentResponse document) {
        return new AlertResponse(
                "DOCUMENT-" + document.id(),
                AlertType.DOCUMENT.name(),
                document.id(),
                documentTitle(document),
                document.documentType() == null ? null : document.documentType().name(),
                document.documentType() == null ? null : document.documentType().name(),
                null,
                null,
                null,
                null,
                document.expiryDate(),
                document.expiryStatus(),
                document.vehicleId(),
                document.vehicleNumber(),
                document.fileUrl(),
                document.fileName(),
                document.fileSize(),
                document.contentType(),
                document.createdAt(),
                document.updatedAt()
        );
    }

    private String documentTitle(DocumentResponse document) {
        if (document.documentNumber() != null && !document.documentNumber().isBlank()) {
            return document.documentNumber();
        }
        if (document.fileName() != null && !document.fileName().isBlank()) {
            return document.fileName();
        }
        return document.documentType() == null ? "Document" : document.documentType().name();
    }

    private AlertResponse toLicenseAlert(Driver driver, Vehicle assignedVehicle) {
        return new AlertResponse(
                "DRIVER_LICENSE-" + driver.getId(),
                AlertType.DRIVER_LICENSE.name(),
                driver.getId(),
                driver.getFullName(),
                driver.getLicenseNumber(),
                null,
                driver.getId(),
                driver.getFullName(),
                driver.getLicenseNumber(),
                driver.getVerificationStatus() == null ? null : driver.getVerificationStatus().name(),
                driver.getLicenseExpiryDate(),
                expiryStatusCalculator.calculateStatus(driver.getLicenseExpiryDate()),
                assignedVehicle == null ? null : assignedVehicle.getId(),
                assignedVehicle == null ? null : assignedVehicle.getVehicleNumber(),
                driver.getLicenseDocumentUrl(),
                driver.getLicenseDocumentName(),
                null,
                driver.getLicenseDocumentContentType(),
                driver.getCreatedAt(),
                driver.getUpdatedAt()
        );
    }

    private record AlertScope(Long driverId, Long vehicleId) {
    }
}
