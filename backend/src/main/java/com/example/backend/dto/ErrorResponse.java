package com.example.backend.dto;

import com.fasterxml.jackson.annotation.JsonInclude;

import java.time.Instant;
import java.util.Map;

@JsonInclude(JsonInclude.Include.NON_NULL)
public record ErrorResponse(
        Instant timestamp,
        int status,
        String error,
        String code,
        String message,
        Map<String, String> fieldErrors
) {
    public ErrorResponse(Instant timestamp, int status, String error, String message, Map<String, String> fieldErrors) {
        this(timestamp, status, error, null, message, fieldErrors);
    }
}
