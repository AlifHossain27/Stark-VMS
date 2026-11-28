package com.example.backend.storage;

public interface FileStorage {
    PresignedUpload createPresignedUpload(String fileName, long fileSize, String contentType);
    void delete(String fileKey);
}
