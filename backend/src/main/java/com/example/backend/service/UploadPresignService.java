package com.example.backend.service;

import com.example.backend.dto.PresignRequest;
import com.example.backend.dto.PresignResponse;
import com.example.backend.entity.Role;
import com.example.backend.entity.UploadPurpose;
import com.example.backend.entity.UploadTicket;
import com.example.backend.entity.User;
import com.example.backend.exception.BadRequestException;
import com.example.backend.exception.RateLimitException;
import com.example.backend.repository.UploadTicketRepository;
import com.example.backend.repository.UserRepository;
import com.example.backend.storage.FileStorage;
import com.example.backend.storage.PresignedUpload;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

@Service
public class UploadPresignService {

    private static final long MAX_PROFILE_PICTURE_SIZE = 2 * 1024 * 1024L; // 2 MB
    private static final long MAX_DOCUMENT_SIZE = 5 * 1024 * 1024L; // 5 MB

    private static final Set<String> PROFILE_PICTURE_TYPES = Set.of("image/jpeg", "image/png");
    private static final Set<String> DOCUMENT_TYPES = Set.of("application/pdf", "image/jpeg", "image/png");

    private static final Map<String, Set<String>> ALLOWED_EXTENSIONS = Map.of(
            "image/jpeg", Set.of(".jpg", ".jpeg"),
            "image/png", Set.of(".png"),
            "application/pdf", Set.of(".pdf")
    );

    private final UploadTicketRepository uploadTicketRepository;
    private final UserRepository userRepository;
    private final FileStorage fileStorage;

    public UploadPresignService(
            UploadTicketRepository uploadTicketRepository,
            UserRepository userRepository,
            FileStorage fileStorage
    ) {
        this.uploadTicketRepository = uploadTicketRepository;
        this.userRepository = userRepository;
        this.fileStorage = fileStorage;
    }

    @Transactional
    public PresignResponse presignUpload(String userEmail, PresignRequest request) {
        User user = userRepository.findByEmailIgnoreCase(userEmail.trim().toLowerCase())
                .orElseThrow(() -> new AccessDeniedException("User not found"));

        if (!user.isEnabled()) {
            throw new AccessDeniedException("User account is disabled");
        }

        enforceRolePermissions(user.getRole(), request.purpose());
        validateFileTypeAndSize(request.purpose(), request.contentType(), request.fileSize());

        String sanitizedFileName = sanitizeFileName(request.fileName());
        validateFileExtension(sanitizedFileName, request.contentType());

        enforceRateLimit(user.getId());

        PresignedUpload presigned = fileStorage.createPresignedUpload(
                sanitizedFileName,
                request.fileSize(),
                request.contentType()
        );

        UUID uploadId = UUID.randomUUID();
        UploadTicket ticket = new UploadTicket(
                uploadId,
                user,
                request.purpose(),
                sanitizedFileName,
                request.fileSize(),
                request.contentType(),
                presigned.fileKey(),
                presigned.fileUrl(),
                presigned.expiresAt()
        );

        uploadTicketRepository.save(ticket);

        return new PresignResponse(
                ticket.getId(),
                presigned.uploadUrl(),
                "PUT",
                Map.of(),
                null,
                presigned.fileUrl(),
                presigned.expiresAt()
        );
    }

    private void enforceRolePermissions(Role role, UploadPurpose purpose) {
        if (role == Role.USER) {
            throw new AccessDeniedException("Role USER is not allowed to presign uploads");
        }

        if (role == Role.DRIVER
                && purpose != UploadPurpose.PROFILE_PICTURE
                && purpose != UploadPurpose.LICENSE_DOCUMENT) {
            throw new AccessDeniedException("Drivers are only allowed to upload profile pictures and license documents");
        }
    }

    private void validateFileTypeAndSize(UploadPurpose purpose, String contentType, Long fileSize) {
        String normalizedType = contentType != null ? contentType.trim().toLowerCase(Locale.ROOT) : "";

        if (purpose == UploadPurpose.PROFILE_PICTURE) {
            if (!PROFILE_PICTURE_TYPES.contains(normalizedType)) {
                throw new BadRequestException(
                        "VALIDATION_ERROR",
                        "Invalid content type for profile picture: allowed types are image/jpeg, image/png",
                        Map.of("contentType", "must be image/jpeg or image/png")
                );
            }
            if (fileSize > MAX_PROFILE_PICTURE_SIZE) {
                throw new BadRequestException(
                        "VALIDATION_ERROR",
                        "Profile picture size exceeds maximum limit of 2 MB",
                        Map.of("fileSize", "maximum size is 2 MB")
                );
            }
        } else if (purpose == UploadPurpose.LICENSE_DOCUMENT || purpose == UploadPurpose.VEHICLE_DOCUMENT) {
            String label = purpose == UploadPurpose.LICENSE_DOCUMENT ? "License document" : "Vehicle document";
            if (!DOCUMENT_TYPES.contains(normalizedType)) {
                throw new BadRequestException(
                        "VALIDATION_ERROR",
                        "Invalid content type for " + label.toLowerCase() + ": allowed types are application/pdf, image/jpeg, image/png",
                        Map.of("contentType", "must be application/pdf, image/jpeg or image/png")
                );
            }
            if (fileSize > MAX_DOCUMENT_SIZE) {
                throw new BadRequestException(
                        "VALIDATION_ERROR",
                        label + " size exceeds maximum limit of 5 MB",
                        Map.of("fileSize", "maximum size is 5 MB")
                );
            }
        }
    }

    private String sanitizeFileName(String fileName) {
        if (fileName == null || fileName.isBlank()) {
            return "file";
        }

        // Strip path traversal
        String cleaned = fileName.replaceAll("^.*[\\\\/]", "");
        // Remove control characters and non-printable characters
        cleaned = cleaned.replaceAll("[\\p{Cntrl}]", "");
        cleaned = cleaned.trim();

        if (cleaned.isBlank()) {
            cleaned = "file";
        }

        if (cleaned.length() > 255) {
            cleaned = cleaned.substring(cleaned.length() - 255);
        }

        return cleaned;
    }

    private void validateFileExtension(String fileName, String contentType) {
        int dotIndex = fileName.lastIndexOf('.');
        if (dotIndex <= 0 || dotIndex == fileName.length() - 1) {
            throw new BadRequestException(
                    "VALIDATION_ERROR",
                    "File name must include a valid extension matching the content type",
                    Map.of("fileName", "missing or invalid extension")
            );
        }

        String extension = fileName.substring(dotIndex).toLowerCase(Locale.ROOT);
        String normalizedType = contentType != null ? contentType.trim().toLowerCase(Locale.ROOT) : "";

        Set<String> allowedExtensions = ALLOWED_EXTENSIONS.get(normalizedType);
        if (allowedExtensions == null || !allowedExtensions.contains(extension)) {
            throw new BadRequestException(
                    "VALIDATION_ERROR",
                    "File extension " + extension + " does not match content type " + contentType,
                    Map.of("fileName", "extension must match content type")
            );
        }
    }

    private void enforceRateLimit(Long userId) {
        Instant oneHourAgo = Instant.now().minus(1, ChronoUnit.HOURS);
        long count = uploadTicketRepository.countByUserIdAndCreatedAtAfter(userId, oneHourAgo);
        if (count >= 20) {
            throw new RateLimitException(
                    "UPLOAD_LIMIT",
                    "Hourly upload presign limit reached (maximum 20 requests per hour)",
                    3600
            );
        }
    }
}
