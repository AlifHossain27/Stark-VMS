package com.example.backend.service;

import com.example.backend.dto.*;
import com.example.backend.entity.*;
import com.example.backend.exception.BadRequestException;
import com.example.backend.exception.ConflictException;
import com.example.backend.exception.ResourceNotFoundException;
import com.example.backend.repository.DriverRepository;
import com.example.backend.repository.UserRepository;
import com.example.backend.repository.VehicleRepository;
import com.example.backend.storage.FileStorage;
import com.example.backend.util.ExpiryStatusCalculator;
import jakarta.persistence.criteria.Predicate;
import jakarta.persistence.criteria.Root;
import jakarta.persistence.criteria.Subquery;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.util.*;

@Service
public class DriverService {

    private static final Logger log = LoggerFactory.getLogger(DriverService.class);

    private final DriverRepository driverRepository;
    private final UserRepository userRepository;
    private final VehicleRepository vehicleRepository;
    private final UploadTicketService uploadTicketService;
    private final FileStorage fileStorage;
    private final ExpiryStatusCalculator expiryStatusCalculator;

    public DriverService(DriverRepository driverRepository,
                         UserRepository userRepository,
                         VehicleRepository vehicleRepository,
                         UploadTicketService uploadTicketService,
                         FileStorage fileStorage,
                         ExpiryStatusCalculator expiryStatusCalculator) {
        this.driverRepository = driverRepository;
        this.userRepository = userRepository;
        this.vehicleRepository = vehicleRepository;
        this.uploadTicketService = uploadTicketService;
        this.fileStorage = fileStorage;
        this.expiryStatusCalculator = expiryStatusCalculator;
    }

    @Transactional(readOnly = true)
    public DriverResponse getMe(String email) {
        User user = userRepository.findByEmailIgnoreCase(email.trim().toLowerCase())
                .orElseThrow(() -> new ResourceNotFoundException("User not found with email: " + email));

        Driver driver = driverRepository.findByUserId(user.getId())
                .orElseThrow(() -> new ResourceNotFoundException("Driver profile not found for user: " + email));

        return toDriverResponse(driver);
    }

    @Transactional
    public DriverResponse updateMe(String email, DriverRequest request) {
        User user = userRepository.findByEmailIgnoreCase(email.trim().toLowerCase())
                .orElseThrow(() -> new ResourceNotFoundException("User not found with email: " + email));

        Driver driver = driverRepository.findByUserId(user.getId())
                .orElseThrow(() -> new ResourceNotFoundException("Driver profile not found for user: " + email));

        validateDriverAge(request.dateOfBirth());

        if (driver.getProfilePictureUrl() == null && request.profilePictureUploadId() == null) {
            throw new BadRequestException(
                    "VALIDATION_ERROR",
                    "Profile picture is required",
                    Map.of("profilePictureUploadId", "Profile picture is required")
            );
        }

        if (driver.getLicenseDocumentUrl() == null && request.licenseDocumentUploadId() == null) {
            throw new BadRequestException(
                    "VALIDATION_ERROR",
                    "License document is required",
                    Map.of("licenseDocumentUploadId", "License document is required")
            );
        }

        String normalizedLicense = request.licenseNumber().trim().toUpperCase();
        if (driverRepository.existsByLicenseNumberIgnoreCaseAndIdNot(normalizedLicense, driver.getId())) {
            throw new ConflictException(
                    "DUPLICATE_LICENSE_NUMBER",
                    "License number is already in use by another driver",
                    Map.of("licenseNumber", "already in use")
            );
        }

        boolean wasVerified = driver.getVerificationStatus() == VerificationStatus.VERIFIED;
        if (wasVerified) {
            checkLockedFieldsForVerifiedDriver(driver, request);
        } else {
            driver.setVerificationStatus(VerificationStatus.PENDING);
            driver.setSubmittedAt(Instant.now());
            driver.setRejectionReason(null);
        }

        handleProfilePictureUpdate(driver, request.profilePictureUploadId(), user);
        handleLicenseDocumentUpdate(driver, request.licenseDocumentUploadId(), user);

        driver.setPhone(request.phone().trim());
        driver.setAddress(request.address().trim());

        if (!wasVerified) {
            String newFullName = request.fullName().trim();
            driver.setFullName(newFullName);
            driver.setDateOfBirth(request.dateOfBirth());
            driver.setLicenseNumber(normalizedLicense);
            driver.setLicenseExpiryDate(request.licenseExpiryDate());

            if (!Objects.equals(user.getFullName(), newFullName)) {
                user.setFullName(newFullName);
                userRepository.save(user);
            }
        }

        Driver savedDriver = driverRepository.save(driver);
        return toDriverResponse(savedDriver);
    }

