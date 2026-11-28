package com.example.backend.service;

import com.example.backend.dto.MaintenanceRequest;
import com.example.backend.dto.MaintenanceResponse;
import com.example.backend.dto.MaintenanceSummaryResponse;
import com.example.backend.dto.PagedResponse;
import com.example.backend.entity.MaintenanceRecord;
import com.example.backend.entity.MaintenanceType;
import com.example.backend.entity.Vehicle;
import com.example.backend.exception.BadRequestException;
import com.example.backend.exception.ResourceNotFoundException;
import com.example.backend.repository.MaintenanceRecordRepository;
import com.example.backend.repository.VehicleRepository;
import com.example.backend.util.ExpiryStatusCalculator;
import jakarta.persistence.criteria.Predicate;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

@Service
public class MaintenanceService {

    private final MaintenanceRecordRepository maintenanceRecordRepository;
    private final VehicleRepository vehicleRepository;
    private final ExpiryStatusCalculator expiryStatusCalculator;

    public MaintenanceService(MaintenanceRecordRepository maintenanceRecordRepository,
                              VehicleRepository vehicleRepository,
                              ExpiryStatusCalculator expiryStatusCalculator) {
        this.maintenanceRecordRepository = maintenanceRecordRepository;
        this.vehicleRepository = vehicleRepository;
        this.expiryStatusCalculator = expiryStatusCalculator;
    }

