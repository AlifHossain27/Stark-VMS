package com.example.backend.controller;

import com.example.backend.dto.DocumentRequest;
import com.example.backend.dto.DocumentResponse;
import com.example.backend.entity.DocumentType;
import com.example.backend.service.VehicleDocumentService;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.net.URI;
import java.util.List;

@RestController
@RequestMapping("/api/vehicles/{vehicleId}/documents")
public class VehicleDocumentController {

    private final VehicleDocumentService vehicleDocumentService;

    public VehicleDocumentController(VehicleDocumentService vehicleDocumentService) {
        this.vehicleDocumentService = vehicleDocumentService;
    }

    @GetMapping
    @PreAuthorize("@vehicleSecurityService.canAccessVehicle(authentication, #vehicleId)")
    public ResponseEntity<List<DocumentResponse>> getDocuments(
            @PathVariable Long vehicleId,
            @RequestParam(required = false) DocumentType documentType
    ) {
        List<DocumentResponse> documents = vehicleDocumentService.getDocuments(vehicleId, documentType);
        return ResponseEntity.ok(documents);
    }

    @GetMapping("/{id}")
    @PreAuthorize("@vehicleSecurityService.canAccessVehicle(authentication, #vehicleId)")
    public ResponseEntity<DocumentResponse> getDocumentById(
            @PathVariable Long vehicleId,
            @PathVariable Long id
    ) {
        DocumentResponse document = vehicleDocumentService.getDocumentById(vehicleId, id);
        return ResponseEntity.ok(document);
    }

    @PostMapping
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<DocumentResponse> createDocument(
            @PathVariable Long vehicleId,
            Authentication authentication,
            @Valid @RequestBody DocumentRequest request
    ) {
        DocumentResponse created = vehicleDocumentService.createDocument(vehicleId, request, authentication.getName());
        URI location = URI.create("/api/vehicles/" + vehicleId + "/documents/" + created.id());
        return ResponseEntity.created(location).body(created);
    }

    @PutMapping("/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<DocumentResponse> updateDocument(
            @PathVariable Long vehicleId,
            @PathVariable Long id,
            Authentication authentication,
            @Valid @RequestBody DocumentRequest request
    ) {
        DocumentResponse updated = vehicleDocumentService.updateDocument(vehicleId, id, request, authentication.getName());
        return ResponseEntity.ok(updated);
    }

    @DeleteMapping("/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<Void> deleteDocument(
            @PathVariable Long vehicleId,
            @PathVariable Long id
    ) {
        vehicleDocumentService.deleteDocument(vehicleId, id);
        return ResponseEntity.noContent().build();
    }
}
