package com.example.backend.service;

import com.example.backend.entity.UploadPurpose;
import com.example.backend.entity.UploadTicket;
import com.example.backend.entity.User;
import com.example.backend.exception.BadRequestException;
import com.example.backend.repository.UploadTicketRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.Map;
import java.util.UUID;

@Service
public class UploadTicketService {

    private final UploadTicketRepository uploadTicketRepository;

    public UploadTicketService(UploadTicketRepository uploadTicketRepository) {
        this.uploadTicketRepository = uploadTicketRepository;
    }

    @Transactional
    public UploadTicket validateAndConsumeTicket(UUID uploadId, User user, UploadPurpose expectedPurpose) {
        if (uploadId == null) {
            return null;
        }

        UploadTicket ticket = uploadTicketRepository.findById(uploadId)
                .orElseThrow(() -> new BadRequestException(
                        "UPLOAD_INVALID",
                        "Upload ticket not found",
                        Map.of("profilePictureUploadId", "Upload ticket not found")
                ));

        if (ticket.getPurpose() != expectedPurpose) {
            throw new BadRequestException(
                    "UPLOAD_INVALID",
                    "Upload ticket purpose does not match expected purpose",
                    Map.of("profilePictureUploadId", "Upload purpose mismatch")
            );
        }

        if (user != null && !ticket.getUser().getId().equals(user.getId())) {
            throw new BadRequestException(
                    "UPLOAD_INVALID",
                    "Upload ticket was created by another user",
                    Map.of("profilePictureUploadId", "Upload ticket was created by another user")
            );
        }

        if (ticket.getExpiresAt().isBefore(Instant.now())) {
            throw new BadRequestException(
                    "UPLOAD_INVALID",
                    "Upload ticket has expired",
                    Map.of("profilePictureUploadId", "Upload ticket has expired")
            );
        }

        if (ticket.getUsedAt() != null) {
            throw new BadRequestException(
                    "UPLOAD_INVALID",
                    "Upload ticket has already been used",
                    Map.of("profilePictureUploadId", "Upload ticket has already been used")
            );
        }

        ticket.setUsedAt(Instant.now());
        return uploadTicketRepository.save(ticket);
    }
}
