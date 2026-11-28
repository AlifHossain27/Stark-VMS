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
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Map;

@Service
public class AuthService {

    private static final Logger log = LoggerFactory.getLogger(AuthService.class);

    private final UserRepository userRepository;
    private final com.example.backend.repository.DriverRepository driverRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;

    @Value("${admin.email:${ADMIN_EMAIL:}}")
    private String adminEmail;

    @Value("${admin.password:${ADMIN_PASSWORD:}}")
    private String adminPassword;

    public AuthService(UserRepository userRepository,
                       com.example.backend.repository.DriverRepository driverRepository,
                       PasswordEncoder passwordEncoder,
                       JwtService jwtService) {
        this.userRepository = userRepository;
        this.driverRepository = driverRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
    }

    @Transactional
    public AuthResponse register(RegisterRequest request) {
        String normalizedEmail = request.email().trim().toLowerCase();

        if (userRepository.existsByEmailIgnoreCase(normalizedEmail)) {
            throw new AuthException(
                    HttpStatus.CONFLICT,
                    "EMAIL_ALREADY_REGISTERED",
                    "An account with this email already exists",
                    Map.of("email", "already registered")
            );
        }

        String passwordHash = passwordEncoder.encode(request.password());
        boolean isDriver = Boolean.TRUE.equals(request.registerAsDriver());
        Role role = isDriver ? Role.DRIVER : Role.USER;

        User user = new User(
                request.fullName().trim(),
                normalizedEmail,
                passwordHash,
                role
        );

        User savedUser = userRepository.save(user);

        com.example.backend.entity.VerificationStatus driverVerificationStatus = null;
        if (isDriver) {
            com.example.backend.entity.Driver driver = new com.example.backend.entity.Driver();
            driver.setUser(savedUser);
            driver.setFullName(savedUser.getFullName());
            driver.setEmail(savedUser.getEmail());
            driver.setVerificationStatus(com.example.backend.entity.VerificationStatus.INCOMPLETE);
            driverRepository.save(driver);
            driverVerificationStatus = com.example.backend.entity.VerificationStatus.INCOMPLETE;
        }

        String token = jwtService.generateToken(savedUser);

        return new AuthResponse(
                token,
                jwtService.getExpirationSeconds(),
                UserResponse.fromEntity(savedUser, driverVerificationStatus)
        );
    }

    @Transactional(readOnly = true)
    public AuthResponse login(LoginRequest request) {
        String normalizedEmail = request.email().trim().toLowerCase();

        User user = userRepository.findByEmailIgnoreCase(normalizedEmail)
                .orElseThrow(() -> new AuthException(
                        HttpStatus.UNAUTHORIZED,
                        "INVALID_CREDENTIALS",
                        "Invalid email or password"
                ));

        if (!passwordEncoder.matches(request.password(), user.getPasswordHash()) || !user.isEnabled()) {
            throw new AuthException(
                    HttpStatus.UNAUTHORIZED,
                    "INVALID_CREDENTIALS",
                    "Invalid email or password"
            );
        }

        com.example.backend.entity.VerificationStatus driverVerificationStatus = null;
        if (user.getRole() == Role.DRIVER) {
            driverVerificationStatus = driverRepository.findByUserId(user.getId())
                    .map(com.example.backend.entity.Driver::getVerificationStatus)
                    .orElse(com.example.backend.entity.VerificationStatus.INCOMPLETE);
        }

        String token = jwtService.generateToken(user);

        return new AuthResponse(
                token,
                jwtService.getExpirationSeconds(),
                UserResponse.fromEntity(user, driverVerificationStatus)
        );
    }

    @Transactional(readOnly = true)
    public UserResponse getCurrentUser(String email) {
        User user = userRepository.findByEmailIgnoreCase(email.trim().toLowerCase())
                .orElseThrow(() -> new ResourceNotFoundException("User not found with email " + email));

        com.example.backend.entity.VerificationStatus driverVerificationStatus = null;
        if (user.getRole() == Role.DRIVER) {
            driverVerificationStatus = driverRepository.findByUserId(user.getId())
                    .map(com.example.backend.entity.Driver::getVerificationStatus)
                    .orElse(com.example.backend.entity.VerificationStatus.INCOMPLETE);
        }

        return UserResponse.fromEntity(user, driverVerificationStatus);
    }

    @Transactional
    public void seedAdminIfConfigured() {
        if (adminEmail != null && !adminEmail.trim().isEmpty() &&
            adminPassword != null && !adminPassword.trim().isEmpty()) {

            String normalizedAdminEmail = adminEmail.trim().toLowerCase();
            if (!userRepository.existsByEmailIgnoreCase(normalizedAdminEmail)) {
                User admin = new User(
                        "System Administrator",
                        normalizedAdminEmail,
                        passwordEncoder.encode(adminPassword),
                        Role.ADMIN
                );
                userRepository.save(admin);
                log.info("Default administrator seeded for email: {}", normalizedAdminEmail);
            }
        }
    }
}

