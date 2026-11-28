package com.example.backend.controller;

import com.example.backend.dto.DashboardSummaryResponse;
import com.example.backend.entity.Role;
import com.example.backend.entity.User;
import com.example.backend.repository.UserRepository;
import com.example.backend.security.DatabaseUserJwtAuthenticationConverter;
import com.example.backend.security.JwtProperties;
import com.example.backend.security.RestAccessDeniedHandler;
import com.example.backend.security.RestAuthenticationEntryPoint;
import com.example.backend.security.SecurityConfig;
import com.example.backend.service.DashboardService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;

import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(DashboardController.class)
@Import({SecurityConfig.class, JwtProperties.class, RestAuthenticationEntryPoint.class, RestAccessDeniedHandler.class, DatabaseUserJwtAuthenticationConverter.class})
class DashboardControllerTest {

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
    private DashboardService dashboardService;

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

    private DashboardSummaryResponse sampleDashboard() {
        return new DashboardSummaryResponse(
                new DashboardSummaryResponse.VehiclesSummary(42, 30, 5, 7),
                new DashboardSummaryResponse.DriversSummary(20, 15, 3, 1, 1, 12, 3),
                new DashboardSummaryResponse.DocumentsSummary(96, 80, 9, 5, 2, 30),
                new DashboardSummaryResponse.MaintenanceStats(120, 6, new BigDecimal("18500.00"), new BigDecimal("412300.50"), List.of()),
                List.of(),
                List.of()
        );
    }

    @Test
    void getSummary_unauthenticated_returns401() throws Exception {
        mockMvc.perform(get("/api/dashboard/summary"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void getSummary_driver_returns403() throws Exception {
        mockMvc.perform(get("/api/dashboard/summary").with(DRIVER_JWT))
                .andExpect(status().isForbidden());
    }

    @Test
    void getSummary_admin_returns200() throws Exception {
        when(dashboardService.getSummary()).thenReturn(sampleDashboard());

        mockMvc.perform(get("/api/dashboard/summary").with(ADMIN_JWT))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.vehicles.total").value(42))
                .andExpect(jsonPath("$.drivers.available").value(3))
                .andExpect(jsonPath("$.documents.expiringSoonDays").value(30));
    }

    @Test
    void getSummary_user_returns200() throws Exception {
        when(dashboardService.getSummary()).thenReturn(sampleDashboard());

        mockMvc.perform(get("/api/dashboard/summary").with(USER_JWT))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.vehicles.total").value(42));
    }
}
