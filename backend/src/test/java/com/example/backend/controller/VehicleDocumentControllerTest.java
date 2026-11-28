package com.example.backend.controller;

import com.example.backend.dto.DocumentRequest;
import com.example.backend.dto.DocumentResponse;
import com.example.backend.entity.DocumentType;
import com.example.backend.entity.LicenseExpiryStatus;
import com.example.backend.entity.Role;
import com.example.backend.entity.User;
import com.example.backend.exception.ConflictException;
import com.example.backend.exception.ResourceNotFoundException;
import com.example.backend.repository.UserRepository;
import com.example.backend.security.DatabaseUserJwtAuthenticationConverter;
import com.example.backend.security.JwtProperties;
import com.example.backend.security.RestAccessDeniedHandler;
import com.example.backend.security.RestAuthenticationEntryPoint;
import com.example.backend.security.SecurityConfig;
import com.example.backend.security.VehicleSecurityService;
import com.example.backend.service.VehicleDocumentService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doNothing;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(VehicleDocumentController.class)
@Import({SecurityConfig.class, JwtProperties.class, RestAuthenticationEntryPoint.class, RestAccessDeniedHandler.class, DatabaseUserJwtAuthenticationConverter.class})
class VehicleDocumentControllerTest {

    private static final JwtRequestPostProcessor ADMIN_JWT =
            jwt().jwt(b -> b.subject("admin@stark.com").claim("email", "admin@stark.com").claim("role", "ADMIN"))
                    .authorities(new SimpleGrantedAuthority("ROLE_ADMIN"));

    private static final JwtRequestPostProcessor USER_JWT =
            jwt().jwt(b -> b.subject("user@stark.com").claim("email", "user@stark.com").claim("role", "USER"))
                    .authorities(new SimpleGrantedAuthority("ROLE_USER"));

    private static final JwtRequestPostProcessor DRIVER_JWT =
            jwt().jwt(b -> b.subject("driver@stark.com").claim("email", "driver@stark.com").claim("role", "DRIVER"))
                    .authorities(new SimpleGrantedAuthority("ROLE_DRIVER"));

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private VehicleDocumentService vehicleDocumentService;

    @MockitoBean(name = "vehicleSecurityService")
    private VehicleSecurityService vehicleSecurityService;

    @MockitoBean
    private UserRepository userRepository;

    @BeforeEach
    void setUp() {
        User admin = new User("Admin", "admin@stark.com", "hash", Role.ADMIN);
        User user = new User("User", "user@stark.com", "hash", Role.USER);
        User driver = new User("Driver", "driver@stark.com", "hash", Role.DRIVER);

        when(userRepository.findByEmailIgnoreCase("admin@stark.com")).thenReturn(Optional.of(admin));
        when(userRepository.findByEmailIgnoreCase("user@stark.com")).thenReturn(Optional.of(user));
        when(userRepository.findByEmailIgnoreCase("driver@stark.com")).thenReturn(Optional.of(driver));
    }

    private DocumentResponse sampleResponse(Long id, Long vehicleId, DocumentType type) {
        return new DocumentResponse(
                id,
                vehicleId,
                "DHAKA-METRO-GA-11-2233",
                type,
                "INS-12345",
                LocalDate.of(2026, 1, 1),
                LocalDate.of(2027, 1, 1),
                LicenseExpiryStatus.VALID,
                "Sample notes",
                "doc.pdf",
                1024L,
                "application/pdf",
                "https://utfs.io/f/doc.pdf",
                "Admin",
                Instant.now(),
                Instant.now()
        );
    }

