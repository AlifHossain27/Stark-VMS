package com.example.backend.dto;

import com.example.backend.entity.UploadPurpose;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

public record PresignRequest(
        @NotNull(message = "Purpose is required")
        UploadPurpose purpose,

        @NotBlank(message = "File name is required")
        @Size(max = 255, message = "File name must not exceed 255 characters")
        String fileName,

        @NotNull(message = "File size is required")
        @Positive(message = "File size must be greater than zero")
        Long fileSize,

        @NotBlank(message = "Content type is required")
        String contentType
) {
}
