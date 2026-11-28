package com.example.backend.service;

import com.example.backend.dto.DocumentRequest;
import com.example.backend.dto.DocumentResponse;
import com.example.backend.dto.PagedResponse;
import com.example.backend.entity.*;
import com.example.backend.exception.BadRequestException;
import com.example.backend.exception.ConflictException;
import com.example.backend.repository.UserRepository;
import com.example.backend.repository.VehicleDocumentRepository;
import com.example.backend.repository.VehicleRepository;
import com.example.backend.storage.FileStorage;
import com.example.backend.util.ExpiryStatusCalculator;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class VehicleDocumentServiceTest {

    @Mock
    private VehicleDocumentRepository vehicleDocumentRepository;

    @Mock
    private VehicleRepository vehicleRepository;

    @Mock
    private UserRepository userRepository;

    @Mock
    private UploadTicketService uploadTicketService;

    @Mock
    private FileStorage fileStorage;

    private ExpiryStatusCalculator expiryStatusCalculator;
    private VehicleDocumentService documentService;

    private Vehicle vehicle;
    private User adminUser;

    @BeforeEach
    void setUp() {
        expiryStatusCalculator = new ExpiryStatusCalculator("Asia/Dhaka", 30);
        documentService = new VehicleDocumentService(
                vehicleDocumentRepository,
                vehicleRepository,
                userRepository,
                uploadTicketService,
                fileStorage,
                expiryStatusCalculator
        );

        vehicle = new Vehicle("DHAKA-METRO-GA-11-2233", "Toyota", "Hiace", "Stark Logistics", VehicleType.VAN, VehicleStatus.ACTIVE);
        vehicle.setId(1L);

        adminUser = new User("Admin", "admin@stark.com", "hash", Role.ADMIN);
        adminUser.setId(1L);
    }

    @Test
    void createDocument_success_shouldReturnResponse() {
        UUID uploadId = UUID.randomUUID();
        DocumentRequest request = new DocumentRequest(
                uploadId,
                DocumentType.INSURANCE,
                "INS-001",
                LocalDate.now().minusDays(10),
                LocalDate.now().plusMonths(6),
                "Notes"
        );

        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle));
        when(userRepository.findByEmailIgnoreCase("admin@stark.com")).thenReturn(Optional.of(adminUser));
        when(vehicleDocumentRepository.existsByVehicleIdAndDocumentType(1L, DocumentType.INSURANCE)).thenReturn(false);

        UploadTicket ticket = new UploadTicket();
        ticket.setFileName("insurance.pdf");
        ticket.setFileSize(1000L);
        ticket.setContentType("application/pdf");
        ticket.setFileUrl("https://utfs.io/f/insKey");
        ticket.setFileKey("insKey");

        when(uploadTicketService.validateAndConsumeTicket(uploadId, adminUser, UploadPurpose.VEHICLE_DOCUMENT))
                .thenReturn(ticket);

        when(vehicleDocumentRepository.save(any(VehicleDocument.class))).thenAnswer(invocation -> {
            VehicleDocument doc = invocation.getArgument(0);
            doc.setId(10L);
            return doc;
        });

        DocumentResponse response = documentService.createDocument(1L, request, "admin@stark.com");

        assertThat(response).isNotNull();
        assertThat(response.id()).isEqualTo(10L);
        assertThat(response.documentType()).isEqualTo(DocumentType.INSURANCE);
        assertThat(response.fileUrl()).isEqualTo("https://utfs.io/f/insKey");
    }

    @Test
    void createDocument_duplicateNamedType_shouldThrowConflict() {
        UUID uploadId = UUID.randomUUID();
        DocumentRequest request = new DocumentRequest(
                uploadId,
                DocumentType.INSURANCE,
                "INS-002",
                LocalDate.now(),
                LocalDate.now().plusMonths(6),
                "Notes"
        );

        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle));
        when(userRepository.findByEmailIgnoreCase("admin@stark.com")).thenReturn(Optional.of(adminUser));
        when(vehicleDocumentRepository.existsByVehicleIdAndDocumentType(1L, DocumentType.INSURANCE)).thenReturn(true);

        assertThatThrownBy(() -> documentService.createDocument(1L, request, "admin@stark.com"))
                .isInstanceOf(ConflictException.class)
                .hasMessageContaining("already exists for this vehicle");
    }

    @Test
    void createDocument_otherType_canRepeat() {
        UUID uploadId = UUID.randomUUID();
        DocumentRequest request = new DocumentRequest(
                uploadId,
                DocumentType.OTHER,
                "OTHER-001",
                null,
                null,
                "Notes"
        );

        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle));
        when(userRepository.findByEmailIgnoreCase("admin@stark.com")).thenReturn(Optional.of(adminUser));

        UploadTicket ticket = new UploadTicket();
        ticket.setFileName("other.pdf");
        ticket.setFileSize(2000L);
        ticket.setContentType("application/pdf");
        ticket.setFileUrl("https://utfs.io/f/otherKey");
        ticket.setFileKey("otherKey");

        when(uploadTicketService.validateAndConsumeTicket(uploadId, adminUser, UploadPurpose.VEHICLE_DOCUMENT))
                .thenReturn(ticket);

        when(vehicleDocumentRepository.save(any(VehicleDocument.class))).thenAnswer(invocation -> {
            VehicleDocument doc = invocation.getArgument(0);
            doc.setId(20L);
            return doc;
        });

        DocumentResponse response = documentService.createDocument(1L, request, "admin@stark.com");
        assertThat(response.documentType()).isEqualTo(DocumentType.OTHER);
    }

    @Test
    void createDocument_missingExpiryOnNamedType_shouldThrowBadRequest() {
        DocumentRequest request = new DocumentRequest(
                UUID.randomUUID(),
                DocumentType.REGISTRATION,
                "REG-001",
                LocalDate.now(),
                null, // missing expiry
                null
        );

        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle));
        when(userRepository.findByEmailIgnoreCase("admin@stark.com")).thenReturn(Optional.of(adminUser));

        assertThatThrownBy(() -> documentService.createDocument(1L, request, "admin@stark.com"))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("Expiry date is required");
    }

    @Test
    void createDocument_issueDateAfterExpiry_shouldThrowBadRequest() {
        DocumentRequest request = new DocumentRequest(
                UUID.randomUUID(),
                DocumentType.REGISTRATION,
                "REG-001",
                LocalDate.now().plusDays(10), // issue after expiry
                LocalDate.now().plusDays(5),
                null
        );

        when(vehicleRepository.findById(1L)).thenReturn(Optional.of(vehicle));
        when(userRepository.findByEmailIgnoreCase("admin@stark.com")).thenReturn(Optional.of(adminUser));

        assertThatThrownBy(() -> documentService.createDocument(1L, request, "admin@stark.com"))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("Issue date cannot be after expiry date");
    }

    @Test
    void updateDocument_withNewUpload_shouldReplaceFileAndDeleteOld() {
        VehicleDocument existingDoc = new VehicleDocument();
        existingDoc.setId(5L);
        existingDoc.setVehicle(vehicle);
        existingDoc.setDocumentType(DocumentType.INSURANCE);
        existingDoc.setFileKey("oldKey");
        existingDoc.setFileUrl("https://utfs.io/f/oldKey");

        when(vehicleRepository.existsById(1L)).thenReturn(true);
        when(vehicleDocumentRepository.findById(5L)).thenReturn(Optional.of(existingDoc));
        when(userRepository.findByEmailIgnoreCase("admin@stark.com")).thenReturn(Optional.of(adminUser));
        when(vehicleDocumentRepository.existsByVehicleIdAndDocumentTypeAndIdNot(1L, DocumentType.INSURANCE, 5L)).thenReturn(false);

        UUID newUploadId = UUID.randomUUID();
        UploadTicket newTicket = new UploadTicket();
        newTicket.setFileName("new_ins.pdf");
        newTicket.setFileSize(3000L);
        newTicket.setContentType("application/pdf");
        newTicket.setFileUrl("https://utfs.io/f/newKey");
        newTicket.setFileKey("newKey");

        when(uploadTicketService.validateAndConsumeTicket(newUploadId, adminUser, UploadPurpose.VEHICLE_DOCUMENT))
                .thenReturn(newTicket);
        when(vehicleDocumentRepository.save(any(VehicleDocument.class))).thenAnswer(i -> i.getArgument(0));

        DocumentRequest request = new DocumentRequest(
                newUploadId,
                DocumentType.INSURANCE,
                "INS-NEW",
                LocalDate.now(),
                LocalDate.now().plusYears(1),
                "Updated"
        );

        DocumentResponse response = documentService.updateDocument(1L, 5L, request, "admin@stark.com");

        assertThat(response.fileUrl()).isEqualTo("https://utfs.io/f/newKey");
        verify(fileStorage).delete("oldKey");
    }

    @Test
    void deleteDocument_shouldDeleteRowAndStorageFile() {
        VehicleDocument doc = new VehicleDocument();
        doc.setId(8L);
        doc.setVehicle(vehicle);
        doc.setFileKey("keyToDelete");

        when(vehicleRepository.existsById(1L)).thenReturn(true);
        when(vehicleDocumentRepository.findById(8L)).thenReturn(Optional.of(doc));

        documentService.deleteDocument(1L, 8L);

        verify(vehicleDocumentRepository).delete(doc);
        verify(fileStorage).delete("keyToDelete");
    }

    @Test
    void getAlerts_expired_shouldQueryLessThanToday() {
        VehicleDocument doc = new VehicleDocument();
        doc.setId(1L);
        doc.setVehicle(vehicle);
        doc.setDocumentType(DocumentType.INSURANCE);
        doc.setExpiryDate(LocalDate.now(expiryStatusCalculator.getZoneId()).minusDays(1));
        doc.setUploadedBy(adminUser);
        doc.setFileName("file.pdf");
        doc.setFileSize(100L);
        doc.setContentType("application/pdf");
        doc.setFileUrl("https://utfs.io/f/x");
        doc.setFileKey("x");

        Pageable pageable = PageRequest.of(0, 10);
        when(vehicleDocumentRepository.findByExpiryDateLessThanOrderByExpiryDateAsc(any(), eq(pageable)))
                .thenReturn(new PageImpl<>(List.of(doc), pageable, 1));

        PagedResponse<DocumentResponse> alerts = documentService.getAlerts(LicenseExpiryStatus.EXPIRED, pageable);

        assertThat(alerts.content()).hasSize(1);
        assertThat(alerts.content().get(0).expiryStatus()).isEqualTo(LicenseExpiryStatus.EXPIRED);
    }
}
