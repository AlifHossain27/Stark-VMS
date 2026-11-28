package com.example.backend.dto;

import com.example.backend.entity.Role;
import com.example.backend.entity.User;
import com.example.backend.entity.VerificationStatus;

import java.time.Instant;

public record UserResponse(
        Long id,
        String fullName,
        String email,
        Role role,
        VerificationStatus driverVerificationStatus,
        Instant createdAt
) {
    public static UserResponse fromEntity(User user) {
        return fromEntity(user, null);
    }

    public static UserResponse fromEntity(User user, VerificationStatus driverVerificationStatus) {
        return new UserResponse(
                user.getId(),
                user.getFullName(),
                user.getEmail(),
                user.getRole(),
                user.getRole() == Role.DRIVER ? (driverVerificationStatus != null ? driverVerificationStatus : VerificationStatus.INCOMPLETE) : null,
                user.getCreatedAt()
        );
    }

    // Backward-compatible constructor without driverVerificationStatus
    public UserResponse(Long id, String fullName, String email, Role role, Instant createdAt) {
        this(id, fullName, email, role, null, createdAt);
    }
}
