package com.example.backend.controller;

import com.example.backend.dto.MaintenanceRequest;
import com.example.backend.dto.MaintenanceResponse;
import com.example.backend.dto.MaintenanceSummaryResponse;
import com.example.backend.dto.PagedResponse;
import com.example.backend.entity.MaintenanceType;
import com.example.backend.entity.Role;
import com.example.backend.entity.User;
import com.example.backend.exception.ResourceNotFoundException;
import com.example.backend.repository.UserRepository;
import com.example.backend.security.DatabaseUserJwtAuthenticationConverter;
import com.example.backend.security.JwtProperties;
import com.example.backend.security.RestAccessDeniedHandler;
import com.example.backend.security.RestAuthenticationEntryPoint;
import com.example.backend.security.SecurityConfig;
import com.example.backend.security.VehicleSecurityService;
import com.example.backend.service.MaintenanceService;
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

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doNothing;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@WebMvcTest(MaintenanceController.class)
@Import({SecurityConfig.class, JwtProperties.class, RestAuthenticationEntryPoint.class, RestAccessDeniedHandler.class, DatabaseUserJwtAuthenticationConverter.class})
class MaintenanceControllerTest {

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
    private MaintenanceService maintenanceService;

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

    private MaintenanceResponse sampleResponse() {
        return new MaintenanceResponse(
                10L, 1L, "DHAKA-METRO-GA-11-2233", LocalDate.of(2026, 10, 28),
                MaintenanceType.OIL_CHANGE, new BigDecimal("4500.00"), "Rahim Workshop",
                "Regular oil change", Instant.now(), Instant.now()
        );
    }

