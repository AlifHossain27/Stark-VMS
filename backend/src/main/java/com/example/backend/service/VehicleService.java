package com.example.backend.service;

import com.example.backend.dto.PagedResponse;
import com.example.backend.dto.VehicleRequest;
import com.example.backend.dto.VehicleResponse;
import com.example.backend.entity.Driver;
import com.example.backend.entity.LicenseExpiryStatus;
import com.example.backend.entity.Vehicle;
import com.example.backend.entity.VehicleStatus;
import com.example.backend.entity.VehicleType;
import com.example.backend.entity.VerificationStatus;
import com.example.backend.exception.BadRequestException;
import com.example.backend.exception.ConflictException;
import com.example.backend.exception.DuplicateResourceException;
import com.example.backend.exception.ResourceNotFoundException;
import com.example.backend.repository.DriverRepository;
import com.example.backend.repository.MaintenanceRecordRepository;
import com.example.backend.repository.VehicleDocumentRepository;
import com.example.backend.repository.VehicleRepository;
import com.example.backend.specification.VehicleSpecifications;
import com.example.backend.storage.FileStorage;
import com.example.backend.util.ExpiryStatusCalculator;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;

@Service
public class VehicleService {

    private final VehicleRepository vehicleRepository;
    private final DriverRepository driverRepository;
    private final VehicleDocumentRepository vehicleDocumentRepository;
    private final MaintenanceRecordRepository maintenanceRecordRepository;
    private final FileStorage fileStorage;
    private final ExpiryStatusCalculator expiryStatusCalculator;

    public VehicleService(VehicleRepository vehicleRepository,
                          DriverRepository driverRepository,
                          VehicleDocumentRepository vehicleDocumentRepository,
                          MaintenanceRecordRepository maintenanceRecordRepository,
                          FileStorage fileStorage,
                          ExpiryStatusCalculator expiryStatusCalculator) {
        this.vehicleRepository = vehicleRepository;
        this.driverRepository = driverRepository;
        this.vehicleDocumentRepository = vehicleDocumentRepository;
        this.maintenanceRecordRepository = maintenanceRecordRepository;
        this.fileStorage = fileStorage;
        this.expiryStatusCalculator = expiryStatusCalculator;
    }

    @Transactional(readOnly = true)
    public List<VehicleResponse> getAllVehicles() {
        return getAllVehicles(false);
    }

    @Transactional(readOnly = true)
    public List<VehicleResponse> getAllVehicles(boolean includePrivateDriverDetails) {
        LocalDate today = expiryStatusCalculator != null && expiryStatusCalculator.getToday() != null
                ? expiryStatusCalculator.getToday()
                : LocalDate.now();
        LocalDate threshold = expiryStatusCalculator != null && expiryStatusCalculator.getWarningThreshold() != null
                ? expiryStatusCalculator.getWarningThreshold()
                : today.plusDays(30);
        List<Vehicle> vehicles = vehicleRepository.findAll();
        List<Long> vehicleIds = vehicles.stream().map(Vehicle::getId).toList();
        Map<Long, long[]> countMap = getAlertCountsForVehicles(vehicleIds, today, threshold);

        return vehicles.stream()
                .map(v -> {
                    long[] counts = countMap.getOrDefault(v.getId(), new long[]{0L, 0L});
                    return VehicleResponse.fromEntity(
                            v, counts[0], counts[1], expiryStatusCalculator, includePrivateDriverDetails
                    );
                })
                .toList();
    }

    @Transactional(readOnly = true)
    public PagedResponse<VehicleResponse> getVehicles(
            String q,
            VehicleStatus status,
            VehicleType vehicleType,
            String company,
            Boolean driverAssigned,
            LicenseExpiryStatus documentAlert,
            Pageable pageable
    ) {
        return getVehicles(q, status, vehicleType, company, driverAssigned, documentAlert, pageable, false);
    }

    @Transactional(readOnly = true)
    public PagedResponse<VehicleResponse> getVehicles(
            String q,
            VehicleStatus status,
            VehicleType vehicleType,
            String company,
            Boolean driverAssigned,
            LicenseExpiryStatus documentAlert,
            Pageable pageable,
            boolean includePrivateDriverDetails
    ) {
        LocalDate today = expiryStatusCalculator != null && expiryStatusCalculator.getToday() != null
                ? expiryStatusCalculator.getToday()
                : LocalDate.now();
        LocalDate threshold = expiryStatusCalculator != null && expiryStatusCalculator.getWarningThreshold() != null
                ? expiryStatusCalculator.getWarningThreshold()
                : today.plusDays(30);

        Specification<Vehicle> spec = VehicleSpecifications.build(
                q, status, vehicleType, company, driverAssigned, documentAlert, today, threshold
        );

        Page<Vehicle> page = vehicleRepository.findAll(spec, pageable);
        List<Long> vehicleIds = page.getContent().stream().map(Vehicle::getId).toList();
        Map<Long, long[]> countMap = getAlertCountsForVehicles(vehicleIds, today, threshold);

        List<VehicleResponse> content = page.getContent().stream()
                .map(v -> {
                    long[] counts = countMap.getOrDefault(v.getId(), new long[]{0L, 0L});
                    return VehicleResponse.fromEntity(
                            v, counts[0], counts[1], expiryStatusCalculator, includePrivateDriverDetails
                    );
                })
                .toList();

        return new PagedResponse<>(
                content,
                page.getNumber(),
                page.getSize(),
                page.getTotalElements(),
                page.getTotalPages(),
                page.isFirst(),
                page.isLast()
        );
    }