    @Transactional(readOnly = true)
    public PagedResponse<DriverResponse> getDriversPaged(
            String q,
            VerificationStatus verificationStatus,
            Boolean available,
            Pageable pageable
    ) {
        Specification<Driver> spec = (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();

            if (q != null && !q.isBlank()) {
                String pattern = "%" + q.trim().toLowerCase() + "%";
                Predicate nameMatch = cb.like(cb.lower(root.get("fullName")), pattern);
                Predicate phoneMatch = cb.like(cb.lower(root.get("phone")), pattern);
                Predicate emailMatch = cb.like(cb.lower(root.get("email")), pattern);
                Predicate licenseMatch = cb.like(cb.lower(root.get("licenseNumber")), pattern);
                predicates.add(cb.or(nameMatch, phoneMatch, emailMatch, licenseMatch));
            }

            if (verificationStatus != null) {
                predicates.add(cb.equal(root.get("verificationStatus"), verificationStatus));
            }

            if (available != null) {
                Subquery<Long> assignedDriverSubquery = query.subquery(Long.class);
                Root<Vehicle> vehicleRoot = assignedDriverSubquery.from(Vehicle.class);
                assignedDriverSubquery.select(vehicleRoot.get("driver").get("id"))
                        .where(cb.isNotNull(vehicleRoot.get("driver")));

                LocalDate today = expiryStatusCalculator.getToday();
                Predicate isVerified = cb.equal(root.get("verificationStatus"), VerificationStatus.VERIFIED);
                Predicate isNotExpired = cb.and(
                        cb.isNotNull(root.get("licenseExpiryDate")),
                        cb.greaterThanOrEqualTo(root.get("licenseExpiryDate"), today)
                );
                Predicate isNotAssigned = cb.not(root.get("id").in(assignedDriverSubquery));

                Predicate availablePredicate = cb.and(isVerified, isNotExpired, isNotAssigned);
                if (available) {
                    predicates.add(availablePredicate);
                } else {
                    predicates.add(cb.not(availablePredicate));
                }
            }

            return predicates.isEmpty() ? cb.conjunction() : cb.and(predicates.toArray(new Predicate[0]));
        };

        Page<Driver> page = driverRepository.findAll(spec, pageable);
        return PagedResponse.fromPage(page.map(this::toDriverResponse));
    }

    @Transactional(readOnly = true)
    public DriverResponse getDriverById(Long id) {
        Driver driver = driverRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Driver not found with id: " + id));
        return toDriverResponse(driver);
    }

    @Transactional(readOnly = true)
    public List<VerifiedDriverResponse> getVerifiedDrivers() {
        List<Driver> verifiedDrivers = driverRepository.findByVerificationStatusOrderByFullNameAsc(VerificationStatus.VERIFIED);

        return verifiedDrivers.stream()
                .limit(500)
                .map(driver -> {
                    Vehicle assignedVehicle = vehicleRepository.findByDriverId(driver.getId()).orElse(null);
                    Long assignedVehicleId = assignedVehicle != null ? assignedVehicle.getId() : null;
                    String assignedVehicleNumber = assignedVehicle != null ? assignedVehicle.getVehicleNumber() : null;
                    LicenseExpiryStatus expiryStatus = expiryStatusCalculator.calculateStatus(driver.getLicenseExpiryDate());

                    return new VerifiedDriverResponse(
                            driver.getId(),
                            driver.getFullName(),
                            driver.getPhone(),
                            driver.getProfilePictureUrl(),
                            expiryStatus,
                            assignedVehicleId,
                            assignedVehicleNumber
                    );
                })
                .toList();
    }

