package com.example.backend.storage;

public class StorageException extends RuntimeException {
    private final String code;

    public StorageException(String message) {
        super(message);
        this.code = "STORAGE_ERROR";
    }

    public StorageException(String message, Throwable cause) {
        super(message, cause);
        this.code = "STORAGE_ERROR";
    }

    public String getCode() {
        return code;
    }
}
