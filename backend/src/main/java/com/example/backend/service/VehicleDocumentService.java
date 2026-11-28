package com.example.backend.service;

import com.example.backend.dto.DocumentRequest;
import com.example.backend.dto.DocumentResponse;
import com.example.backend.dto.PagedResponse;
import com.example.backend.entity.*;
import com.example.backend.exception.BadRequestException;
import com.example.backend.exception.ConflictException;
import com.example.backend.exception.ResourceNotFoundException;
import com.example.backend.repository.UserRepository;
import com.example.backend.repository.VehicleDocumentRepository;
import com.example.backend.repository.VehicleRepository;
import com.example.backend.storage.FileStorage;
import com.example.backend.util.ExpiryStatusCalculator;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;

@Service
public class VehicleDocumentService {

    private static final Logger log = LoggerFactory.getLogger(VehicleDocumentService.class);

    private final VehicleDocumentRepository vehicleDocumentRepository;
    private final VehicleRepository vehicleRepository;
    private final UserRepository userRepository;
    private final UploadTicketService uploadTicketService;
    private final FileStorage fileStorage;
    private final ExpiryStatusCalculator expiryStatusCalculator;

    public VehicleDocumentService(
            VehicleDocumentRepository vehicleDocumentRepository,
            VehicleRepository vehicleRepository,
            UserRepository userRepository,
            UploadTicketService uploadTicketService,
            FileStorage fileStorage,
            ExpiryStatusCalculator expiryStatusCalculator
    ) {
        this.vehicleDocumentRepository = vehicleDocumentRepository;
        this.vehicleRepository = vehicleRepository;
        this.userRepository = userRepository;
        this.uploadTicketService = uploadTicketService;
        this.fileStorage = fileStorage;
        this.expiryStatusCalculator = expiryStatusCalculator;
    }

    @Transactional(readOnly = true)
    public List<DocumentResponse> getDocuments(Long vehicleId, DocumentType documentType) {
        ensureVehicleExists(vehicleId);

        List<VehicleDocument> docs;
        if (documentType != null) {
            docs = vehicleDocumentRepository.findByVehicleIdAndDocumentTypeOrderByDocumentTypeAscExpiryDateAsc(vehicleId, documentType);
        } else {
            docs = vehicleDocumentRepository.findByVehicleIdOrderByDocumentTypeAscExpiryDateAsc(vehicleId);
        }

        return docs.stream().map(this::toResponse).toList();
    }

    @Transactional(readOnly = true)
    public DocumentResponse getDocumentById(Long vehicleId, Long id) {
        ensureVehicleExists(vehicleId);

        VehicleDocument doc = vehicleDocumentRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Document not found with id " + id));

        if (!doc.getVehicle().getId().equals(vehicleId)) {
            throw new ResourceNotFoundException("Document " + id + " does not belong to vehicle " + vehicleId);
        }

        return toResponse(doc);
    }

    @Transactional
    public DocumentResponse createDocument(Long vehicleId, DocumentRequest request, String userEmail) {
        Vehicle vehicle = vehicleRepository.findById(vehicleId)
                .orElseThrow(() -> new ResourceNotFoundException("Vehicle not found with id " + vehicleId));

        User user = userRepository.findByEmailIgnoreCase(userEmail.trim().toLowerCase())
                .orElseThrow(() -> new ResourceNotFoundException("User not found with email " + userEmail));

        if (request.uploadId() == null) {
            throw new BadRequestException(
                    "VALIDATION_ERROR",
                    "Upload ID is required",
                    Map.of("uploadId", "Upload ID is required")
            );
        }

        validateDocumentBusinessRules(vehicleId, request, null);

        UploadTicket ticket = uploadTicketService.validateAndConsumeTicket(
                request.uploadId(),
                user,
                UploadPurpose.VEHICLE_DOCUMENT
        );

        VehicleDocument doc = new VehicleDocument();
        doc.setVehicle(vehicle);
        doc.setDocumentType(request.documentType());
        doc.setDocumentNumber(request.documentNumber() != null ? request.documentNumber().trim() : null);
        doc.setIssueDate(request.issueDate());
        doc.setExpiryDate(request.expiryDate());
        doc.setNotes(request.notes() != null ? request.notes().trim() : null);
        doc.setFileName(ticket.getFileName());
        doc.setFileSize(ticket.getFileSize());
        doc.setContentType(ticket.getContentType());
        doc.setFileUrl(ticket.getFileUrl());
        doc.setFileKey(ticket.getFileKey());
        doc.setUploadedBy(user);

        VehicleDocument saved = vehicleDocumentRepository.save(doc);
        return toResponse(saved);
    }

