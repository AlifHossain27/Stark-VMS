package com.example.backend.controller;

import com.example.backend.dto.DocumentResponse;
import com.example.backend.dto.PagedResponse;
import com.example.backend.entity.LicenseExpiryStatus;
import com.example.backend.exception.BadRequestException;
import com.example.backend.service.VehicleDocumentService;
import com.example.backend.util.PaginationUtils;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;
import java.util.Set;

@RestController
@RequestMapping("/api/documents/alerts")
public class DocumentAlertsController {

    private static final Set<String> ALLOWED_SORT_FIELDS = Set.of("expiryDate");
    private static final Sort DEFAULT_SORT = Sort.by(Sort.Direction.ASC, "expiryDate");

    private final VehicleDocumentService vehicleDocumentService;

    public DocumentAlertsController(VehicleDocumentService vehicleDocumentService) {
        this.vehicleDocumentService = vehicleDocumentService;
    }

    @GetMapping
    @PreAuthorize("hasAnyRole('ADMIN', 'USER')")
    public ResponseEntity<PagedResponse<DocumentResponse>> getAlerts(
            @RequestParam(required = false) String status,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size
    ) {
        if (status == null || status.isBlank()) {
            throw new BadRequestException(
                    "INVALID_STATUS",
                    "Query parameter 'status' is required and must be EXPIRED or EXPIRING_SOON",
                    Map.of("status", "required parameter")
            );
        }

        LicenseExpiryStatus expiryStatus;
        try {
            expiryStatus = LicenseExpiryStatus.valueOf(status.trim().toUpperCase());
        } catch (IllegalArgumentException e) {
            throw new BadRequestException(
                    "INVALID_STATUS",
                    "Invalid status '" + status + "': must be EXPIRED or EXPIRING_SOON",
                    Map.of("status", "must be EXPIRED or EXPIRING_SOON")
            );
        }

        if (expiryStatus != LicenseExpiryStatus.EXPIRED && expiryStatus != LicenseExpiryStatus.EXPIRING_SOON) {
            throw new BadRequestException(
                    "INVALID_STATUS",
                    "Alert status must be EXPIRED or EXPIRING_SOON",
                    Map.of("status", "must be EXPIRED or EXPIRING_SOON")
            );
        }

        Pageable pageable = PaginationUtils.createPageable(page, size, null, ALLOWED_SORT_FIELDS, DEFAULT_SORT);
        PagedResponse<DocumentResponse> response = vehicleDocumentService.getAlerts(expiryStatus, pageable);
        return ResponseEntity.ok(response);
    }
}
