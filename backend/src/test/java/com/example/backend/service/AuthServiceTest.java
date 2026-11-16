package com.example.backend.service;

import com.example.backend.dto.AuthResponse;
import com.example.backend.dto.LoginRequest;
import com.example.backend.dto.RegisterRequest;
import com.example.backend.dto.UserResponse;
import com.example.backend.entity.Role;
import com.example.backend.entity.User;
import com.example.backend.exception.AuthException;
import com.example.backend.exception.ResourceNotFoundException;
import com.example.backend.repository.UserRepository;
import com.example.backend.security.JwtService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Instant;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class AuthServiceTest {

    @Mock
    private UserRepository userRepository;

    @Mock
    private PasswordEncoder passwordEncoder;

    @Mock
    private JwtService jwtService;

    @InjectMocks
    private AuthService authService;

    private User sampleUser;

    @BeforeEach
    void setUp() {
        sampleUser = new User("Tony Stark", "tony@stark.com", "$2a$10$hashedPassword", Role.USER);
        sampleUser.setId(1L);
        sampleUser.setCreatedAt(Instant.now());
        sampleUser.setUpdatedAt(Instant.now());
    }

    @Test
    void register_success_shouldHashPasswordAndReturnAuthResponse() {
        RegisterRequest request = new RegisterRequest("Tony Stark", "TONY@stark.com", "Passw0rdX");

        when(userRepository.existsByEmailIgnoreCase("tony@stark.com")).thenReturn(false);
        when(passwordEncoder.encode("Passw0rdX")).thenReturn("$2a$10$hashedPassword");
        when(userRepository.save(any(User.class))).thenAnswer(invocation -> {
            User u = invocation.getArgument(0);
            u.setId(1L);
            u.setCreatedAt(Instant.now());
            u.setUpdatedAt(Instant.now());
            return u;
        });
        when(jwtService.generateToken(any(User.class))).thenReturn("mock-jwt-token");
        when(jwtService.getExpirationSeconds()).thenReturn(3600L);

        AuthResponse response = authService.register(request);

        assertThat(response).isNotNull();
        assertThat(response.accessToken()).isEqualTo("mock-jwt-token");
        assertThat(response.tokenType()).isEqualTo("Bearer");
        assertThat(response.expiresIn()).isEqualTo(3600L);
        assertThat(response.user().email()).isEqualTo("tony@stark.com");
        assertThat(response.user().role()).isEqualTo(Role.USER);

        ArgumentCaptor<User> userCaptor = ArgumentCaptor.forClass(User.class);
        verify(userRepository).save(userCaptor.capture());
        User savedUser = userCaptor.getValue();
        assertThat(savedUser.getPasswordHash()).isEqualTo("$2a$10$hashedPassword");
        assertThat(savedUser.getPasswordHash()).isNotEqualTo("Passw0rdX");
    }

    @Test
    void register_duplicateEmail_shouldThrowAuthExceptionWithConflict() {
        RegisterRequest request = new RegisterRequest("Tony Stark", "tony@stark.com", "Passw0rdX");

        when(userRepository.existsByEmailIgnoreCase("tony@stark.com")).thenReturn(true);

        assertThatThrownBy(() -> authService.register(request))
                .isInstanceOf(AuthException.class)
                .satisfies(ex -> {
                    AuthException authEx = (AuthException) ex;
                    assertThat(authEx.getStatus()).isEqualTo(HttpStatus.CONFLICT);
                    assertThat(authEx.getCode()).isEqualTo("EMAIL_ALREADY_REGISTERED");
                    assertThat(authEx.getFieldErrors()).containsKey("email");
                });

        verify(userRepository, never()).save(any());
    }

    @Test
    void login_success_shouldReturnAuthResponse() {
        LoginRequest request = new LoginRequest("tony@stark.com", "Passw0rdX");

        when(userRepository.findByEmailIgnoreCase("tony@stark.com")).thenReturn(Optional.of(sampleUser));
        when(passwordEncoder.matches("Passw0rdX", "$2a$10$hashedPassword")).thenReturn(true);
        when(jwtService.generateToken(sampleUser)).thenReturn("mock-login-token");
        when(jwtService.getExpirationSeconds()).thenReturn(3600L);

        AuthResponse response = authService.login(request);

        assertThat(response.accessToken()).isEqualTo("mock-login-token");
        assertThat(response.user().email()).isEqualTo("tony@stark.com");
    }

    @Test
    void login_wrongPassword_shouldThrowUnauthorizedException() {
        LoginRequest request = new LoginRequest("tony@stark.com", "WrongPassword123");

        when(userRepository.findByEmailIgnoreCase("tony@stark.com")).thenReturn(Optional.of(sampleUser));
        when(passwordEncoder.matches("WrongPassword123", "$2a$10$hashedPassword")).thenReturn(false);

        assertThatThrownBy(() -> authService.login(request))
                .isInstanceOf(AuthException.class)
                .satisfies(ex -> {
                    AuthException authEx = (AuthException) ex;
                    assertThat(authEx.getStatus()).isEqualTo(HttpStatus.UNAUTHORIZED);
                    assertThat(authEx.getCode()).isEqualTo("INVALID_CREDENTIALS");
                    assertThat(authEx.getMessage()).isEqualTo("Invalid email or password");
                });
    }

    @Test
    void login_unknownEmail_shouldThrowUnauthorizedException() {
        LoginRequest request = new LoginRequest("unknown@stark.com", "Passw0rdX");

        when(userRepository.findByEmailIgnoreCase("unknown@stark.com")).thenReturn(Optional.empty());

        assertThatThrownBy(() -> authService.login(request))
                .isInstanceOf(AuthException.class)
                .satisfies(ex -> {
                    AuthException authEx = (AuthException) ex;
                    assertThat(authEx.getStatus()).isEqualTo(HttpStatus.UNAUTHORIZED);
                    assertThat(authEx.getCode()).isEqualTo("INVALID_CREDENTIALS");
                    assertThat(authEx.getMessage()).isEqualTo("Invalid email or password");
                });
    }

    @Test
    void getCurrentUser_success() {
        when(userRepository.findByEmailIgnoreCase("tony@stark.com")).thenReturn(Optional.of(sampleUser));

        UserResponse response = authService.getCurrentUser("tony@stark.com");

        assertThat(response.id()).isEqualTo(1L);
        assertThat(response.fullName()).isEqualTo("Tony Stark");
        assertThat(response.email()).isEqualTo("tony@stark.com");
    }

    @Test
    void getCurrentUser_notFound_shouldThrowResourceNotFoundException() {
        when(userRepository.findByEmailIgnoreCase("unknown@stark.com")).thenReturn(Optional.empty());

        assertThatThrownBy(() -> authService.getCurrentUser("unknown@stark.com"))
                .isInstanceOf(ResourceNotFoundException.class);
    }

    @Test
    void seedAdminIfConfigured_shouldCreateAdminUserWhenNotExists() {
        ReflectionTestUtils.setField(authService, "adminEmail", "admin@stark.com");
        ReflectionTestUtils.setField(authService, "adminPassword", "AdminPassword123");

        when(userRepository.existsByEmailIgnoreCase("admin@stark.com")).thenReturn(false);
        when(passwordEncoder.encode("AdminPassword123")).thenReturn("$2a$10$hashedAdminPassword");

        authService.seedAdminIfConfigured();

        ArgumentCaptor<User> userCaptor = ArgumentCaptor.forClass(User.class);
        verify(userRepository).save(userCaptor.capture());
        User savedAdmin = userCaptor.getValue();
        assertThat(savedAdmin.getEmail()).isEqualTo("admin@stark.com");
        assertThat(savedAdmin.getRole()).isEqualTo(Role.ADMIN);
        assertThat(savedAdmin.getPasswordHash()).isEqualTo("$2a$10$hashedAdminPassword");
    }
}

