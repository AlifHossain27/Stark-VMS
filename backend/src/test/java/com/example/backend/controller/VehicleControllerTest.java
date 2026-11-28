package com.example.backend.controller;

import com.example.backend.dto.VehicleRequest;
import com.example.backend.dto.VehicleResponse;
import com.example.backend.entity.VehicleStatus;
import com.example.backend.entity.VehicleType;
import com.example.backend.exception.DuplicateResourceException;
import com.example.backend.exception.ResourceNotFoundException;
import com.example.backend.security.JwtProperties;
import com.example.backend.security.RestAccessDeniedHandler;
import com.example.backend.security.RestAuthenticationEntryPoint;
import com.example.backend.security.SecurityConfig;
import com.example.backend.service.VehicleService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Instant;
import java.util.List;
import java.util.Map;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.example.backend.entity.Role;
import com.example.backend.entity.User;
import com.example.backend.repository.UserRepository;
import com.example.backend.security.DatabaseUserJwtAuthenticationConverter;
import com.example.backend.security.VehicleSecurityService;
import org.junit.jupiter.api.BeforeEach;
import java.util.Optional;

@WebMvcTest(VehicleController.class)
@Import({SecurityConfig.class, JwtProperties.class, RestAuthenticationEntryPoint.class, RestAccessDeniedHandler.class, DatabaseUserJwtAuthenticationConverter.class})
class VehicleControllerTest {

    private static final JwtRequestPostProcessor USER_JWT =
            jwt().jwt(b -> b.claim("email", "user@stark.com").claim("role", "USER"))
                 .authorities(new SimpleGrantedAuthority("ROLE_USER"));

    private static final JwtRequestPostProcessor ADMIN_JWT =
            jwt().jwt(b -> b.claim("email", "admin@stark.com").claim("role", "ADMIN"))
                 .authorities(new SimpleGrantedAuthority("ROLE_ADMIN"));

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private VehicleService vehicleService;

    @MockitoBean
    private UserRepository userRepository;

    @MockitoBean(name = "vehicleSecurityService")
    private VehicleSecurityService vehicleSecurityService;

    @BeforeEach
    void setUp() {
        User admin = new User("Admin", "admin@stark.com", "hash", Role.ADMIN);
        User user = new User("User", "user@stark.com", "hash", Role.USER);
        when(userRepository.findByEmailIgnoreCase("admin@stark.com")).thenReturn(Optional.of(admin));
        when(userRepository.findByEmailIgnoreCase("user@stark.com")).thenReturn(Optional.of(user));
        when(vehicleSecurityService.canAccessVehicle(any(), any())).thenReturn(true);
    }

