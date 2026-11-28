package com.example.backend.exception;

public class RateLimitException extends RuntimeException {
    private final String code;
    private final Integer retryAfterSeconds;

    public RateLimitException(String code, String message) {
        this(code, message, null);
    }

    public RateLimitException(String code, String message, Integer retryAfterSeconds) {
        super(message);
        this.code = code;
        this.retryAfterSeconds = retryAfterSeconds;
    }

    public String getCode() {
        return code;
    }

    public Integer getRetryAfterSeconds() {
        return retryAfterSeconds;
    }
}