    @Transactional
    public DocumentResponse updateDocument(Long vehicleId, Long id, DocumentRequest request, String userEmail) {
        ensureVehicleExists(vehicleId);

        VehicleDocument doc = vehicleDocumentRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Document not found with id " + id));

        if (!doc.getVehicle().getId().equals(vehicleId)) {
            throw new ResourceNotFoundException("Document " + id + " does not belong to vehicle " + vehicleId);
        }

        User user = userRepository.findByEmailIgnoreCase(userEmail.trim().toLowerCase())
                .orElseThrow(() -> new ResourceNotFoundException("User not found with email " + userEmail));

        validateDocumentBusinessRules(vehicleId, request, id);

        String oldFileKey = null;
        if (request.uploadId() != null) {
            UploadTicket ticket = uploadTicketService.validateAndConsumeTicket(
                    request.uploadId(),
                    user,
                    UploadPurpose.VEHICLE_DOCUMENT
            );
            oldFileKey = doc.getFileKey();
            doc.setFileName(ticket.getFileName());
            doc.setFileSize(ticket.getFileSize());
            doc.setContentType(ticket.getContentType());
            doc.setFileUrl(ticket.getFileUrl());
            doc.setFileKey(ticket.getFileKey());
            doc.setUploadedBy(user);
        }

        doc.setDocumentType(request.documentType());
        doc.setDocumentNumber(request.documentNumber() != null ? request.documentNumber().trim() : null);
        doc.setIssueDate(request.issueDate());
        doc.setExpiryDate(request.expiryDate());
        doc.setNotes(request.notes() != null ? request.notes().trim() : null);

        VehicleDocument saved = vehicleDocumentRepository.save(doc);

        if (oldFileKey != null && !oldFileKey.isBlank()) {
            try {
                fileStorage.delete(oldFileKey);
            } catch (Exception e) {
                log.warn("Failed to delete old document file key {}: {}", oldFileKey, e.getMessage());
            }
        }

        return toResponse(saved);
    }

    @Transactional
    public void deleteDocument(Long vehicleId, Long id) {
        ensureVehicleExists(vehicleId);

        VehicleDocument doc = vehicleDocumentRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Document not found with id " + id));

        if (!doc.getVehicle().getId().equals(vehicleId)) {
            throw new ResourceNotFoundException("Document " + id + " does not belong to vehicle " + vehicleId);
        }

        String fileKey = doc.getFileKey();
        vehicleDocumentRepository.delete(doc);

        if (fileKey != null && !fileKey.isBlank()) {
            try {
                fileStorage.delete(fileKey);
            } catch (Exception e) {
                log.warn("Failed to delete document file key {}: {}", fileKey, e.getMessage());
            }
        }
    }

    @Transactional(readOnly = true)
    public PagedResponse<DocumentResponse> getAlerts(LicenseExpiryStatus status, Pageable pageable) {
        LocalDate today = expiryStatusCalculator.getToday();
        Page<VehicleDocument> page;

        if (status == LicenseExpiryStatus.EXPIRED) {
            page = vehicleDocumentRepository.findByExpiryDateLessThanOrderByExpiryDateAsc(today, pageable);
        } else if (status == LicenseExpiryStatus.EXPIRING_SOON) {
            LocalDate warningEnd = today.plusDays(expiryStatusCalculator.getWarningDays());
            page = vehicleDocumentRepository.findByExpiryDateBetweenOrderByExpiryDateAsc(today, warningEnd, pageable);
        } else {
            throw new BadRequestException(
                    "INVALID_STATUS",
                    "Alert status must be either EXPIRED or EXPIRING_SOON",
                    Map.of("status", "must be EXPIRED or EXPIRING_SOON")
            );
        }

        return PagedResponse.fromPage(page.map(this::toResponse));
    }

    private void ensureVehicleExists(Long vehicleId) {
        if (!vehicleRepository.existsById(vehicleId)) {
            throw new ResourceNotFoundException("Vehicle not found with id " + vehicleId);
        }
    }

    private void validateDocumentBusinessRules(Long vehicleId, DocumentRequest request, Long currentDocumentId) {
        if (request.documentType() != DocumentType.OTHER && request.expiryDate() == null) {
            throw new BadRequestException(
                    "VALIDATION_ERROR",
                    "Expiry date is required for document type " + request.documentType(),
                    Map.of("expiryDate", "Expiry date is required")
            );
        }

        if (request.issueDate() != null && request.expiryDate() != null && request.issueDate().isAfter(request.expiryDate())) {
            throw new BadRequestException(
                    "VALIDATION_ERROR",
                    "Issue date cannot be after expiry date",
                    Map.of("issueDate", "Issue date cannot be after expiry date")
            );
        }

        if (request.documentType() != DocumentType.OTHER) {
            boolean exists = currentDocumentId == null
                    ? vehicleDocumentRepository.existsByVehicleIdAndDocumentType(vehicleId, request.documentType())
                    : vehicleDocumentRepository.existsByVehicleIdAndDocumentTypeAndIdNot(vehicleId, request.documentType(), currentDocumentId);

            if (exists) {
                throw new ConflictException(
                        "DOCUMENT_ALREADY_EXISTS",
                        "A document of type " + request.documentType() + " already exists for this vehicle"
                );
            }
        }
    }

    public DocumentResponse toResponse(VehicleDocument doc) {
        LicenseExpiryStatus expiryStatus = expiryStatusCalculator.calculateStatus(doc.getExpiryDate());
        String uploadedByName = doc.getUploadedBy() != null ? doc.getUploadedBy().getFullName() : null;
        String vehicleNumber = doc.getVehicle() != null ? doc.getVehicle().getVehicleNumber() : null;
        Long vehicleId = doc.getVehicle() != null ? doc.getVehicle().getId() : null;

        return new DocumentResponse(
                doc.getId(),
                vehicleId,
                vehicleNumber,
                doc.getDocumentType(),
                doc.getDocumentNumber(),
                doc.getIssueDate(),
                doc.getExpiryDate(),
                expiryStatus,
                doc.getNotes(),
                doc.getFileName(),
                doc.getFileSize(),
                doc.getContentType(),
                doc.getFileUrl(),
                uploadedByName,
                doc.getCreatedAt(),
                doc.getUpdatedAt()
        );
    }
}
