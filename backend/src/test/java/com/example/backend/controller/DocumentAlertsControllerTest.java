package com.example.backend.controller;

import com.example.backend.dto.DocumentResponse;
import com.example.backend.dto.PagedResponse;
import com.example.backend.entity.DocumentType;
import com.example.backend.entity.LicenseExpiryStatus;
import com.example.backend.entity.Role;
import com.example.backend.entity.User;
import com.example.backend.repository.UserRepository;
import com.example.backend.security.DatabaseUserJwtAuthenticationConverter;
import com.example.backend.security.JwtProperties;
import com.example.backend.security.RestAccessDeniedHandler;
import com.example.backend.security.RestAuthenticationEntryPoint;
import com.example.backend.security.SecurityConfig;
import com.example.backend.service.VehicleDocumentService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.data.domain.Pageable;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(DocumentAlertsController.class)
@Import({SecurityConfig.class, JwtProperties.class, RestAuthenticationEntryPoint.class, RestAccessDeniedHandler.class, DatabaseUserJwtAuthenticationConverter.class})
class DocumentAlertsControllerTest {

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

    private DocumentResponse sampleResponse(Long id, Long vehicleId, LicenseExpiryStatus status) {
        return new DocumentResponse(
                id,
                vehicleId,
                "DHAKA-METRO-GA-11-2233",
                DocumentType.TAX_TOKEN,
                "TAX-12345",
                LocalDate.of(2024, 1, 1),
                LocalDate.of(2025, 1, 1),
                status,
                "Notes",
                "tax.pdf",
                1024L,
                "application/pdf",
                "https://utfs.io/f/tax.pdf",
                "Admin",
                Instant.now(),
                Instant.now()
        );
    }

    @Test
    void getAlerts_unauthenticated_returns401() throws Exception {
        mockMvc.perform(get("/api/documents/alerts?status=EXPIRED"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void getAlerts_driver_returns403() throws Exception {
        mockMvc.perform(get("/api/documents/alerts?status=EXPIRED").with(DRIVER_JWT))
                .andExpect(status().isForbidden());
    }

    @Test
    void getAlerts_missingStatus_returns400() throws Exception {
        mockMvc.perform(get("/api/documents/alerts").with(ADMIN_JWT))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("INVALID_STATUS"));
    }

    @Test
    void getAlerts_invalidStatus_returns400() throws Exception {
        mockMvc.perform(get("/api/documents/alerts?status=VALID").with(ADMIN_JWT))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("INVALID_STATUS"));
    }

    @Test
    void getAlerts_admin_expired_returns200() throws Exception {
        PagedResponse<DocumentResponse> page = new PagedResponse<>(
                List.of(sampleResponse(1L, 10L, LicenseExpiryStatus.EXPIRED)),
                0,
                20,
                1L,
                1,
                true,
                true
        );
        when(vehicleDocumentService.getAlerts(eq(LicenseExpiryStatus.EXPIRED), any(Pageable.class)))
                .thenReturn(page);

        mockMvc.perform(get("/api/documents/alerts?status=EXPIRED").with(ADMIN_JWT))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content[0].id").value(1))
                .andExpect(jsonPath("$.content[0].expiryStatus").value("EXPIRED"))
                .andExpect(jsonPath("$.totalElements").value(1));
    }

    @Test
    void getAlerts_user_expiringSoon_returns200() throws Exception {
        PagedResponse<DocumentResponse> page = new PagedResponse<>(
                List.of(sampleResponse(2L, 20L, LicenseExpiryStatus.EXPIRING_SOON)),
                0,
                20,
                1L,
                1,
                true,
                true
        );
        when(vehicleDocumentService.getAlerts(eq(LicenseExpiryStatus.EXPIRING_SOON), any(Pageable.class)))
                .thenReturn(page);

        mockMvc.perform(get("/api/documents/alerts?status=EXPIRING_SOON").with(USER_JWT))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content[0].id").value(2))
                .andExpect(jsonPath("$.content[0].expiryStatus").value("EXPIRING_SOON"));
    }

    @Test
    void getAlerts_invalidPagination_returns400() throws Exception {
        mockMvc.perform(get("/api/documents/alerts?status=EXPIRED&page=-1").with(ADMIN_JWT))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("INVALID_PAGE_PARAMS"));
    }
}
