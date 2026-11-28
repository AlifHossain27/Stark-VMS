package com.example.backend.controller;

import com.example.backend.dto.*;
import com.example.backend.entity.User;
import com.example.backend.entity.VerificationStatus;
import com.example.backend.repository.UserRepository;
import com.example.backend.service.DriverService;
import com.example.backend.util.PaginationUtils;
import jakarta.validation.Valid;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.net.URI;
import java.util.List;
import java.util.Set;

@RestController
@RequestMapping("/api/drivers")
public class DriverController {

    private static final Set<String> ALLOWED_SORT_FIELDS = Set.of(
            "fullName",
            "licenseExpiryDate",
            "verificationStatus",
            "submittedAt",
            "createdAt"
    );

    private static final Sort DEFAULT_SORT = Sort.by(new Sort.Order(Sort.Direction.DESC, "submittedAt").nullsLast());

    private final DriverService driverService;
    private final UserRepository userRepository;

    public DriverController(DriverService driverService, UserRepository userRepository) {
        this.driverService = driverService;
        this.userRepository = userRepository;
    }

    @GetMapping("/me")
    @PreAuthorize("hasRole('DRIVER')")
    public ResponseEntity<DriverResponse> getMe(Authentication authentication) {
        return ResponseEntity.ok(driverService.getMe(authentication.getName()));
    }

    @PutMapping("/me")
    @PreAuthorize("hasRole('DRIVER')")
    public ResponseEntity<DriverResponse> updateMe(
            Authentication authentication,
            @Valid @RequestBody DriverRequest request
    ) {
        return ResponseEntity.ok(driverService.updateMe(authentication.getName(), request));
    }

    @GetMapping
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<PagedResponse<DriverResponse>> getDrivers(
            @RequestParam(required = false) String q,
            @RequestParam(required = false) VerificationStatus verificationStatus,
            @RequestParam(required = false) Boolean available,
            @RequestParam(required = false) Integer page,
            @RequestParam(required = false) Integer size,
            @RequestParam(required = false) String sort
    ) {
        Pageable pageable = PaginationUtils.createPageable(page, size, sort, ALLOWED_SORT_FIELDS, DEFAULT_SORT);
        return ResponseEntity.ok(driverService.getDriversPaged(q, verificationStatus, available, pageable));
    }

    @GetMapping("/verified")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<List<VerifiedDriverResponse>> getVerifiedDrivers() {
        return ResponseEntity.ok(driverService.getVerifiedDrivers());
    }

    @GetMapping("/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<DriverResponse> getDriverById(@PathVariable Long id) {
        return ResponseEntity.ok(driverService.getDriverById(id));
    }

    @PostMapping
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<DriverResponse> createDriver(
            Authentication authentication,
            @Valid @RequestBody DriverRequest request
    ) {
        User admin = getAuthenticatedUser(authentication);
        DriverResponse created = driverService.createDriver(request, admin);
        return ResponseEntity
                .created(URI.create("/api/drivers/" + created.id()))
                .body(created);
    }

    @PutMapping("/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<DriverResponse> updateDriver(
            @PathVariable Long id,
            Authentication authentication,
            @Valid @RequestBody DriverRequest request
    ) {
        User admin = getAuthenticatedUser(authentication);
        return ResponseEntity.ok(driverService.updateDriver(id, request, admin));
    }

    @PostMapping("/{id}/verify")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<DriverResponse> verifyDriver(
            @PathVariable Long id,
            Authentication authentication
    ) {
        User admin = getAuthenticatedUser(authentication);
        return ResponseEntity.ok(driverService.verifyDriver(id, admin));
    }

    @PostMapping("/{id}/reject")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<DriverResponse> rejectDriver(
            @PathVariable Long id,
            @Valid @RequestBody RejectDriverRequest request
    ) {
        return ResponseEntity.ok(driverService.rejectDriver(id, request.reason()));
    }

    @DeleteMapping("/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<Void> deleteDriver(@PathVariable Long id) {
        driverService.deleteDriver(id);
        return ResponseEntity.noContent().build();
    }

    private User getAuthenticatedUser(Authentication authentication) {
        if (authentication == null) {
            return null;
        }
        return userRepository.findByEmailIgnoreCase(authentication.getName().trim().toLowerCase()).orElse(null);
    }
}
