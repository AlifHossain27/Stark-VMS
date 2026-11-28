package com.example.backend.controller;

import com.example.backend.dto.PagedResponse;
import com.example.backend.dto.VehicleRequest;
import com.example.backend.dto.VehicleResponse;
import com.example.backend.dto.VehicleStatusRequest;
import com.example.backend.entity.LicenseExpiryStatus;
import com.example.backend.entity.VehicleStatus;
import com.example.backend.entity.VehicleType;
import com.example.backend.exception.BadRequestException;
import com.example.backend.security.VehicleSecurityService;
import com.example.backend.service.VehicleService;
import com.example.backend.util.PaginationUtils;
import jakarta.validation.Valid;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.net.URI;
import java.util.Map;
import java.util.Set;

@RestController
@RequestMapping("/api/vehicles")
public class VehicleController {

    private static final Set<String> ALLOWED_SORT_FIELDS = Set.of(
            "vehicleNumber", "brand", "model", "company", "vehicleType", "status", "createdAt"
    );
    private static final Set<String> CASE_INSENSITIVE_SORT_FIELDS = Set.of(
            "vehicleNumber", "brand", "model", "company"
    );
    private static final Sort DEFAULT_SORT = Sort.by(Sort.Direction.DESC, "createdAt");

    private final VehicleService vehicleService;
    private final VehicleSecurityService vehicleSecurityService;

    public VehicleController(VehicleService vehicleService, VehicleSecurityService vehicleSecurityService) {
        this.vehicleService = vehicleService;
        this.vehicleSecurityService = vehicleSecurityService;
    }

    @GetMapping
    @PreAuthorize("hasAnyRole('ADMIN', 'USER')")
    public ResponseEntity<PagedResponse<VehicleResponse>> getVehicles(
            @RequestParam(required = false) String q,
            @RequestParam(required = false) VehicleStatus status,
            @RequestParam(required = false) VehicleType vehicleType,
            @RequestParam(required = false) String company,
            @RequestParam(required = false) Boolean driverAssigned,
            @RequestParam(required = false) String documentAlert,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size,
            @RequestParam(required = false) String sort,
            Authentication authentication
    ) {
        LicenseExpiryStatus expiryAlert = null;
        if (documentAlert != null && !documentAlert.isBlank()) {
            try {
                expiryAlert = LicenseExpiryStatus.valueOf(documentAlert.trim().toUpperCase());
            } catch (IllegalArgumentException e) {
                throw new BadRequestException(
                        "INVALID_STATUS",
                        "Invalid documentAlert '" + documentAlert + "': must be EXPIRED or EXPIRING_SOON",
                        Map.of("documentAlert", "must be EXPIRED or EXPIRING_SOON")
                );
            }
            if (expiryAlert != LicenseExpiryStatus.EXPIRED && expiryAlert != LicenseExpiryStatus.EXPIRING_SOON) {
                throw new BadRequestException(
                        "INVALID_STATUS",
                        "documentAlert must be EXPIRED or EXPIRING_SOON",
                        Map.of("documentAlert", "must be EXPIRED or EXPIRING_SOON")
                );
            }
        }

        Pageable pageable = PaginationUtils.createPageable(
                page, size, sort, ALLOWED_SORT_FIELDS, DEFAULT_SORT, CASE_INSENSITIVE_SORT_FIELDS, "id"
        );

        boolean includePrivateDriverDetails =
                vehicleSecurityService.canViewPrivateDriverDetails(authentication, null);
        PagedResponse<VehicleResponse> response = vehicleService.getVehicles(
                q, status, vehicleType, company, driverAssigned, expiryAlert, pageable,
                includePrivateDriverDetails
        );
        return ResponseEntity.ok(response);
    }

    @GetMapping("/{id}")
    @PreAuthorize("@vehicleSecurityService.canAccessVehicle(authentication, #id)")
    public ResponseEntity<VehicleResponse> getVehicleById(
            @PathVariable Long id,
            Authentication authentication
    ) {
        boolean includePrivateDriverDetails =
                vehicleSecurityService.canViewPrivateDriverDetails(authentication, id);
        VehicleResponse vehicle = vehicleService.getVehicleById(id, includePrivateDriverDetails);
        return ResponseEntity.ok(vehicle);
    }

    @PostMapping
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<VehicleResponse> createVehicle(@Valid @RequestBody VehicleRequest request) {
        VehicleResponse created = vehicleService.createVehicle(request);
        URI location = URI.create("/api/vehicles/" + created.id());
        return ResponseEntity.created(location).body(created);
    }

    @PutMapping("/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<VehicleResponse> updateVehicle(
            @PathVariable Long id,
            @Valid @RequestBody VehicleRequest request
    ) {
        VehicleResponse updated = vehicleService.updateVehicle(id, request);
        return ResponseEntity.ok(updated);
    }

    @PatchMapping("/{id}/status")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<VehicleResponse> updateVehicleStatus(
            @PathVariable Long id,
            @Valid @RequestBody VehicleStatusRequest request
    ) {
        VehicleResponse updated = vehicleService.updateVehicleStatus(id, request.status());
        return ResponseEntity.ok(updated);
    }

    @DeleteMapping("/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<Void> deleteVehicle(@PathVariable Long id) {
        vehicleService.deleteVehicle(id);
        return ResponseEntity.noContent().build();
    }
}