    @Test
    void getAllVehicles_unauthenticated_shouldReturn401() throws Exception {
        mockMvc.perform(get("/api/vehicles")
                        .contentType(MediaType.APPLICATION_JSON))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401));
    }

    @Test
    void getVehicles_shouldReturn200AndPagedResponse() throws Exception {
        VehicleResponse response = new VehicleResponse(
                1L,
                "DHAKA-METRO-GA-11-2233",
                "Toyota",
                "Hiace",
                "Stark Logistics",
                VehicleType.VAN,
                VehicleStatus.ACTIVE,
                null,
                0L,
                1L,
                Instant.parse("2026-11-09T12:00:00Z"),
                Instant.parse("2026-11-09T12:00:00Z")
        );

        when(vehicleService.getVehicles(any(), any(), any(), any(), any(), any(), any(), anyBoolean()))
                .thenReturn(new com.example.backend.dto.PagedResponse<>(List.of(response), 0, 10, 1, 1, true, true));

        mockMvc.perform(get("/api/vehicles")
                        .with(USER_JWT)
                        .contentType(MediaType.APPLICATION_JSON))
                .andExpect(status().isOk())
                .andExpect(content().contentType(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.content").isArray())
                .andExpect(jsonPath("$.content.length()").value(1))
                .andExpect(jsonPath("$.content[0].id").value(1))
                .andExpect(jsonPath("$.content[0].vehicleNumber").value("DHAKA-METRO-GA-11-2233"))
                .andExpect(jsonPath("$.content[0].company").value("Stark Logistics"))
                .andExpect(jsonPath("$.content[0].vehicleType").value("VAN"))
                .andExpect(jsonPath("$.content[0].status").value("ACTIVE"))
                .andExpect(jsonPath("$.content[0].expiringSoonDocumentCount").value(1))
                .andExpect(jsonPath("$.totalElements").value(1));
    }

    @Test
    void getVehicleById_success_shouldReturn200() throws Exception {
        VehicleResponse response = new VehicleResponse(
                1L,
                "DHAKA-METRO-GA-11-2233",
                "Toyota",
                "Hiace",
                "Stark Logistics",
                VehicleType.VAN,
                VehicleStatus.ACTIVE,
                Instant.parse("2026-11-09T12:00:00Z"),
                Instant.parse("2026-11-09T12:00:00Z")
        );

        when(vehicleService.getVehicleById(eq(1L), anyBoolean())).thenReturn(response);

        mockMvc.perform(get("/api/vehicles/1")
                        .with(USER_JWT)
                        .contentType(MediaType.APPLICATION_JSON))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(1))
                .andExpect(jsonPath("$.brand").value("Toyota"))
                .andExpect(jsonPath("$.company").value("Stark Logistics"));
    }

    @Test
    void getVehicleById_adminReceivesPrivateDriverDetails() throws Exception {
        when(vehicleSecurityService.canViewPrivateDriverDetails(any(), eq(1L))).thenReturn(true);
        when(vehicleService.getVehicleById(eq(1L), eq(true))).thenReturn(new VehicleResponse(
                1L,
                "DHAKA-METRO-GA-11-2233",
                "Toyota",
                "Hiace",
                "Stark Logistics",
                VehicleType.VAN,
                VehicleStatus.ACTIVE,
                Instant.parse("2026-11-09T12:00:00Z"),
                Instant.parse("2026-11-09T12:00:00Z")
        ));

        mockMvc.perform(get("/api/vehicles/1")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON))
                .andExpect(status().isOk());

        verify(vehicleService).getVehicleById(1L, true);
    }

    @Test
    void getVehicleById_userDoesNotReceivePrivateDriverDetails() throws Exception {
        when(vehicleSecurityService.canViewPrivateDriverDetails(any(), eq(1L))).thenReturn(false);
        when(vehicleService.getVehicleById(eq(1L), eq(false))).thenReturn(new VehicleResponse(
                1L,
                "DHAKA-METRO-GA-11-2233",
                "Toyota",
                "Hiace",
                "Stark Logistics",
                VehicleType.VAN,
                VehicleStatus.ACTIVE,
                Instant.parse("2026-11-09T12:00:00Z"),
                Instant.parse("2026-11-09T12:00:00Z")
        ));

        mockMvc.perform(get("/api/vehicles/1")
                        .with(USER_JWT)
                        .contentType(MediaType.APPLICATION_JSON))
                .andExpect(status().isOk());

        verify(vehicleService).getVehicleById(1L, false);
    }

    @Test
    void getVehicleById_notFound_shouldReturn404() throws Exception {
        when(vehicleService.getVehicleById(eq(99L), anyBoolean()))
                .thenThrow(new ResourceNotFoundException("Vehicle not found with id 99"));

        mockMvc.perform(get("/api/vehicles/99")
                        .with(USER_JWT)
                        .contentType(MediaType.APPLICATION_JSON))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.status").value(404));
    }

    @Test
    void createVehicle_success_shouldReturn201WithLocation() throws Exception {
        VehicleResponse created = new VehicleResponse(
                10L,
                "DHAKA-METRO-GA-11-2233",
                "Toyota",
                "Hiace",
                "Stark Logistics",
                VehicleType.VAN,
                VehicleStatus.ACTIVE,
                Instant.parse("2026-11-09T12:00:00Z"),
                Instant.parse("2026-11-09T12:00:00Z")
        );

        when(vehicleService.createVehicle(any(VehicleRequest.class))).thenReturn(created);

        String jsonRequest = """
                {
                    "vehicleNumber": "dhaka-metro-ga-11-2233",
                    "brand": "Toyota",
                    "model": "Hiace",
                    "company": "Stark Logistics",
                    "vehicleType": "VAN",
                    "status": "ACTIVE"
                }
                """;

        mockMvc.perform(post("/api/vehicles")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(jsonRequest))
                .andExpect(status().isCreated())
                .andExpect(header().string("Location", "/api/vehicles/10"))
                .andExpect(jsonPath("$.id").value(10))
                .andExpect(jsonPath("$.company").value("Stark Logistics"));
    }

    @Test
    void createVehicle_missingCompany_shouldReturn400() throws Exception {
        String jsonRequest = """
                {
                    "vehicleNumber": "dhaka-metro-ga-11-2233",
                    "brand": "Toyota",
                    "model": "Hiace",
                    "vehicleType": "VAN"
                }
                """;

        mockMvc.perform(post("/api/vehicles")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(jsonRequest))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.status").value(400))
                .andExpect(jsonPath("$.fieldErrors.company").exists());
    }

    @Test
    void createVehicle_invalidVehicleType_shouldReturn400WithFieldErrors() throws Exception {
        String jsonRequest = """
                {
                    "vehicleNumber": "dhaka-metro-ga-11-2233",
                    "brand": "Toyota",
                    "model": "Hiace",
                    "company": "Stark Logistics",
                    "vehicleType": "SPACESHIP"
                }
                """;

        mockMvc.perform(post("/api/vehicles")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(jsonRequest))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.status").value(400))
                .andExpect(jsonPath("$.fieldErrors.vehicleType").exists());
    }

    @Test
    void createVehicle_invalidStatus_shouldReturn400WithFieldErrors() throws Exception {
        String jsonRequest = """
                {
                    "vehicleNumber": "dhaka-metro-ga-11-2233",
                    "brand": "Toyota",
                    "model": "Hiace",
                    "company": "Stark Logistics",
                    "vehicleType": "CAR",
                    "status": "DESTROYED"
                }
                """;

        mockMvc.perform(post("/api/vehicles")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(jsonRequest))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.status").value(400))
                .andExpect(jsonPath("$.fieldErrors.status").exists());
    }

    @Test
    void createVehicle_duplicateNumber_shouldReturn409() throws Exception {
        when(vehicleService.createVehicle(any(VehicleRequest.class)))
                .thenThrow(new DuplicateResourceException(
                        "Vehicle number DHAKA-METRO-GA-11-2233 already exists",
                        Map.of("vehicleNumber", "already exists")
                ));

        String jsonRequest = """
                {
                    "vehicleNumber": "dhaka-metro-ga-11-2233",
                    "brand": "Toyota",
                    "model": "Hiace",
                    "company": "Stark Logistics",
                    "vehicleType": "VAN"
                }
                """;

        mockMvc.perform(post("/api/vehicles")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(jsonRequest))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.status").value(409))
                .andExpect(jsonPath("$.fieldErrors.vehicleNumber").value("already exists"));
    }

    @Test
    void updateVehicle_success_shouldReturn200() throws Exception {
        VehicleResponse updated = new VehicleResponse(
                1L,
                "DHAKA-METRO-GA-11-2233",
                "Toyota Updated",
                "Hiace",
                "Stark Corp",
                VehicleType.VAN,
                VehicleStatus.MAINTENANCE,
                Instant.parse("2026-11-09T12:00:00Z"),
                Instant.parse("2026-11-09T12:00:00Z")
        );

        when(vehicleService.updateVehicle(eq(1L), any(VehicleRequest.class))).thenReturn(updated);

        String jsonRequest = """
                {
                    "vehicleNumber": "DHAKA-METRO-GA-11-2233",
                    "brand": "Toyota Updated",
                    "model": "Hiace",
                    "company": "Stark Corp",
                    "vehicleType": "VAN",
                    "status": "MAINTENANCE"
                }
                """;

        mockMvc.perform(put("/api/vehicles/1")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(jsonRequest))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.brand").value("Toyota Updated"))
                .andExpect(jsonPath("$.company").value("Stark Corp"))
                .andExpect(jsonPath("$.status").value("MAINTENANCE"));
    }

    @Test
    void updateVehicle_duplicateFromOtherVehicle_shouldReturn409() throws Exception {
        when(vehicleService.updateVehicle(eq(1L), any(VehicleRequest.class)))
                .thenThrow(new DuplicateResourceException(
                        "Vehicle number DHAKA-METRO-BA-12-3456 is already used by another vehicle",
                        Map.of("vehicleNumber", "already exists")
                ));

        String jsonRequest = """
                {
                    "vehicleNumber": "DHAKA-METRO-BA-12-3456",
                    "brand": "Toyota",
                    "model": "Hiace",
                    "company": "Stark Logistics",
                    "vehicleType": "VAN",
                    "status": "ACTIVE"
                }
                """;

        mockMvc.perform(put("/api/vehicles/1")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(jsonRequest))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.status").value(409));
    }

    @Test
    void deleteVehicle_asUser_shouldReturn403() throws Exception {
        mockMvc.perform(delete("/api/vehicles/1")
                        .with(USER_JWT))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.status").value(403))
                .andExpect(jsonPath("$.code").value("ACCESS_DENIED"));

        verify(vehicleService, never()).deleteVehicle(any());
    }

    @Test
    void deleteVehicle_asAdmin_shouldReturn204() throws Exception {
        doNothing().when(vehicleService).deleteVehicle(1L);

        mockMvc.perform(delete("/api/vehicles/1")
                        .with(ADMIN_JWT))
                .andExpect(status().isNoContent());

        verify(vehicleService).deleteVehicle(1L);
    }

    @Test
    void deleteVehicle_notFound_shouldReturn404() throws Exception {
        doThrow(new ResourceNotFoundException("Vehicle not found with id 99"))
                .when(vehicleService).deleteVehicle(99L);

        mockMvc.perform(delete("/api/vehicles/99")
                        .with(ADMIN_JWT))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.status").value(404));
    }

    @Test
    void updateVehicleStatus_asAdmin_shouldReturn200() throws Exception {
        VehicleResponse response = new VehicleResponse(
                1L, "DHAKA-METRO-GA-11-2233", "Toyota", "Hiace", "Stark Logistics",
                VehicleType.VAN, VehicleStatus.MAINTENANCE, null, 0L, 0L,
                Instant.now(), Instant.now()
        );
        when(vehicleService.updateVehicleStatus(1L, VehicleStatus.MAINTENANCE)).thenReturn(response);

        mockMvc.perform(patch("/api/vehicles/1/status")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\": \"MAINTENANCE\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("MAINTENANCE"));
    }

    @Test
    void updateVehicleStatus_asUser_shouldReturn403() throws Exception {
        mockMvc.perform(patch("/api/vehicles/1/status")
                        .with(USER_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\": \"MAINTENANCE\"}"))
                .andExpect(status().isForbidden());
    }

    @Test
    void updateVehicleStatus_invalidStatus_shouldReturn400() throws Exception {
        mockMvc.perform(patch("/api/vehicles/1/status")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\": \"INVALID_STATUS\"}"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void updateVehicleStatus_missingStatus_shouldReturn400() throws Exception {
        mockMvc.perform(patch("/api/vehicles/1/status")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isBadRequest());
    }
}
