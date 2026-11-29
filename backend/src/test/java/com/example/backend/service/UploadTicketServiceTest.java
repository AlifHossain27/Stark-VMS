package com.example.backend.service;

import com.example.backend.entity.Role;
import com.example.backend.entity.UploadPurpose;
import com.example.backend.entity.UploadTicket;
import com.example.backend.entity.User;
import com.example.backend.exception.BadRequestException;
import com.example.backend.repository.UploadTicketRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.catchThrowableOfType;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class UploadTicketServiceTest {

    @Mock
    private UploadTicketRepository uploadTicketRepository;

    private UploadTicketService uploadTicketService;

    @BeforeEach
    void setUp() {
        uploadTicketService = new UploadTicketService(uploadTicketRepository);
    }

    @Test
    void validateAndConsumeTicket_wrongPurpose_shouldReturnLicenseFieldError() {
        User user = new User("Tony Stark", "tony@stark.com", "hash", Role.DRIVER);
        user.setId(2L);
        UUID ticketId = UUID.randomUUID();
        UploadTicket ticket = new UploadTicket(
                ticketId,
                user,
                UploadPurpose.PROFILE_PICTURE,
                "avatar.png",
                100L,
                "image/png",
                "pictureKey",
                "https://utfs.io/f/pictureKey",
                Instant.now().plusSeconds(900)
        );
        when(uploadTicketRepository.findById(ticketId)).thenReturn(Optional.of(ticket));

        BadRequestException exception = catchThrowableOfType(
                () -> uploadTicketService.validateAndConsumeTicket(
                        ticketId,
                        user,
                        UploadPurpose.LICENSE_DOCUMENT
                ),
                BadRequestException.class
        );

        assertThat(exception).isNotNull();
        assertThat(exception.getCode()).isEqualTo("UPLOAD_INVALID");
        assertThat(exception.getFieldErrors())
                .containsEntry("licenseDocumentUploadId", "Upload purpose mismatch");
    }
}