    @Transactional(readOnly = true)
    public VehicleResponse getVehicleById(Long id) {
        return getVehicleById(id, false);
    }

    @Transactional(readOnly = true)
    public VehicleResponse getVehicleById(Long id, boolean includePrivateDriverDetails) {
        Vehicle vehicle = vehicleRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Vehicle not found with id " + id));
        long[] counts = getAlertCountsForVehicle(id);
        return VehicleResponse.fromEntity(
                vehicle, counts[0], counts[1], expiryStatusCalculator, includePrivateDriverDetails
        );
    }

    @Transactional
    public VehicleResponse createVehicle(VehicleRequest request) {
        Driver driver = null;
        if (request.driverId() != null) {
            driver = driverRepository.findById(request.driverId())
                    .orElseThrow(() -> new BadRequestException(
                            "VALIDATION_ERROR",
                            "Driver not found with id " + request.driverId(),
                            Map.of("driverId", "Driver not found")
                    ));
        }

        String normalizedNumber = request.vehicleNumber().trim().toUpperCase();
        if (vehicleRepository.existsByVehicleNumberIgnoreCase(normalizedNumber)) {
            throw new DuplicateResourceException(
                    "Vehicle number " + normalizedNumber + " already exists",
                    Map.of("vehicleNumber", "already exists")
            );
        }

        VehicleStatus status = request.status() != null ? request.status() : VehicleStatus.ACTIVE;

        if (driver != null) {
            validateDriverAssignment(driver, status, null);
        }

        if (status == VehicleStatus.INACTIVE) {
            driver = null;
        }

        Vehicle vehicle = new Vehicle(
                normalizedNumber,
                request.brand().trim(),
                request.model().trim(),
                request.company().trim(),
                request.vehicleType(),
                status,
                driver
        );

        Vehicle saved = vehicleRepository.save(vehicle);
        return VehicleResponse.fromEntity(saved, 0L, 0L, expiryStatusCalculator, true);
    }

    @Transactional
    public VehicleResponse updateVehicle(Long id, VehicleRequest request) {
        Vehicle vehicle = vehicleRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Vehicle not found with id " + id));

        Driver driver = null;
        if (request.driverId() != null) {
            driver = driverRepository.findById(request.driverId())
                    .orElseThrow(() -> new BadRequestException(
                            "VALIDATION_ERROR",
                            "Driver not found with id " + request.driverId(),
                            Map.of("driverId", "Driver not found")
                    ));
        }

        String normalizedNumber = request.vehicleNumber().trim().toUpperCase();
        if (vehicleRepository.existsByVehicleNumberIgnoreCaseAndIdNot(normalizedNumber, id)) {
            throw new DuplicateResourceException(
                    "Vehicle number " + normalizedNumber + " is already used by another vehicle",
                    Map.of("vehicleNumber", "already exists")
            );
        }

        VehicleStatus status = request.status() != null ? request.status() : (vehicle.getStatus() != null ? vehicle.getStatus() : VehicleStatus.ACTIVE);

        if (driver != null) {
            validateDriverAssignment(driver, status, id);
        }

        applyStatus(vehicle, status);

        if (status != VehicleStatus.INACTIVE) {
            vehicle.setDriver(driver);
        }

        vehicle.setVehicleNumber(normalizedNumber);
        vehicle.setBrand(request.brand().trim());
        vehicle.setModel(request.model().trim());
        vehicle.setCompany(request.company().trim());
        vehicle.setVehicleType(request.vehicleType());

        Vehicle updated = vehicleRepository.save(vehicle);
        long[] counts = getAlertCountsForVehicle(id);
        return VehicleResponse.fromEntity(updated, counts[0], counts[1], expiryStatusCalculator, true);
    }

    @Transactional
    public VehicleResponse updateVehicleStatus(Long id, VehicleStatus newStatus) {
        Vehicle vehicle = vehicleRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Vehicle not found with id " + id));

        if (vehicle.getStatus() == newStatus) {
            long[] counts = getAlertCountsForVehicle(id);
            return VehicleResponse.fromEntity(vehicle, counts[0], counts[1], expiryStatusCalculator, true);
        }

        applyStatus(vehicle, newStatus);
        Vehicle updated = vehicleRepository.save(vehicle);
        long[] counts = getAlertCountsForVehicle(id);
        return VehicleResponse.fromEntity(updated, counts[0], counts[1], expiryStatusCalculator, true);
    }

