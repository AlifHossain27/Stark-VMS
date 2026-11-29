package com.example.backend.controller;

import com.example.backend.dto.AlertCountsResponse;
import com.example.backend.dto.AlertResponse;
import com.example.backend.dto.AlertType;
import com.example.backend.dto.PagedResponse;
import com.example.backend.entity.LicenseExpiryStatus;
import com.example.backend.entity.Role;
import com.example.backend.entity.User;
import com.example.backend.repository.UserRepository;
import com.example.backend.security.DatabaseUserJwtAuthenticationConverter;
import com.example.backend.security.JwtProperties;
import com.example.backend.security.RestAccessDeniedHandler;
import com.example.backend.security.RestAuthenticationEntryPoint;
import com.example.backend.security.SecurityConfig;
import com.example.backend.service.AlertService;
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

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(AlertController.class)
@Import({SecurityConfig.class, JwtProperties.class, RestAuthenticationEntryPoint.class,
        RestAccessDeniedHandler.class, DatabaseUserJwtAuthenticationConverter.class})
class AlertControllerTest {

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
    private AlertService alertService;

    @MockitoBean
    private UserRepository userRepository;

    @BeforeEach
    void setUp() {
        when(userRepository.findByEmailIgnoreCase("admin@stark.com"))
                .thenReturn(Optional.of(new User("Admin", "admin@stark.com", "hash", Role.ADMIN)));
        when(userRepository.findByEmailIgnoreCase("user@stark.com"))
                .thenReturn(Optional.of(new User("User", "user@stark.com", "hash", Role.USER)));
        when(userRepository.findByEmailIgnoreCase("driver@stark.com"))
                .thenReturn(Optional.of(new User("Driver", "driver@stark.com", "hash", Role.DRIVER)));
    }

    @Test
    void getAlerts_unauthenticated_returns401() throws Exception {
        mockMvc.perform(get("/api/alerts?status=EXPIRED"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void getAlerts_user_returns403() throws Exception {
        mockMvc.perform(get("/api/alerts?status=EXPIRED").with(USER_JWT))
                .andExpect(status().isForbidden());
    }

    @Test
    void getAlerts_driver_returnsOwnAlerts() throws Exception {
        when(alertService.getAlerts(
                eq(LicenseExpiryStatus.EXPIRED), isNull(), isNull(),
                any(Pageable.class), eq("driver@stark.com")
        )).thenReturn(new PagedResponse<>(List.of(), 0, 10, 0L, 0, true, true));

        mockMvc.perform(get("/api/alerts?status=EXPIRED").with(DRIVER_JWT))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content").isEmpty());

        verify(alertService).getAlerts(
                eq(LicenseExpiryStatus.EXPIRED), isNull(), isNull(),
                any(Pageable.class), eq("driver@stark.com")
        );
    }

    @Test
    void getAlerts_missingStatus_returns400() throws Exception {
        mockMvc.perform(get("/api/alerts").with(ADMIN_JWT))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("INVALID_STATUS"));
    }

    @Test
    void getAlerts_invalidType_returns400() throws Exception {
        mockMvc.perform(get("/api/alerts?status=EXPIRED&type=VEHICLE").with(ADMIN_JWT))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("INVALID_ALERT_TYPE"));
    }

    @Test
    void getAlerts_invalidSort_returns400() throws Exception {
        mockMvc.perform(get("/api/alerts?status=EXPIRED&sort=fullName,asc").with(ADMIN_JWT))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("INVALID_SORT"));
    }

    @Test
    void getAlerts_admin_returnsUnifiedAlerts() throws Exception {
        AlertResponse licenseAlert = new AlertResponse(
                "DRIVER_LICENSE-5", "DRIVER_LICENSE", 5L,
                "Rahim Uddin", "DL-12345", null, 5L, "Rahim Uddin", "DL-12345",
                "VERIFIED", LocalDate.of(2026, 12, 5), LicenseExpiryStatus.EXPIRING_SOON,
                9L, "DHAKA-METRO-GA-11-2233", "https://utfs.io/f/license.pdf",
                "license.pdf", null, "application/pdf", null, null
        );
        when(alertService.getAlerts(
                eq(LicenseExpiryStatus.EXPIRING_SOON), eq(AlertType.DRIVER_LICENSE),
                eq("rahim"), any(Pageable.class), eq("admin@stark.com")
        )).thenReturn(new PagedResponse<>(
                List.of(licenseAlert), 0, 10, 1L, 1, true, true
        ));

        mockMvc.perform(get("/api/alerts?status=EXPIRING_SOON&type=DRIVER_LICENSE&q=rahim")
                        .with(ADMIN_JWT))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content[0].type").value("DRIVER_LICENSE"))
                .andExpect(jsonPath("$.content[0].driverName").value("Rahim Uddin"))
                .andExpect(jsonPath("$.content[0].expiryStatus").value("EXPIRING_SOON"))
                .andExpect(jsonPath("$.totalElements").value(1));
    }

    @Test
    void getCounts_unauthenticated_returns401() throws Exception {
        mockMvc.perform(get("/api/alerts/counts"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void getCounts_user_returns403() throws Exception {
        mockMvc.perform(get("/api/alerts/counts").with(USER_JWT))
                .andExpect(status().isForbidden());
    }

    @Test
    void getCounts_driver_returnsOwnCounts() throws Exception {
        when(alertService.getCounts("driver@stark.com"))
                .thenReturn(new AlertCountsResponse(2L, 1L));

        mockMvc.perform(get("/api/alerts/counts").with(DRIVER_JWT))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.expiringSoon").value(2))
                .andExpect(jsonPath("$.expired").value(1));

        verify(alertService).getCounts("driver@stark.com");
    }

    @Test
    void getCounts_admin_returnsBothCounts() throws Exception {
        when(alertService.getCounts("admin@stark.com"))
                .thenReturn(new AlertCountsResponse(3L, 1L));

        mockMvc.perform(get("/api/alerts/counts").with(ADMIN_JWT))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.expiringSoon").value(3))
                .andExpect(jsonPath("$.expired").value(1));

        verify(alertService).getCounts("admin@stark.com");
    }

    @Test
    void getAlerts_admin_defaultsTypeAndSearchToNull() throws Exception {
        when(alertService.getAlerts(
                eq(LicenseExpiryStatus.EXPIRED), isNull(), isNull(),
                any(Pageable.class), eq("admin@stark.com")
        )).thenReturn(new PagedResponse<>(List.of(), 0, 10, 0L, 0, true, true));

        mockMvc.perform(get("/api/alerts?status=EXPIRED").with(ADMIN_JWT))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content").isEmpty());

        verify(alertService).getAlerts(
                eq(LicenseExpiryStatus.EXPIRED), isNull(), isNull(),
                any(Pageable.class), eq("admin@stark.com")
        );
    }
}
