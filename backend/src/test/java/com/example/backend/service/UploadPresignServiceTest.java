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
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.access.AccessDeniedException;

import java.time.Instant;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class UploadPresignServiceTest {

    @Mock
    private UploadTicketRepository uploadTicketRepository;

    @Mock
    private UserRepository userRepository;

    @Mock
    private FileStorage fileStorage;

    private UploadPresignService presignService;

    private User adminUser;
    private User driverUser;
    private User regularUser;

    @BeforeEach
    void setUp() {
        presignService = new UploadPresignService(uploadTicketRepository, userRepository, fileStorage);

        adminUser = new User("Admin", "admin@stark.com", "hash", Role.ADMIN);
        driverUser = new User("Driver", "driver@stark.com", "hash", Role.DRIVER);
        regularUser = new User("User", "user@stark.com", "hash", Role.USER);
    }

    @Test
    void presign_adminProfilePicture_shouldSucceed() {
        when(userRepository.findByEmailIgnoreCase("admin@stark.com")).thenReturn(Optional.of(adminUser));
        when(uploadTicketRepository.countByUserIdAndCreatedAtAfter(any(), any())).thenReturn(0L);
        when(fileStorage.createPresignedUpload("avatar.png", 50000L, "image/png"))
                .thenReturn(new PresignedUpload("https://upload.url", "key123", "https://utfs.io/f/key123", Instant.now().plusSeconds(900)));

        PresignRequest request = new PresignRequest(UploadPurpose.PROFILE_PICTURE, "avatar.png", 50000L, "image/png");
        PresignResponse response = presignService.presignUpload("admin@stark.com", request);

        assertThat(response).isNotNull();
        assertThat(response.method()).isEqualTo("PUT");
        assertThat(response.fileUrl()).isEqualTo("https://utfs.io/f/key123");

        ArgumentCaptor<UploadTicket> captor = ArgumentCaptor.forClass(UploadTicket.class);
        verify(uploadTicketRepository).save(captor.capture());
        UploadTicket savedTicket = captor.getValue();
        assertThat(savedTicket.getPurpose()).isEqualTo(UploadPurpose.PROFILE_PICTURE);
        assertThat(savedTicket.getFileName()).isEqualTo("avatar.png");
    }

    @Test
    void presign_driverProfilePicture_shouldSucceed() {
        when(userRepository.findByEmailIgnoreCase("driver@stark.com")).thenReturn(Optional.of(driverUser));
        when(uploadTicketRepository.countByUserIdAndCreatedAtAfter(any(), any())).thenReturn(0L);
        when(fileStorage.createPresignedUpload("driver.jpg", 100000L, "image/jpeg"))
                .thenReturn(new PresignedUpload("https://upload.url", "key456", "https://utfs.io/f/key456", Instant.now().plusSeconds(900)));

        PresignRequest request = new PresignRequest(UploadPurpose.PROFILE_PICTURE, "driver.jpg", 100000L, "image/jpeg");
        PresignResponse response = presignService.presignUpload("driver@stark.com", request);

        assertThat(response).isNotNull();
        assertThat(response.fileUrl()).isEqualTo("https://utfs.io/f/key456");
    }

    @Test
    void presign_driverLicenseDocument_shouldSucceed() {
        when(userRepository.findByEmailIgnoreCase("driver@stark.com")).thenReturn(Optional.of(driverUser));
        when(uploadTicketRepository.countByUserIdAndCreatedAtAfter(any(), any())).thenReturn(0L);
        when(fileStorage.createPresignedUpload("license.pdf", 100000L, "application/pdf"))
                .thenReturn(new PresignedUpload("https://upload.url", "licenseKey", "https://utfs.io/f/licenseKey", Instant.now().plusSeconds(900)));

        PresignRequest request = new PresignRequest(UploadPurpose.LICENSE_DOCUMENT, "license.pdf", 100000L, "application/pdf");
        PresignResponse response = presignService.presignUpload("driver@stark.com", request);

        assertThat(response).isNotNull();
        assertThat(response.fileUrl()).isEqualTo("https://utfs.io/f/licenseKey");

        ArgumentCaptor<UploadTicket> captor = ArgumentCaptor.forClass(UploadTicket.class);
        verify(uploadTicketRepository).save(captor.capture());
        assertThat(captor.getValue().getPurpose()).isEqualTo(UploadPurpose.LICENSE_DOCUMENT);
    }

    @Test
    void presign_driverLicenseDocumentTooLarge_shouldThrowBadRequest() {
        when(userRepository.findByEmailIgnoreCase("driver@stark.com")).thenReturn(Optional.of(driverUser));

        PresignRequest request = new PresignRequest(
                UploadPurpose.LICENSE_DOCUMENT,
                "license.pdf",
                6 * 1024 * 1024L,
                "application/pdf"
        );

        assertThatThrownBy(() -> presignService.presignUpload("driver@stark.com", request))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("maximum limit of 5 MB");
    }

    @Test
    void presign_driverLicenseDocumentInvalidType_shouldThrowBadRequest() {
        when(userRepository.findByEmailIgnoreCase("driver@stark.com")).thenReturn(Optional.of(driverUser));

        PresignRequest request = new PresignRequest(UploadPurpose.LICENSE_DOCUMENT, "license.gif", 1000L, "image/gif");

        assertThatThrownBy(() -> presignService.presignUpload("driver@stark.com", request))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("Invalid content type for license document");
    }

    @Test
    void presign_driverVehicleDocument_shouldThrowAccessDenied() {
        when(userRepository.findByEmailIgnoreCase("driver@stark.com")).thenReturn(Optional.of(driverUser));

        PresignRequest request = new PresignRequest(UploadPurpose.VEHICLE_DOCUMENT, "doc.pdf", 100000L, "application/pdf");
        assertThatThrownBy(() -> presignService.presignUpload("driver@stark.com", request))
                .isInstanceOf(AccessDeniedException.class)
                .hasMessageContaining("Drivers are only allowed to upload profile pictures and license documents");
    }

    @Test
    void presign_userRole_shouldThrowAccessDenied() {
        when(userRepository.findByEmailIgnoreCase("user@stark.com")).thenReturn(Optional.of(regularUser));

        PresignRequest request = new PresignRequest(UploadPurpose.PROFILE_PICTURE, "avatar.png", 50000L, "image/png");
        assertThatThrownBy(() -> presignService.presignUpload("user@stark.com", request))
                .isInstanceOf(AccessDeniedException.class)
                .hasMessageContaining("Role USER is not allowed");
    }

    @Test
    void presign_extensionMismatch_shouldThrowBadRequest() {
        when(userRepository.findByEmailIgnoreCase("admin@stark.com")).thenReturn(Optional.of(adminUser));

        PresignRequest request = new PresignRequest(UploadPurpose.PROFILE_PICTURE, "avatar.pdf", 50000L, "image/png");
        assertThatThrownBy(() -> presignService.presignUpload("admin@stark.com", request))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("File extension");
    }

    @Test
    void presign_sizeExceedsLimit_shouldThrowBadRequest() {
        when(userRepository.findByEmailIgnoreCase("admin@stark.com")).thenReturn(Optional.of(adminUser));

        // 3 MB > 2 MB limit for profile picture
        PresignRequest request = new PresignRequest(UploadPurpose.PROFILE_PICTURE, "avatar.png", 3 * 1024 * 1024L, "image/png");
        assertThatThrownBy(() -> presignService.presignUpload("admin@stark.com", request))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("maximum limit of 2 MB");
    }

    @Test
    void presign_rateLimitExceeded_shouldThrowRateLimitException() {
        when(userRepository.findByEmailIgnoreCase("admin@stark.com")).thenReturn(Optional.of(adminUser));
        when(uploadTicketRepository.countByUserIdAndCreatedAtAfter(any(), any())).thenReturn(20L);

        PresignRequest request = new PresignRequest(UploadPurpose.PROFILE_PICTURE, "avatar.png", 50000L, "image/png");
        assertThatThrownBy(() -> presignService.presignUpload("admin@stark.com", request))
                .isInstanceOf(RateLimitException.class)
                .hasMessageContaining("Hourly upload presign limit reached");
    }
}
