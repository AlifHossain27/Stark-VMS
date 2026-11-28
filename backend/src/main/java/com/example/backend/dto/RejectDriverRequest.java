package com.example.backend.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record RejectDriverRequest(
        @NotBlank(message = "Rejection reason is required")
        @Size(min = 5, max = 500, message = "Rejection reason must be between 5 and 500 characters")
        String reason
) {
}
