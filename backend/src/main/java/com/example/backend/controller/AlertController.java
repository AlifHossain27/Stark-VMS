package com.example.backend.controller;

import com.example.backend.dto.AlertCountsResponse;
import com.example.backend.dto.AlertResponse;
import com.example.backend.dto.AlertType;
import com.example.backend.dto.PagedResponse;
import com.example.backend.entity.LicenseExpiryStatus;
import com.example.backend.exception.BadRequestException;
import com.example.backend.service.AlertService;
import com.example.backend.util.PaginationUtils;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;
import java.util.Set;

@RestController
@RequestMapping("/api/alerts")
public class AlertController {

    private static final Set<String> ALLOWED_SORT_FIELDS = Set.of("expiryDate", "type");
    private static final Sort DEFAULT_SORT = Sort.by(Sort.Direction.ASC, "expiryDate");

    private final AlertService alertService;

    public AlertController(AlertService alertService) {
        this.alertService = alertService;
    }

    @GetMapping
    @PreAuthorize("hasAnyRole('ADMIN', 'DRIVER')")
    public ResponseEntity<PagedResponse<AlertResponse>> getAlerts(
            @RequestParam(required = false) String status,
            @RequestParam(required = false) String type,
            @RequestParam(required = false) String q,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size,
            @RequestParam(required = false) String sort,
            Authentication authentication
    ) {
        LicenseExpiryStatus expiryStatus = parseStatus(status);
        AlertType alertType = parseType(type);
        Pageable pageable = PaginationUtils.createPageable(page, size, sort, ALLOWED_SORT_FIELDS, DEFAULT_SORT);

        return ResponseEntity.ok(
                alertService.getAlerts(expiryStatus, alertType, q, pageable, authentication.getName())
        );
    }

    @GetMapping("/counts")
    @PreAuthorize("hasAnyRole('ADMIN', 'DRIVER')")
    public ResponseEntity<AlertCountsResponse> getCounts(Authentication authentication) {
        return ResponseEntity.ok(alertService.getCounts(authentication.getName()));
    }

    private LicenseExpiryStatus parseStatus(String status) {
        if (status == null || status.isBlank()) {
            throw new BadRequestException(
                    "INVALID_STATUS",
                    "Query parameter 'status' is required and must be EXPIRED or EXPIRING_SOON",
                    Map.of("status", "required parameter")
            );
        }

        LicenseExpiryStatus parsed;
        try {
            parsed = LicenseExpiryStatus.valueOf(status.trim().toUpperCase());
        } catch (IllegalArgumentException e) {
            throw new BadRequestException(
                    "INVALID_STATUS",
                    "Invalid status '" + status + "': must be EXPIRED or EXPIRING_SOON",
                    Map.of("status", "must be EXPIRED or EXPIRING_SOON")
            );
        }

        if (parsed != LicenseExpiryStatus.EXPIRED && parsed != LicenseExpiryStatus.EXPIRING_SOON) {
            throw new BadRequestException(
                    "INVALID_STATUS",
                    "Alert status must be EXPIRED or EXPIRING_SOON",
                    Map.of("status", "must be EXPIRED or EXPIRING_SOON")
            );
        }
        return parsed;
    }

    private AlertType parseType(String type) {
        if (type == null || type.isBlank()) {
            return null;
        }
        try {
            return AlertType.valueOf(type.trim().toUpperCase());
        } catch (IllegalArgumentException e) {
            throw new BadRequestException(
                    "INVALID_ALERT_TYPE",
                    "Invalid alert type '" + type + "': must be DOCUMENT or DRIVER_LICENSE",
                    Map.of("type", "must be DOCUMENT or DRIVER_LICENSE")
            );
        }
    }
}
