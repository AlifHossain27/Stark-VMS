package com.example.backend.controller;

import com.example.backend.dto.AuthResponse;
import com.example.backend.dto.LoginRequest;
import com.example.backend.dto.RegisterRequest;
import com.example.backend.dto.UserResponse;
import com.example.backend.entity.Role;
import com.example.backend.exception.AuthException;
import com.example.backend.security.JwtProperties;
import com.example.backend.security.RestAccessDeniedHandler;
import com.example.backend.security.RestAuthenticationEntryPoint;
import com.example.backend.security.SecurityConfig;
import com.example.backend.service.AuthService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.test.context.support.WithMockUser;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Instant;
import java.util.Map;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.example.backend.entity.User;
import com.example.backend.repository.UserRepository;
import com.example.backend.security.DatabaseUserJwtAuthenticationConverter;
import org.junit.jupiter.api.BeforeEach;
import java.util.Optional;

@WebMvcTest(AuthController.class)
@Import({SecurityConfig.class, JwtProperties.class, RestAuthenticationEntryPoint.class, RestAccessDeniedHandler.class, DatabaseUserJwtAuthenticationConverter.class})
class AuthControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private AuthService authService;

    @MockitoBean
    private UserRepository userRepository;

    @BeforeEach
    void setUp() {
        User user = new User("Tony Stark", "tony@stark.com", "hash", Role.USER);
        when(userRepository.findByEmailIgnoreCase("tony@stark.com")).thenReturn(Optional.of(user));
    }

    @Test
    void register_success_shouldReturn201() throws Exception {
        UserResponse userResponse = new UserResponse(1L, "Tony Stark", "tony@stark.com", Role.USER, Instant.now());
        AuthResponse authResponse = new AuthResponse("mock-jwt-token", 3600L, userResponse);

        when(authService.register(any(RegisterRequest.class))).thenReturn(authResponse);

        String json = """
                {
                    "fullName": "Tony Stark",
                    "email": "tony@stark.com",
                    "password": "Passw0rdX"
                }
                """;

        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.accessToken").value("mock-jwt-token"))
                .andExpect(jsonPath("$.tokenType").value("Bearer"))
                .andExpect(jsonPath("$.user.email").value("tony@stark.com"));
    }

    @Test
    void register_invalidInput_shouldReturn400() throws Exception {
        String json = """
                {
                    "fullName": "T",
                    "email": "not-an-email",
                    "password": "short"
                }
                """;

        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.status").value(400))
                .andExpect(jsonPath("$.fieldErrors.fullName").exists())
                .andExpect(jsonPath("$.fieldErrors.email").exists())
                .andExpect(jsonPath("$.fieldErrors.password").exists());
    }

    @Test
    void register_duplicateEmail_shouldReturn409() throws Exception {
        when(authService.register(any(RegisterRequest.class)))
                .thenThrow(new AuthException(
                        HttpStatus.CONFLICT,
                        "EMAIL_ALREADY_REGISTERED",
                        "An account with this email already exists",
                        Map.of("email", "already registered")
                ));

        String json = """
                {
                    "fullName": "Tony Stark",
                    "email": "tony@stark.com",
                    "password": "Passw0rdX"
                }
                """;

        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.status").value(409))
                .andExpect(jsonPath("$.code").value("EMAIL_ALREADY_REGISTERED"))
                .andExpect(jsonPath("$.fieldErrors.email").value("already registered"));
    }

    @Test
    void login_success_shouldReturn200() throws Exception {
        UserResponse userResponse = new UserResponse(1L, "Tony Stark", "tony@stark.com", Role.USER, Instant.now());
        AuthResponse authResponse = new AuthResponse("mock-jwt-token", 3600L, userResponse);

        when(authService.login(any(LoginRequest.class))).thenReturn(authResponse);

        String json = """
                {
                    "email": "tony@stark.com",
                    "password": "Passw0rdX"
                }
                """;

        mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.accessToken").value("mock-jwt-token"))
                .andExpect(jsonPath("$.user.fullName").value("Tony Stark"));
    }

    @Test
    void login_wrongCredentials_shouldReturn401() throws Exception {
        when(authService.login(any(LoginRequest.class)))
                .thenThrow(new AuthException(
                        HttpStatus.UNAUTHORIZED,
                        "INVALID_CREDENTIALS",
                        "Invalid email or password"
                ));

        String json = """
                {
                    "email": "tony@stark.com",
                    "password": "WrongPassword1"
                }
                """;

        mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("INVALID_CREDENTIALS"))
                .andExpect(jsonPath("$.message").value("Invalid email or password"));
    }

    @Test
    void getMe_withToken_shouldReturn200() throws Exception {
        UserResponse userResponse = new UserResponse(1L, "Tony Stark", "tony@stark.com", Role.USER, Instant.now());
        when(authService.getCurrentUser("tony@stark.com")).thenReturn(userResponse);

        mockMvc.perform(get("/api/auth/me")
                        .with(jwt().jwt(builder -> builder.claim("email", "tony@stark.com").claim("role", "USER"))
                                .authorities(new org.springframework.security.core.authority.SimpleGrantedAuthority("ROLE_USER"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email").value("tony@stark.com"))
                .andExpect(jsonPath("$.role").value("USER"));
    }

    @Test
    void getMe_withoutToken_shouldReturn401() throws Exception {
        mockMvc.perform(get("/api/auth/me"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401));
    }
}