    @Transactional
    public void deleteVehicle(Long id) {
        if (!vehicleRepository.existsById(id)) {
            throw new ResourceNotFoundException("Vehicle not found with id " + id);
        }

        if (maintenanceRecordRepository != null) {
            maintenanceRecordRepository.deleteByVehicleId(id);
        }

        List<com.example.backend.entity.VehicleDocument> documents = vehicleDocumentRepository != null
                ? vehicleDocumentRepository.findByVehicleId(id)
                : java.util.List.of();
        if (documents == null) {
            documents = java.util.List.of();
        }
        List<String> fileKeys = documents.stream()
                .map(com.example.backend.entity.VehicleDocument::getFileKey)
                .filter(java.util.Objects::nonNull)
                .toList();

        if (vehicleDocumentRepository != null) {
            vehicleDocumentRepository.deleteAll(documents);
        }
        vehicleRepository.deleteById(id);

        if (fileStorage != null) {
            for (String fileKey : fileKeys) {
                try {
                    fileStorage.delete(fileKey);
                } catch (Exception ignored) {
                }
            }
        }
    }

    private void applyStatus(Vehicle vehicle, VehicleStatus newStatus) {
        if (newStatus == VehicleStatus.INACTIVE) {
            vehicle.setDriver(null);
        }
        vehicle.setStatus(newStatus);
    }

    private long[] getAlertCountsForVehicle(Long vehicleId) {
        if (vehicleId == null || vehicleDocumentRepository == null) {
            return new long[]{0L, 0L};
        }
        LocalDate today = expiryStatusCalculator != null && expiryStatusCalculator.getToday() != null
                ? expiryStatusCalculator.getToday()
                : LocalDate.now();
        LocalDate threshold = expiryStatusCalculator != null && expiryStatusCalculator.getWarningThreshold() != null
                ? expiryStatusCalculator.getWarningThreshold()
                : today.plusDays(30);
        List<Object[]> rows = vehicleDocumentRepository.getAlertCountsForVehicleId(vehicleId, today, threshold);
        if (rows != null && !rows.isEmpty() && rows.get(0) != null) {
            Object[] row = rows.get(0);
            long expired = row[0] instanceof Number ? ((Number) row[0]).longValue() : 0L;
            long expiring = row[1] instanceof Number ? ((Number) row[1]).longValue() : 0L;
            return new long[]{expired, expiring};
        }
        return new long[]{0L, 0L};
    }

    private Map<Long, long[]> getAlertCountsForVehicles(List<Long> vehicleIds, LocalDate today, LocalDate threshold) {
        if (vehicleIds == null || vehicleIds.isEmpty() || vehicleDocumentRepository == null) {
            return Map.of();
        }
        List<Object[]> rows = vehicleDocumentRepository.getAlertCountsForVehicleIds(vehicleIds, today, threshold);
        Map<Long, long[]> map = new HashMap<>();
        if (rows != null) {
            for (Object[] row : rows) {
                if (row != null && row.length >= 3 && row[0] instanceof Number) {
                    Long vId = ((Number) row[0]).longValue();
                    long expired = row[1] instanceof Number ? ((Number) row[1]).longValue() : 0L;
                    long expiring = row[2] instanceof Number ? ((Number) row[2]).longValue() : 0L;
                    map.put(vId, new long[]{expired, expiring});
                }
            }
        }
        return map;
    }

    private void validateDriverAssignment(Driver driver, VehicleStatus vehicleStatus, Long currentVehicleId) {
        if (driver.getVerificationStatus() != VerificationStatus.VERIFIED) {
            throw new ConflictException(
                    "DRIVER_NOT_VERIFIED",
                    "Driver is not verified"
            );
        }

        if (expiryStatusCalculator.isExpired(driver.getLicenseExpiryDate())) {
            throw new ConflictException(
                    "DRIVER_LICENSE_EXPIRED",
                    "Driver license is expired"
            );
        }

        Optional<Vehicle> assignedVehicle = vehicleRepository.findByDriverId(driver.getId());
        if (assignedVehicle.isPresent()) {
            Vehicle existing = assignedVehicle.get();
            if (currentVehicleId == null || !existing.getId().equals(currentVehicleId)) {
                throw new ConflictException(
                        "DRIVER_ALREADY_ASSIGNED",
                        "Driver is already assigned to vehicle " + existing.getVehicleNumber()
                );
            }
        }

        if (vehicleStatus == VehicleStatus.INACTIVE) {
            throw new ConflictException(
                    "VEHICLE_INACTIVE",
                    "Cannot assign a driver to an inactive vehicle"
            );
        }
    }
}