    @Transactional
    public DriverResponse createDriver(DriverRequest request, User admin) {
        validateDriverAge(request.dateOfBirth());

        if (request.profilePictureUploadId() == null) {
            throw new BadRequestException(
                    "VALIDATION_ERROR",
                    "Profile picture is required",
                    Map.of("profilePictureUploadId", "Profile picture is required")
            );
        }

        if (request.licenseDocumentUploadId() == null) {
            throw new BadRequestException(
                    "VALIDATION_ERROR",
                    "License document is required",
                    Map.of("licenseDocumentUploadId", "License document is required")
            );
        }

        String normalizedLicense = request.licenseNumber().trim().toUpperCase();
        if (driverRepository.existsByLicenseNumberIgnoreCase(normalizedLicense)) {
            throw new ConflictException(
                    "DUPLICATE_LICENSE_NUMBER",
                    "License number is already in use by another driver",
                    Map.of("licenseNumber", "already in use")
            );
        }

        UploadTicket ticket = uploadTicketService.validateAndConsumeTicket(
                request.profilePictureUploadId(),
                admin,
                UploadPurpose.PROFILE_PICTURE
        );
        UploadTicket licenseTicket = uploadTicketService.validateAndConsumeTicket(
                request.licenseDocumentUploadId(),
                admin,
                UploadPurpose.LICENSE_DOCUMENT
        );

        Instant now = Instant.now();
        Driver driver = new Driver();
        driver.setUser(null); // Admin-created driver has no login account
        driver.setFullName(request.fullName().trim());
        driver.setPhone(request.phone().trim());
        driver.setEmail(null);
        driver.setDateOfBirth(request.dateOfBirth());
        driver.setAddress(request.address().trim());
        driver.setLicenseNumber(normalizedLicense);
        driver.setLicenseExpiryDate(request.licenseExpiryDate());
        driver.setProfilePictureUrl(ticket != null ? ticket.getFileUrl() : null);
        driver.setProfilePictureKey(ticket != null ? ticket.getFileKey() : null);
        driver.setLicenseDocumentUrl(licenseTicket.getFileUrl());
        driver.setLicenseDocumentKey(licenseTicket.getFileKey());
        driver.setLicenseDocumentName(licenseTicket.getFileName());
        driver.setLicenseDocumentContentType(licenseTicket.getContentType());
        driver.setVerificationStatus(VerificationStatus.VERIFIED);
        driver.setVerifiedBy(admin);
        driver.setVerifiedAt(now);
        driver.setSubmittedAt(now);

        Driver savedDriver = driverRepository.save(driver);
        return toDriverResponse(savedDriver);
    }

    @Transactional
    public DriverResponse updateDriver(Long id, DriverRequest request, User admin) {
        Driver driver = driverRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Driver not found with id: " + id));

        validateDriverAge(request.dateOfBirth());

        String normalizedLicense = request.licenseNumber().trim().toUpperCase();
        if (driverRepository.existsByLicenseNumberIgnoreCaseAndIdNot(normalizedLicense, id)) {
            throw new ConflictException(
                    "DUPLICATE_LICENSE_NUMBER",
                    "License number is already in use by another driver",
                    Map.of("licenseNumber", "already in use")
            );
        }

        if (request.profilePictureUploadId() != null) {
            handleProfilePictureUpdate(driver, request.profilePictureUploadId(), admin);
        }
        if (request.licenseDocumentUploadId() != null) {
            handleLicenseDocumentUpdate(driver, request.licenseDocumentUploadId(), admin);
        }

        String newFullName = request.fullName().trim();
        driver.setFullName(newFullName);
        driver.setPhone(request.phone().trim());
        driver.setDateOfBirth(request.dateOfBirth());
        driver.setAddress(request.address().trim());
        driver.setLicenseNumber(normalizedLicense);
        driver.setLicenseExpiryDate(request.licenseExpiryDate());

        if (driver.getUser() != null && !Objects.equals(driver.getUser().getFullName(), newFullName)) {
            User linkedUser = driver.getUser();
            linkedUser.setFullName(newFullName);
            userRepository.save(linkedUser);
        }

        Driver savedDriver = driverRepository.save(driver);
        return toDriverResponse(savedDriver);
    }