    @Test
    void getHistory_unauthenticated_returns401() throws Exception {
        mockMvc.perform(get("/api/vehicles/1/maintenance"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void getHistory_admin_returns200() throws Exception {
        when(vehicleSecurityService.canAccessVehicle(any(Authentication.class), eq(1L))).thenReturn(true);
        when(maintenanceService.getMaintenanceHistory(eq(1L), any(), any(), any(), any()))
                .thenReturn(new PagedResponse<>(List.of(sampleResponse()), 0, 10, 1, 1, true, true));

        mockMvc.perform(get("/api/vehicles/1/maintenance").with(ADMIN_JWT))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.content[0].id").value(10))
                .andExpect(jsonPath("$.content[0].cost").value(4500.00))
                .andExpect(jsonPath("$.totalElements").value(1));
    }

    @Test
    void getHistory_driverNotAssigned_returns403() throws Exception {
        when(vehicleSecurityService.canAccessVehicle(any(Authentication.class), eq(1L))).thenReturn(false);

        mockMvc.perform(get("/api/vehicles/1/maintenance").with(DRIVER_JWT))
                .andExpect(status().isForbidden());
    }

    @Test
    void getSummary_user_returns200() throws Exception {
        when(vehicleSecurityService.canAccessVehicle(any(Authentication.class), eq(1L))).thenReturn(true);
        when(maintenanceService.getSummary(1L))
                .thenReturn(new MaintenanceSummaryResponse(5, new BigDecimal("48250.00"), LocalDate.of(2026, 10, 28)));

        mockMvc.perform(get("/api/vehicles/1/maintenance/summary").with(USER_JWT))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.recordCount").value(5))
                .andExpect(jsonPath("$.totalCost").value(48250.00))
                .andExpect(jsonPath("$.lastServiceDate").value("2026-10-28"));
    }

    @Test
    void getRecord_success_returns200() throws Exception {
        when(vehicleSecurityService.canAccessVehicle(any(Authentication.class), eq(1L))).thenReturn(true);
        when(maintenanceService.getRecord(1L, 10L)).thenReturn(sampleResponse());

        mockMvc.perform(get("/api/vehicles/1/maintenance/10").with(USER_JWT))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(10))
                .andExpect(jsonPath("$.cost").value(4500.00));
    }

    @Test
    void createRecord_admin_returns201() throws Exception {
        when(vehicleSecurityService.canWriteMaintenance(any(Authentication.class), eq(1L))).thenReturn(true);
        when(maintenanceService.createRecord(eq(1L), any(MaintenanceRequest.class)))
                .thenReturn(sampleResponse());

        String json = """
                {
                    "serviceDate": "2026-10-28",
                    "maintenanceType": "OIL_CHANGE",
                    "cost": 4500.00,
                    "workshop": "Rahim Workshop",
                    "notes": "Regular oil change"
                }
                """;

        mockMvc.perform(post("/api/vehicles/1/maintenance")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isCreated())
                .andExpect(header().string("Location", "/api/vehicles/1/maintenance/10"))
                .andExpect(jsonPath("$.id").value(10))
                .andExpect(jsonPath("$.cost").value(4500.00));
    }

    @Test
    void createRecord_user_returns403() throws Exception {
        String json = """
                {
                    "serviceDate": "2026-10-28",
                    "maintenanceType": "OIL_CHANGE",
                    "cost": 4500.00,
                    "workshop": "Rahim Workshop"
                }
                """;

        mockMvc.perform(post("/api/vehicles/1/maintenance")
                        .with(USER_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isForbidden());
    }

    @Test
    void createRecord_assignedDriver_returns201() throws Exception {
        when(vehicleSecurityService.canWriteMaintenance(any(Authentication.class), eq(1L))).thenReturn(true);
        when(maintenanceService.createRecord(eq(1L), any(MaintenanceRequest.class)))
                .thenReturn(sampleResponse());

        String json = """
                {
                    "serviceDate": "2026-10-28",
                    "maintenanceType": "OIL_CHANGE",
                    "cost": 4500.00,
                    "workshop": "Rahim Workshop"
                }
                """;

        mockMvc.perform(post("/api/vehicles/1/maintenance")
                        .with(DRIVER_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").value(10));
    }

    @Test
    void createRecord_otherDriver_returns403() throws Exception {
        when(vehicleSecurityService.canWriteMaintenance(any(Authentication.class), eq(1L))).thenReturn(false);

        String json = """
                {
                    "serviceDate": "2026-10-28",
                    "maintenanceType": "OIL_CHANGE",
                    "cost": 4500.00,
                    "workshop": "Rahim Workshop"
                }
                """;

        mockMvc.perform(post("/api/vehicles/1/maintenance")
                        .with(DRIVER_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("ACCESS_DENIED"));

        verify(maintenanceService, never()).createRecord(eq(1L), any(MaintenanceRequest.class));
    }

    @Test
    void createRecord_unauthenticated_returns401() throws Exception {
        String json = """
                {
                    "serviceDate": "2026-10-28",
                    "maintenanceType": "OIL_CHANGE",
                    "cost": 4500.00,
                    "workshop": "Rahim Workshop"
                }
                """;

        mockMvc.perform(post("/api/vehicles/1/maintenance")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void updateRecord_admin_returns200() throws Exception {
        when(vehicleSecurityService.canWriteMaintenance(any(Authentication.class), eq(1L))).thenReturn(true);
        when(maintenanceService.updateRecord(eq(1L), eq(10L), any(MaintenanceRequest.class)))
                .thenReturn(sampleResponse());

        String json = """
                {
                    "serviceDate": "2026-10-28",
                    "maintenanceType": "OIL_CHANGE",
                    "cost": 4500.00,
                    "workshop": "Rahim Workshop"
                }
                """;

        mockMvc.perform(put("/api/vehicles/1/maintenance/10")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(10));
    }

    @Test
    void updateRecord_assignedDriver_returns200() throws Exception {
        when(vehicleSecurityService.canWriteMaintenance(any(Authentication.class), eq(1L))).thenReturn(true);
        when(maintenanceService.updateRecord(eq(1L), eq(10L), any(MaintenanceRequest.class)))
                .thenReturn(sampleResponse());

        String json = """
                {
                    "serviceDate": "2026-10-28",
                    "maintenanceType": "OIL_CHANGE",
                    "cost": 4500.00,
                    "workshop": "Rahim Workshop"
                }
                """;

        mockMvc.perform(put("/api/vehicles/1/maintenance/10")
                        .with(DRIVER_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(10));
    }

    @Test
    void updateRecord_otherDriver_returns403() throws Exception {
        when(vehicleSecurityService.canWriteMaintenance(any(Authentication.class), eq(1L))).thenReturn(false);

        String json = """
                {
                    "serviceDate": "2026-10-28",
                    "maintenanceType": "OIL_CHANGE",
                    "cost": 4500.00,
                    "workshop": "Rahim Workshop"
                }
                """;

        mockMvc.perform(put("/api/vehicles/1/maintenance/10")
                        .with(DRIVER_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("ACCESS_DENIED"));

        verify(maintenanceService, never()).updateRecord(eq(1L), eq(10L), any(MaintenanceRequest.class));
    }

    @Test
    void updateRecord_user_returns403() throws Exception {
        String json = """
                {
                    "serviceDate": "2026-10-28",
                    "maintenanceType": "OIL_CHANGE",
                    "cost": 4500.00,
                    "workshop": "Rahim Workshop"
                }
                """;

        mockMvc.perform(put("/api/vehicles/1/maintenance/10")
                        .with(USER_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isForbidden());
    }

    @Test
    void deleteRecord_driver_returns403() throws Exception {
        mockMvc.perform(delete("/api/vehicles/1/maintenance/10").with(DRIVER_JWT))
                .andExpect(status().isForbidden());

        verify(maintenanceService, never()).deleteRecord(1L, 10L);
    }

    @Test
    void updateRecord_unauthenticated_returns401() throws Exception {
        String json = """
                {
                    "serviceDate": "2026-10-28",
                    "maintenanceType": "OIL_CHANGE",
                    "cost": 4500.00,
                    "workshop": "Rahim Workshop"
                }
                """;

        mockMvc.perform(put("/api/vehicles/1/maintenance/10")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void deleteRecord_user_returns403() throws Exception {
        mockMvc.perform(delete("/api/vehicles/1/maintenance/10").with(USER_JWT))
                .andExpect(status().isForbidden());

        verify(maintenanceService, never()).deleteRecord(1L, 10L);
    }

    @Test
    void deleteRecord_unauthenticated_returns401() throws Exception {
        mockMvc.perform(delete("/api/vehicles/1/maintenance/10"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void deleteRecord_admin_returns204() throws Exception {
        doNothing().when(maintenanceService).deleteRecord(1L, 10L);

        mockMvc.perform(delete("/api/vehicles/1/maintenance/10").with(ADMIN_JWT))
                .andExpect(status().isNoContent());
    }
}