    @Transactional(readOnly = true)
    public PagedResponse<MaintenanceResponse> getMaintenanceHistory(
            Long vehicleId,
            MaintenanceType maintenanceType,
            LocalDate from,
            LocalDate to,
            Pageable pageable
    ) {
        if (!vehicleRepository.existsById(vehicleId)) {
            throw new ResourceNotFoundException("Vehicle not found with id " + vehicleId);
        }

        if (from != null && to != null && from.isAfter(to)) {
            throw new BadRequestException(
                    "INVALID_DATE_RANGE",
                    "'from' date must be before or equal to 'to' date",
                    Map.of("from", "cannot be after 'to'")
            );
        }

        Specification<MaintenanceRecord> spec = (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();
            predicates.add(cb.equal(root.get("vehicle").get("id"), vehicleId));

            if (maintenanceType != null) {
                predicates.add(cb.equal(root.get("maintenanceType"), maintenanceType));
            }
            if (from != null) {
                predicates.add(cb.greaterThanOrEqualTo(root.get("serviceDate"), from));
            }
            if (to != null) {
                predicates.add(cb.lessThanOrEqualTo(root.get("serviceDate"), to));
            }

            return cb.and(predicates.toArray(new Predicate[0]));
        };

        Page<MaintenanceRecord> page = maintenanceRecordRepository.findAll(spec, pageable);
        List<MaintenanceResponse> content = page.getContent().stream()
                .map(MaintenanceResponse::fromEntity)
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
    public MaintenanceSummaryResponse getSummary(Long vehicleId) {
        if (!vehicleRepository.existsById(vehicleId)) {
            throw new ResourceNotFoundException("Vehicle not found with id " + vehicleId);
        }

        List<Object[]> rows = maintenanceRecordRepository.getVehicleMaintenanceSummary(vehicleId);
        if (rows != null && !rows.isEmpty() && rows.get(0) != null) {
            Object[] row = rows.get(0);
            long count = row[0] instanceof Number ? ((Number) row[0]).longValue() : 0L;
            BigDecimal cost = row[1] instanceof BigDecimal
                    ? (BigDecimal) row[1]
                    : (row[1] instanceof Number ? BigDecimal.valueOf(((Number) row[1]).doubleValue()) : BigDecimal.ZERO);
            LocalDate lastDate = row[2] instanceof LocalDate ? (LocalDate) row[2] : null;

            return new MaintenanceSummaryResponse(
                    count,
                    cost.setScale(2, RoundingMode.HALF_UP),
                    lastDate
            );
        }

        return new MaintenanceSummaryResponse(0L, BigDecimal.ZERO.setScale(2, RoundingMode.HALF_UP), null);
    }

    @Transactional(readOnly = true)
    public MaintenanceResponse getRecord(Long vehicleId, Long recordId) {
        if (!vehicleRepository.existsById(vehicleId)) {
            throw new ResourceNotFoundException("Vehicle not found with id " + vehicleId);
        }

        MaintenanceRecord record = maintenanceRecordRepository.findByIdAndVehicleId(recordId, vehicleId)
                .orElseThrow(() -> new ResourceNotFoundException("Maintenance record not found with id " + recordId));

        return MaintenanceResponse.fromEntity(record);
    }

    @Transactional
    public MaintenanceResponse createRecord(Long vehicleId, MaintenanceRequest request) {
        Vehicle vehicle = vehicleRepository.findById(vehicleId)
                .orElseThrow(() -> new ResourceNotFoundException("Vehicle not found with id " + vehicleId));

        validateRequest(request);

        BigDecimal cost = request.cost().setScale(2, RoundingMode.HALF_UP);
        MaintenanceRecord record = new MaintenanceRecord(
                vehicle,
                request.serviceDate(),
                request.maintenanceType(),
                cost,
                request.workshop().trim(),
                request.notes() != null ? request.notes().trim() : null
        );

        MaintenanceRecord saved = maintenanceRecordRepository.save(record);
        return MaintenanceResponse.fromEntity(saved);
    }

    @Transactional
    public MaintenanceResponse updateRecord(Long vehicleId, Long recordId, MaintenanceRequest request) {
        if (!vehicleRepository.existsById(vehicleId)) {
            throw new ResourceNotFoundException("Vehicle not found with id " + vehicleId);
        }

        MaintenanceRecord record = maintenanceRecordRepository.findByIdAndVehicleId(recordId, vehicleId)
                .orElseThrow(() -> new ResourceNotFoundException("Maintenance record not found with id " + recordId));

        validateRequest(request);

        BigDecimal cost = request.cost().setScale(2, RoundingMode.HALF_UP);
        record.setServiceDate(request.serviceDate());
        record.setMaintenanceType(request.maintenanceType());
        record.setCost(cost);
        record.setWorkshop(request.workshop().trim());
        record.setNotes(request.notes() != null ? request.notes().trim() : null);

        MaintenanceRecord updated = maintenanceRecordRepository.save(record);
        return MaintenanceResponse.fromEntity(updated);
    }

    @Transactional
    public void deleteRecord(Long vehicleId, Long recordId) {
        if (!vehicleRepository.existsById(vehicleId)) {
            throw new ResourceNotFoundException("Vehicle not found with id " + vehicleId);
        }

        MaintenanceRecord record = maintenanceRecordRepository.findByIdAndVehicleId(recordId, vehicleId)
                .orElseThrow(() -> new ResourceNotFoundException("Maintenance record not found with id " + recordId));

        maintenanceRecordRepository.delete(record);
    }

    private void validateRequest(MaintenanceRequest request) {
        LocalDate today = expiryStatusCalculator.getToday();
        if (request.serviceDate().isAfter(today)) {
            throw new BadRequestException(
                    "FUTURE_SERVICE_DATE",
                    "Service date cannot be in the future",
                    Map.of("serviceDate", "cannot be in the future")
            );
        }

        BigDecimal cost = request.cost();
        if (cost.compareTo(BigDecimal.ZERO) < 0) {
            throw new BadRequestException(
                    "INVALID_COST",
                    "Cost must be greater than or equal to 0",
                    Map.of("cost", "must be >= 0")
            );
        }

        if (cost.scale() > 2 && cost.stripTrailingZeros().scale() > 2) {
            throw new BadRequestException(
                    "INVALID_COST",
                    "Cost cannot have more than 2 decimal places",
                    Map.of("cost", "at most 2 decimal places allowed")
            );
        }

        int integerDigits = cost.precision() - cost.scale();
        if (integerDigits > 10) {
            throw new BadRequestException(
                    "INVALID_COST",
                    "Cost cannot have more than 10 integer digits",
                    Map.of("cost", "at most 10 integer digits allowed")
            );
        }

        if (request.workshop() == null || request.workshop().trim().isEmpty()) {
            throw new BadRequestException(
                    "VALIDATION_ERROR",
                    "Workshop is required",
                    Map.of("workshop", "must not be blank")
            );
        }
    }
}