    @Transactional
    public DriverResponse verifyDriver(Long id, User admin) {
        Driver driver = driverRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Driver not found with id: " + id));

        if (driver.getVerificationStatus() != VerificationStatus.PENDING) {
            throw new ConflictException(
                    "INVALID_STATE",
                    "Driver can only be verified when status is PENDING"
            );
        }

        driver.setVerificationStatus(VerificationStatus.VERIFIED);
        driver.setVerifiedAt(Instant.now());
        driver.setVerifiedBy(admin);
        driver.setRejectionReason(null);

        Driver savedDriver = driverRepository.save(driver);
        return toDriverResponse(savedDriver);
    }

    @Transactional
    public DriverResponse rejectDriver(Long id, String reason) {
        Driver driver = driverRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Driver not found with id: " + id));

        if (driver.getVerificationStatus() != VerificationStatus.PENDING &&
            driver.getVerificationStatus() != VerificationStatus.VERIFIED) {
            throw new ConflictException(
                    "INVALID_STATE",
                    "Driver can only be rejected when status is PENDING or VERIFIED"
            );
        }

        // Unassign driver from any vehicle if previously assigned
        vehicleRepository.findByDriverId(driver.getId()).ifPresent(vehicle -> {
            vehicle.setDriver(null);
            vehicleRepository.save(vehicle);
        });

        driver.setVerificationStatus(VerificationStatus.REJECTED);
        driver.setRejectionReason(reason.trim());

        Driver savedDriver = driverRepository.save(driver);
        return toDriverResponse(savedDriver);
    }

    @Transactional
    public void deleteDriver(Long id) {
        Driver driver = driverRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("Driver not found with id: " + id));

        if (vehicleRepository.existsByDriverId(id)) {
            throw new ConflictException(
                    "DRIVER_ASSIGNED",
                    "Driver is currently assigned to a vehicle and cannot be deleted"
            );
        }

        User linkedUser = driver.getUser();
        String pictureKey = driver.getProfilePictureKey();
        String licenseDocumentKey = driver.getLicenseDocumentKey();

        driverRepository.delete(driver);

        if (linkedUser != null) {
            userRepository.delete(linkedUser);
        }

