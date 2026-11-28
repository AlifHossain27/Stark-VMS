package com.example.backend.controller;

import com.example.backend.dto.PresignRequest;
import com.example.backend.dto.PresignResponse;
import com.example.backend.entity.Role;
import com.example.backend.entity.UploadPurpose;
import com.example.backend.entity.User;
import com.example.backend.repository.UserRepository;
import com.example.backend.security.DatabaseUserJwtAuthenticationConverter;
import com.example.backend.security.JwtProperties;
import com.example.backend.security.RestAccessDeniedHandler;
import com.example.backend.security.RestAuthenticationEntryPoint;
import com.example.backend.security.SecurityConfig;
import com.example.backend.service.UploadPresignService;
import org.junit.jupiter.api.BeforeEach;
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
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(UploadController.class)
@Import({SecurityConfig.class, JwtProperties.class, RestAuthenticationEntryPoint.class, RestAccessDeniedHandler.class, DatabaseUserJwtAuthenticationConverter.class})
class UploadControllerTest {

    private static final JwtRequestPostProcessor ADMIN_JWT =
            jwt().jwt(b -> b.claim("email", "admin@stark.com").claim("role", "ADMIN"))
                    .authorities(new SimpleGrantedAuthority("ROLE_ADMIN"));

    private static final JwtRequestPostProcessor USER_JWT =
            jwt().jwt(b -> b.claim("email", "user@stark.com").claim("role", "USER"))
                    .authorities(new SimpleGrantedAuthority("ROLE_USER"));

    private static final JwtRequestPostProcessor DRIVER_JWT =
            jwt().jwt(b -> b.claim("email", "driver@stark.com").claim("role", "DRIVER"))
                    .authorities(new SimpleGrantedAuthority("ROLE_DRIVER"));

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private UploadPresignService uploadPresignService;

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

    @Test
    void presign_unauthenticated_shouldReturn401() throws Exception {
        String body = """
                {
                    "purpose": "PROFILE_PICTURE",
                    "fileName": "avatar.png",
                    "fileSize": 1024,
                    "contentType": "image/png"
                }
                """;

        mockMvc.perform(post("/api/uploads/presign")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401));
    }

    @Test
    void presign_asUser_shouldReturn403() throws Exception {
        String body = """
                {
                    "purpose": "PROFILE_PICTURE",
                    "fileName": "avatar.png",
                    "fileSize": 1024,
                    "contentType": "image/png"
                }
                """;

        mockMvc.perform(post("/api/uploads/presign")
                        .with(USER_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.status").value(403));
    }

    @Test
    void presign_asAdmin_shouldReturn200() throws Exception {
        UUID uploadId = UUID.randomUUID();
        PresignResponse response = new PresignResponse(
                uploadId,
                "https://upload.url",
                "PUT",
                Map.of(),
                null,
                "https://utfs.io/f/key123",
                Instant.now().plusSeconds(900)
        );

        when(uploadPresignService.presignUpload(eq("admin@stark.com"), any(PresignRequest.class)))
                .thenReturn(response);

        String body = """
                {
                    "purpose": "VEHICLE_DOCUMENT",
                    "fileName": "document.pdf",
                    "fileSize": 1024,
                    "contentType": "application/pdf"
                }
                """;

        mockMvc.perform(post("/api/uploads/presign")
                        .with(ADMIN_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.uploadId").value(uploadId.toString()))
                .andExpect(jsonPath("$.method").value("PUT"))
                .andExpect(jsonPath("$.fileUrl").value("https://utfs.io/f/key123"));
    }

    @Test
    void presign_asDriver_shouldReturn200() throws Exception {
        UUID uploadId = UUID.randomUUID();
        PresignResponse response = new PresignResponse(
                uploadId,
                "https://upload.url",
                "PUT",
                Map.of(),
                null,
                "https://utfs.io/f/driverKey",
                Instant.now().plusSeconds(900)
        );

        when(uploadPresignService.presignUpload(eq("driver@stark.com"), any(PresignRequest.class)))
                .thenReturn(response);

        String body = """
                {
                    "purpose": "PROFILE_PICTURE",
                    "fileName": "pic.jpg",
                    "fileSize": 2048,
                    "contentType": "image/jpeg"
                }
                """;

        mockMvc.perform(post("/api/uploads/presign")
                        .with(DRIVER_JWT)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.uploadId").value(uploadId.toString()))
                .andExpect(jsonPath("$.fileUrl").value("https://utfs.io/f/driverKey"));
    }
}