    @Test
    void getDocuments_unauthenticated_returns401() throws Exception {
        mockMvc.perform(get("/api/vehicles/1/documents"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void getDocuments_admin_returns200() throws Exception {
        when(vehicleSecurityService.canAccessVehicle(any(Authentication.class), eq(1L))).thenReturn(true);
        when(vehicleDocumentService.getDocuments(1L, null))
                .thenReturn(List.of(sampleResponse(10L, 1L, DocumentType.INSURANCE)));

        mockMvc.perform(get("/api/vehicles/1/documents").with(ADMIN_JWT))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].id").value(10))
                .andExpect(jsonPath("$[0].documentType").value("INSURANCE"))
                .andExpect(jsonPath("$[0].fileUrl").value("https://utfs.io/f/doc.pdf"));
    }

    @Test
    void getDocuments_driverNotAssigned_returns403() throws Exception {
        when(vehicleSecurityService.canAccessVehicle(any(Authentication.class), eq(1L))).thenReturn(false);

        mockMvc.perform(get("/api/vehicles/1/documents").with(DRIVER_JWT))
                .andExpect(status().isForbidden());
    }

    @Test
    void getDocumentById_driverAssigned_returns200() throws Exception {
        when(vehicleSecurityService.canAccessVehicle(any(Authentication.class), eq(1L))).thenReturn(true);
        when(vehicleDocumentService.getDocumentById(1L, 10L))
                .thenReturn(sampleResponse(10L, 1L, DocumentType.INSURANCE));

        mockMvc.perform(get("/api/vehicles/1/documents/10").with(DRIVER_JWT))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(10))
                .andExpect(jsonPath("$.documentType").value("INSURANCE"));
    }

    @Test
    void getDocumentById_notFound_returns404() throws Exception {
        when(vehicleSecurityService.canAccessVehicle(any(Authentication.class), eq(1L))).thenReturn(true);
        when(vehicleDocumentService.getDocumentById(1L, 999L))
                .thenThrow(new ResourceNotFoundException("Vehicle not found with id 999"));

        mockMvc.perform(get("/api/vehicles/1/documents/999").with(ADMIN_JWT))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.status").value(404));
    }

    @Test
    void createDocument_admin_success201() throws Exception {
        UUID uploadId = UUID.randomUUID();
        when(vehicleDocumentService.createDocument(eq(1L), any(DocumentRequest.class), any()))
                .thenReturn(sampleResponse(10L, 1L, DocumentType.INSURANCE));

        String json = """
                {
                    "documentType": "INSURANCE",
                    "documentNumber": "INS-123",
                    "expiryDate": "2027-01-01",
                    "uploadId": "%s"
                }
                """.formatted(uploadId);

        mockMvc.perform(post("/api/vehicles/1/documents")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").value(10))
                .andExpect(jsonPath("$.documentType").value("INSURANCE"));
    }

    @Test
    void createDocument_user_returns403() throws Exception {
        UUID uploadId = UUID.randomUUID();
        String json = """
                {
                    "documentType": "INSURANCE",
                    "documentNumber": "INS-123",
                    "expiryDate": "2027-01-01",
                    "uploadId": "%s"
                }
                """.formatted(uploadId);

        mockMvc.perform(post("/api/vehicles/1/documents")
                        .with(USER_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isForbidden());
    }

    @Test
    void createDocument_driver_returns403() throws Exception {
        UUID uploadId = UUID.randomUUID();
        String json = """
                {
                    "documentType": "INSURANCE",
                    "documentNumber": "INS-123",
                    "expiryDate": "2027-01-01",
                    "uploadId": "%s"
                }
                """.formatted(uploadId);

        mockMvc.perform(post("/api/vehicles/1/documents")
                        .with(DRIVER_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isForbidden());
    }

    @Test
    void createDocument_duplicateNamedType_returns409() throws Exception {
        UUID uploadId = UUID.randomUUID();
        when(vehicleDocumentService.createDocument(eq(1L), any(DocumentRequest.class), any()))
                .thenThrow(new ConflictException("DOCUMENT_ALREADY_EXISTS", "A document of type INSURANCE already exists for this vehicle"));

        String json = """
                {
                    "documentType": "INSURANCE",
                    "documentNumber": "INS-123",
                    "expiryDate": "2027-01-01",
                    "uploadId": "%s"
                }
                """.formatted(uploadId);

        mockMvc.perform(post("/api/vehicles/1/documents")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("DOCUMENT_ALREADY_EXISTS"));
    }

    @Test
    void createDocument_validationFailure_returns400() throws Exception {
        // Missing required documentType triggers validation failure
        String json = """
                {
                    "notes": "some notes without documentType"
                }
                """;

        mockMvc.perform(post("/api/vehicles/1/documents")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error").value("Bad Request"));
    }

    @Test
    void updateDocument_admin_success200() throws Exception {
        when(vehicleDocumentService.updateDocument(eq(1L), eq(10L), any(DocumentRequest.class), any()))
                .thenReturn(sampleResponse(10L, 1L, DocumentType.INSURANCE));

        String json = """
                {
                    "documentType": "INSURANCE",
                    "documentNumber": "INS-999",
                    "expiryDate": "2028-01-01"
                }
                """;

        mockMvc.perform(put("/api/vehicles/1/documents/10")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(10));
    }

    @Test
    void updateDocument_user_returns403() throws Exception {
        String json = """
                {
                    "documentType": "INSURANCE",
                    "documentNumber": "INS-999",
                    "expiryDate": "2028-01-01"
                }
                """;

        mockMvc.perform(put("/api/vehicles/1/documents/10")
                        .with(USER_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isForbidden());
    }

    @Test
    void deleteDocument_admin_returns204() throws Exception {
        doNothing().when(vehicleDocumentService).deleteDocument(1L, 10L);

        mockMvc.perform(delete("/api/vehicles/1/documents/10").with(ADMIN_JWT))
                .andExpect(status().isNoContent());
    }

    @Test
    void deleteDocument_user_returns403() throws Exception {
        mockMvc.perform(delete("/api/vehicles/1/documents/10").with(USER_JWT))
                .andExpect(status().isForbidden());
    }

    @Test
    void deleteDocument_notFound_returns404() throws Exception {
        doThrow(new ResourceNotFoundException("Document not found"))
                .when(vehicleDocumentService).deleteDocument(1L, 999L);

        mockMvc.perform(delete("/api/vehicles/1/documents/999").with(ADMIN_JWT))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.status").value(404));
    }
}
