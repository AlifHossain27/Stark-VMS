package com.example.backend.service;

import com.example.backend.dto.DriverRequest;
import com.example.backend.dto.DriverResponse;
import com.example.backend.dto.VerifiedDriverResponse;
import com.example.backend.entity.Driver;
import com.example.backend.entity.Role;
import com.example.backend.entity.UploadPurpose;
import com.example.backend.entity.UploadTicket;
import com.example.backend.entity.User;
import com.example.backend.entity.VerificationStatus;
import com.example.backend.exception.BadRequestException;
import com.example.backend.exception.ConflictException;
import com.example.backend.repository.DriverRepository;
import com.example.backend.repository.UserRepository;
import com.example.backend.repository.VehicleRepository;
import com.example.backend.storage.FileStorage;
import com.example.backend.util.ExpiryStatusCalculator;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.LocalDate;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.Assertions.catchThrowableOfType;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class DriverServiceTest {

    @Mock
    private DriverRepository driverRepository;

    @Mock
    private UserRepository userRepository;

    @Mock
    private VehicleRepository vehicleRepository;

    @Mock
    private UploadTicketService uploadTicketService;

    @Mock
    private FileStorage fileStorage;

    private DriverService driverService;

    @BeforeEach
    void setUp() {
        driverService = new DriverService(
                driverRepository,
                userRepository,
                vehicleRepository,
                uploadTicketService,
                fileStorage,
                new ExpiryStatusCalculator("Asia/Dhaka", 30)
        );
    }

    @Test
    void updateMe_withoutLicenseDocument_shouldThrowBadRequest() {
        User user = driverUser();
        Driver driver = driver(user, VerificationStatus.INCOMPLETE);
        when(userRepository.findByEmailIgnoreCase(user.getEmail())).thenReturn(Optional.of(user));
        when(driverRepository.findByUserId(user.getId())).thenReturn(Optional.of(driver));

        assertThatThrownBy(() -> driverService.updateMe(user.getEmail(), request(null)))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("License document is required");

        verify(uploadTicketService, never()).validateAndConsumeTicket(any(), any(), any());
    }

    @Test
    void updateMe_withLicenseUpload_shouldStoreDocumentAndSetPending() {
        User user = driverUser();
        Driver driver = driver(user, VerificationStatus.REJECTED);
        UUID uploadId = UUID.randomUUID();

        when(userRepository.findByEmailIgnoreCase(user.getEmail())).thenReturn(Optional.of(user));
        when(driverRepository.findByUserId(user.getId())).thenReturn(Optional.of(driver));
        when(uploadTicketService.validateAndConsumeTicket(uploadId, user, UploadPurpose.LICENSE_DOCUMENT))
                .thenReturn(licenseTicket(uploadId, user));
        when(driverRepository.save(any(Driver.class))).thenAnswer(invocation -> invocation.getArgument(0));

        DriverResponse response = driverService.updateMe(user.getEmail(), request(uploadId));

        assertThat(driver.getVerificationStatus()).isEqualTo(VerificationStatus.PENDING);
        assertThat(driver.getLicenseDocumentUrl()).isEqualTo("https://utfs.io/f/licenseKey");
        assertThat(driver.getLicenseDocumentName()).isEqualTo("license.pdf");
        assertThat(driver.getLicenseDocumentContentType()).isEqualTo("application/pdf");
        assertThat(response.licenseDocumentUrl()).isEqualTo("https://utfs.io/f/licenseKey");
        assertThat(response.licenseDocumentFileName()).isEqualTo("license.pdf");
        assertThat(response.licenseDocumentContentType()).isEqualTo("application/pdf");
        verify(uploadTicketService).validateAndConsumeTicket(uploadId, user, UploadPurpose.LICENSE_DOCUMENT);
    }

    @Test
    void updateMe_replacingLicenseDocument_shouldDeleteOldFile() {
        User user = driverUser();
        Driver driver = driver(user, VerificationStatus.INCOMPLETE);
        driver.setLicenseDocumentUrl("https://utfs.io/f/oldLicenseKey");
        driver.setLicenseDocumentKey("oldLicenseKey");
        UUID uploadId = UUID.randomUUID();

        when(userRepository.findByEmailIgnoreCase(user.getEmail())).thenReturn(Optional.of(user));
        when(driverRepository.findByUserId(user.getId())).thenReturn(Optional.of(driver));
        when(uploadTicketService.validateAndConsumeTicket(uploadId, user, UploadPurpose.LICENSE_DOCUMENT))
                .thenReturn(licenseTicket(uploadId, user));
        when(driverRepository.save(any(Driver.class))).thenAnswer(invocation -> invocation.getArgument(0));

        driverService.updateMe(user.getEmail(), request(uploadId));

        assertThat(driver.getLicenseDocumentKey()).isEqualTo("licenseKey");
        verify(fileStorage).delete("oldLicenseKey");
    }

    @Test
    void updateMe_verifiedDriverCanRenewLicense_shouldKeepVerifiedAndReplaceDocument() {
        User user = driverUser();
        Driver driver = driver(user, VerificationStatus.VERIFIED);
        driver.setLicenseDocumentUrl("https://utfs.io/f/oldLicenseKey");
        driver.setLicenseDocumentKey("oldLicenseKey");
        UUID uploadId = UUID.randomUUID();
        LocalDate newExpiry = LocalDate.of(2032, 6, 30);

        when(userRepository.findByEmailIgnoreCase(user.getEmail())).thenReturn(Optional.of(user));
        when(driverRepository.findByUserId(user.getId())).thenReturn(Optional.of(driver));
        when(uploadTicketService.validateAndConsumeTicket(uploadId, user, UploadPurpose.LICENSE_DOCUMENT))
                .thenReturn(licenseTicket(uploadId, user));
        when(driverRepository.save(any(Driver.class))).thenAnswer(invocation -> invocation.getArgument(0));

        DriverResponse response = driverService.updateMe(user.getEmail(), request(uploadId, newExpiry));

        assertThat(driver.getVerificationStatus()).isEqualTo(VerificationStatus.VERIFIED);
        assertThat(driver.getLicenseExpiryDate()).isEqualTo(newExpiry);
        assertThat(driver.getLicenseDocumentKey()).isEqualTo("licenseKey");
        assertThat(response.verificationStatus()).isEqualTo(VerificationStatus.VERIFIED);
        assertThat(response.licenseExpiryDate()).isEqualTo(newExpiry);
        assertThat(response.licenseDocumentFileName()).isEqualTo("license.pdf");
        verify(fileStorage).delete("oldLicenseKey");
    }

    @Test
    void updateMe_verifiedDriverChangingIdentity_shouldThrowProfileLocked() {
        User user = driverUser();
        Driver driver = driver(user, VerificationStatus.VERIFIED);
        driver.setLicenseDocumentUrl("https://utfs.io/f/licenseKey");
        DriverRequest changedIdentity = new DriverRequest(
                "Different Name", "+8801700000000", LocalDate.of(1990, 1, 1),
                "Dhaka", "DL-123", LocalDate.of(2030, 1, 1),
                null, null
        );

        when(userRepository.findByEmailIgnoreCase(user.getEmail())).thenReturn(Optional.of(user));
        when(driverRepository.findByUserId(user.getId())).thenReturn(Optional.of(driver));

        ConflictException exception = catchThrowableOfType(
                () -> driverService.updateMe(user.getEmail(), changedIdentity),
                ConflictException.class
        );

        assertThat(exception).isNotNull();
        assertThat(exception.getCode()).isEqualTo("PROFILE_LOCKED");
        verify(uploadTicketService, never()).validateAndConsumeTicket(any(), any(), any());
    }

    @Test
    void createDriver_withoutLicenseDocument_shouldThrowBadRequest() {
        DriverRequest incomplete = new DriverRequest(
                "Tony Stark", "+8801700000000", LocalDate.of(1990, 1, 1),
                "Dhaka", "DL-123", LocalDate.of(2030, 1, 1),
                UUID.randomUUID(), null
        );

        assertThatThrownBy(() -> driverService.createDriver(incomplete, adminUser()))
                .isInstanceOf(BadRequestException.class)
                .hasMessageContaining("License document is required");

        verify(uploadTicketService, never()).validateAndConsumeTicket(any(), any(), any());
    }

    @Test
    void createDriver_withLicenseUpload_shouldStoreDocumentFields() {
        User admin = adminUser();
        UUID pictureId = UUID.randomUUID();
        UUID licenseId = UUID.randomUUID();
        DriverRequest complete = new DriverRequest(
                "Tony Stark", "+8801700000000", LocalDate.of(1990, 1, 1),
                "Dhaka", "DL-123", LocalDate.of(2030, 1, 1),
                pictureId, licenseId
        );

        UploadTicket licenseTicket = licenseTicket(licenseId, admin);
        when(uploadTicketService.validateAndConsumeTicket(pictureId, admin, UploadPurpose.PROFILE_PICTURE))
                .thenReturn(new UploadTicket(pictureId, admin, UploadPurpose.PROFILE_PICTURE,
                        "avatar.png", 100L, "image/png", "pictureKey", "https://utfs.io/f/pictureKey",
                        java.time.Instant.now().plusSeconds(900)));
        when(uploadTicketService.validateAndConsumeTicket(licenseId, admin, UploadPurpose.LICENSE_DOCUMENT))
                .thenReturn(licenseTicket);
        when(driverRepository.save(any(Driver.class))).thenAnswer(invocation -> invocation.getArgument(0));

        DriverResponse response = driverService.createDriver(complete, admin);

        assertThat(response.verificationStatus()).isEqualTo(VerificationStatus.VERIFIED);
        assertThat(response.licenseDocumentUrl()).isEqualTo("https://utfs.io/f/licenseKey");
        assertThat(response.licenseDocumentFileName()).isEqualTo("license.pdf");
    }

    @Test
    void getVerifiedDrivers_shouldNotIncludeLicenseDocumentFields() {
        User user = driverUser();
        Driver driver = driver(user, VerificationStatus.VERIFIED);
        driver.setLicenseDocumentUrl("https://utfs.io/f/licenseKey");
        driver.setLicenseDocumentName("license.pdf");
        driver.setLicenseDocumentContentType("application/pdf");

        when(driverRepository.findByVerificationStatusOrderByFullNameAsc(VerificationStatus.VERIFIED))
                .thenReturn(java.util.List.of(driver));
        when(vehicleRepository.findByDriverId(driver.getId())).thenReturn(Optional.empty());

        assertThat(driverService.getVerifiedDrivers()).hasSize(1);
        assertThat(java.util.Arrays.stream(VerifiedDriverResponse.class.getRecordComponents())
                .map(java.lang.reflect.RecordComponent::getName))
                .noneMatch(name -> name.startsWith("licenseDocument"));
    }

    @Test
    void deleteDriver_shouldDeleteLicenseDocumentFile() {
        User user = driverUser();
        Driver driver = driver(user, VerificationStatus.VERIFIED);
        driver.setLicenseDocumentKey("licenseKey");

        when(driverRepository.findById(driver.getId())).thenReturn(Optional.of(driver));
        when(vehicleRepository.existsByDriverId(driver.getId())).thenReturn(false);

        driverService.deleteDriver(driver.getId());

        verify(fileStorage).delete("licenseKey");
    }

    private User driverUser() {
        User user = new User("Tony Stark", "tony@stark.com", "hash", Role.DRIVER);
        user.setId(2L);
        return user;
    }

    private User adminUser() {
        User admin = new User("Admin", "admin@stark.com", "hash", Role.ADMIN);
        admin.setId(1L);
        return admin;
    }

    private Driver driver(User user, VerificationStatus status) {
        Driver driver = new Driver(user, "Tony Stark", "tony@stark.com");
        driver.setId(3L);
        driver.setPhone("+8801700000000");
        driver.setDateOfBirth(LocalDate.of(1990, 1, 1));
        driver.setAddress("Dhaka");
        driver.setLicenseNumber("DL-123");
        driver.setLicenseExpiryDate(LocalDate.of(2030, 1, 1));
        driver.setProfilePictureUrl("https://utfs.io/f/pictureKey");
        driver.setProfilePictureKey("pictureKey");
        driver.setVerificationStatus(status);
        return driver;
    }

    private DriverRequest request(UUID licenseUploadId) {
        return request(licenseUploadId, LocalDate.of(2030, 1, 1));
    }

    private DriverRequest request(UUID licenseUploadId, LocalDate expiryDate) {
        return new DriverRequest(
                "Tony Stark", "+8801700000000", LocalDate.of(1990, 1, 1),
                "Dhaka", "DL-123", expiryDate,
                null, licenseUploadId
        );
    }

    private UploadTicket licenseTicket(UUID uploadId, User user) {
        return new UploadTicket(
                uploadId,
                user,
                UploadPurpose.LICENSE_DOCUMENT,
                "license.pdf",
                1000L,
                "application/pdf",
                "licenseKey",
                "https://utfs.io/f/licenseKey",
                java.time.Instant.now().plusSeconds(900)
        );
    }
}
