package com.example.backend.dto;

import com.example.backend.entity.DocumentType;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.LocalDate;
import java.util.UUID;

public record DocumentRequest(
        UUID uploadId,

        @NotNull(message = "Document type is required")
        DocumentType documentType,

        @Size(max = 50, message = "Document number must not exceed 50 characters")
        String documentNumber,

        LocalDate issueDate,

        LocalDate expiryDate,

        @Size(max = 500, message = "Notes must not exceed 500 characters")
        String notes
) {
}
