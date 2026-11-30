package com.example.backend.controller;

import com.example.backend.dto.MaintenanceRequest;
import com.example.backend.dto.MaintenanceResponse;
import com.example.backend.dto.MaintenanceSummaryResponse;
import com.example.backend.dto.PagedResponse;
import com.example.backend.entity.MaintenanceType;
import com.example.backend.service.MaintenanceService;
import com.example.backend.util.PaginationUtils;
import jakarta.validation.Valid;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

import java.net.URI;
import java.time.LocalDate;
import java.util.Set;

@RestController
@RequestMapping("/api/vehicles/{vehicleId}/maintenance")
public class MaintenanceController {

    private static final Set<String> ALLOWED_SORT_FIELDS = Set.of(
            "serviceDate", "cost", "maintenanceType", "createdAt"
    );
    private static final Sort DEFAULT_SORT = Sort.by(Sort.Direction.DESC, "serviceDate");

    private final MaintenanceService maintenanceService;

    public MaintenanceController(MaintenanceService maintenanceService) {
        this.maintenanceService = maintenanceService;
    }

    @GetMapping
    @PreAuthorize("@vehicleSecurityService.canAccessVehicle(authentication, #vehicleId)")
    public ResponseEntity<PagedResponse<MaintenanceResponse>> getMaintenanceHistory(
            @PathVariable Long vehicleId,
            @RequestParam(required = false) MaintenanceType maintenanceType,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size,
            @RequestParam(required = false) String sort
    ) {
        Pageable pageable = PaginationUtils.createPageable(
                page, size, sort, ALLOWED_SORT_FIELDS, DEFAULT_SORT, Set.of(), "id"
        );

        PagedResponse<MaintenanceResponse> history = maintenanceService.getMaintenanceHistory(
                vehicleId, maintenanceType, from, to, pageable
        );
        return ResponseEntity.ok(history);
    }

    @GetMapping("/summary")
    @PreAuthorize("@vehicleSecurityService.canAccessVehicle(authentication, #vehicleId)")
    public ResponseEntity<MaintenanceSummaryResponse> getSummary(@PathVariable Long vehicleId) {
        MaintenanceSummaryResponse summary = maintenanceService.getSummary(vehicleId);
        return ResponseEntity.ok(summary);
    }

    @GetMapping("/{recordId}")
    @PreAuthorize("@vehicleSecurityService.canAccessVehicle(authentication, #vehicleId)")
    public ResponseEntity<MaintenanceResponse> getRecord(
            @PathVariable Long vehicleId,
            @PathVariable Long recordId
    ) {
        MaintenanceResponse record = maintenanceService.getRecord(vehicleId, recordId);
        return ResponseEntity.ok(record);
    }

    @PostMapping
    @PreAuthorize("@vehicleSecurityService.canWriteMaintenance(authentication, #vehicleId)")
    public ResponseEntity<MaintenanceResponse> createRecord(
            @PathVariable Long vehicleId,
            @Valid @RequestBody MaintenanceRequest request
    ) {
        MaintenanceResponse created = maintenanceService.createRecord(vehicleId, request);
        URI location = URI.create("/api/vehicles/" + vehicleId + "/maintenance/" + created.id());
        return ResponseEntity.created(location).body(created);
    }

    @PutMapping("/{recordId}")
    @PreAuthorize("@vehicleSecurityService.canWriteMaintenance(authentication, #vehicleId)")
    public ResponseEntity<MaintenanceResponse> updateRecord(
            @PathVariable Long vehicleId,
            @PathVariable Long recordId,
            @Valid @RequestBody MaintenanceRequest request
    ) {
        MaintenanceResponse updated = maintenanceService.updateRecord(vehicleId, recordId, request);
        return ResponseEntity.ok(updated);
    }

    @DeleteMapping("/{recordId}")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<Void> deleteRecord(
            @PathVariable Long vehicleId,
            @PathVariable Long recordId
    ) {
        maintenanceService.deleteRecord(vehicleId, recordId);
        return ResponseEntity.noContent().build();
    }
}
