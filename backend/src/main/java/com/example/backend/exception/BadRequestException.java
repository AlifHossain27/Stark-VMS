package com.example.backend.exception;

import java.util.Map;

public class BadRequestException extends RuntimeException {
    private final String code;
    private final Map<String, String> fieldErrors;

    public BadRequestException(String message) {
        this("BAD_REQUEST", message, null);
    }

    public BadRequestException(String message, Map<String, String> fieldErrors) {
        this("BAD_REQUEST", message, fieldErrors);
    }

    public BadRequestException(String code, String message) {
        this(code, message, null);
    }

    public BadRequestException(String code, String message, Map<String, String> fieldErrors) {
        super(message);
        this.code = code;
        this.fieldErrors = fieldErrors;
    }

    public String getCode() {
        return code;
    }

    public Map<String, String> getFieldErrors() {
        return fieldErrors;
    }
}