        deleteFileBestEffort(pictureKey, "profile picture");
        deleteFileBestEffort(licenseDocumentKey, "license document");
    }

    private void validateDriverAge(LocalDate dateOfBirth) {
        if (dateOfBirth == null) {
            throw new BadRequestException(
                    "VALIDATION_ERROR",
                    "Date of birth is required",
                    Map.of("dateOfBirth", "Date of birth is required")
            );
        }

        LocalDate min18Date = expiryStatusCalculator.getToday().minusYears(18);
        if (dateOfBirth.isAfter(min18Date)) {
            throw new BadRequestException(
                    "VALIDATION_ERROR",
                    "Driver must be at least 18 years old",
                    Map.of("dateOfBirth", "Driver must be at least 18 years old")
            );
        }
    }

    private void checkLockedFieldsForVerifiedDriver(Driver driver, DriverRequest request) {
        String existingName = normalize(driver.getFullName());
        String newName = normalize(request.fullName());

        String existingLicense = normalize(driver.getLicenseNumber());
        String newLicense = normalize(request.licenseNumber());

        boolean nameChanged = !Objects.equals(existingName, newName);
        boolean dobChanged = !Objects.equals(driver.getDateOfBirth(), request.dateOfBirth());
        boolean licenseChanged = !Objects.equals(existingLicense, newLicense);
        boolean expiryChanged = !Objects.equals(driver.getLicenseExpiryDate(), request.licenseExpiryDate());
        boolean licenseDocumentChanged = request.licenseDocumentUploadId() != null;

        if (nameChanged || dobChanged || licenseChanged || expiryChanged || licenseDocumentChanged) {
            throw new ConflictException(
                    "PROFILE_LOCKED",
                    "Verified drivers can only update phone, address, and profile picture"
            );
        }
    }

    private void handleProfilePictureUpdate(Driver driver, UUID uploadId, User uploadingUser) {
        if (uploadId != null) {
            UploadTicket ticket = uploadTicketService.validateAndConsumeTicket(
                    uploadId,
                    uploadingUser,
                    UploadPurpose.PROFILE_PICTURE
            );

            String oldKey = driver.getProfilePictureKey();
            driver.setProfilePictureUrl(ticket.getFileUrl());
            driver.setProfilePictureKey(ticket.getFileKey());

            if (oldKey != null && !oldKey.isBlank()) {
                try {
                    fileStorage.delete(oldKey);
                } catch (Exception e) {
                    log.warn("Failed to delete old profile picture key {}: {}", oldKey, e.getMessage());
                }
            }
        }
    }

    private void handleLicenseDocumentUpdate(Driver driver, UUID uploadId, User uploadingUser) {
        if (uploadId != null) {
            UploadTicket ticket = uploadTicketService.validateAndConsumeTicket(
                    uploadId,
                    uploadingUser,
                    UploadPurpose.LICENSE_DOCUMENT
            );

            String oldKey = driver.getLicenseDocumentKey();
            driver.setLicenseDocumentUrl(ticket.getFileUrl());
            driver.setLicenseDocumentKey(ticket.getFileKey());
            driver.setLicenseDocumentName(ticket.getFileName());
            driver.setLicenseDocumentContentType(ticket.getContentType());

            deleteFileBestEffort(oldKey, "license document");
        }
    }

    private void deleteFileBestEffort(String fileKey, String description) {
        if (fileKey != null && !fileKey.isBlank()) {
            try {
                fileStorage.delete(fileKey);
            } catch (Exception e) {
                log.warn("Failed to delete old {} key {}: {}", description, fileKey, e.getMessage());
            }
        }
    }

    private String normalize(String value) {
        return value == null ? "" : value.trim().toLowerCase();
    }

    public DriverResponse toDriverResponse(Driver driver) {
        Vehicle assignedVehicle = vehicleRepository.findByDriverId(driver.getId()).orElse(null);
        AssignedVehicleDto assignedVehicleDto = null;
        if (assignedVehicle != null) {
            assignedVehicleDto = new AssignedVehicleDto(
                    assignedVehicle.getId(),
                    assignedVehicle.getVehicleNumber(),
                    assignedVehicle.getBrand(),
                    assignedVehicle.getModel()
            );
        }

        LicenseExpiryStatus expiryStatus = expiryStatusCalculator.calculateStatus(driver.getLicenseExpiryDate());
        String verifiedByName = driver.getVerifiedBy() != null ? driver.getVerifiedBy().getFullName() : null;
        Long userId = driver.getUser() != null ? driver.getUser().getId() : null;

        return new DriverResponse(
                driver.getId(),
                userId,
                driver.getFullName(),
                driver.getPhone(),
                driver.getEmail(),
                driver.getDateOfBirth(),
                driver.getAddress(),
                driver.getLicenseNumber(),
                driver.getLicenseExpiryDate(),
                expiryStatus,
                driver.getLicenseDocumentUrl(),
                driver.getLicenseDocumentName(),
                driver.getLicenseDocumentContentType(),
                driver.getProfilePictureUrl(),
                driver.getVerificationStatus(),
                driver.getRejectionReason(),
                driver.getSubmittedAt(),
                driver.getVerifiedAt(),
                verifiedByName,
                assignedVehicleDto,
                driver.getCreatedAt(),
                driver.getUpdatedAt()
        );
    }
}
