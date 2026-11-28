package com.example.backend.storage;

import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import jakarta.annotation.PostConstruct;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.env.Environment;
import org.springframework.http.MediaType;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;

import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.*;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

@Service
public class UploadThingFileStorage implements FileStorage {

    private static final Logger log = LoggerFactory.getLogger(UploadThingFileStorage.class);
    private static final Pattern EXPIRES_PATTERN = Pattern.compile("[?&]expires=([0-9]+)");

    private final String rawToken;
    private final Environment environment;
    private final RestClient restClient;
    private final ObjectMapper objectMapper;

    private String apiKey;
    private String appId;

    @org.springframework.beans.factory.annotation.Autowired
    public UploadThingFileStorage(
            @Value("${uploadthing.token:${UPLOADTHING_TOKEN:}}") String rawToken,
            Environment environment,
            ObjectMapper objectMapper
    ) {
        this(rawToken, environment, RestClient.builder(), objectMapper);
    }

    public UploadThingFileStorage(
            String rawToken,
            Environment environment,
            RestClient.Builder restClientBuilder,
            ObjectMapper objectMapper
    ) {
        this.rawToken = rawToken;
        this.environment = environment;
        this.objectMapper = objectMapper;

        this.restClient = restClientBuilder
                .baseUrl("https://api.uploadthing.com")
                .build();
    }

    @PostConstruct
    public void init() {
        boolean isDevOrTest = Arrays.stream(environment.getActiveProfiles())
                .anyMatch(p -> p.equalsIgnoreCase("dev") || p.equalsIgnoreCase("test"))
                || environment.getActiveProfiles().length == 0;

        String cleanedToken = cleanToken(rawToken);
        if (cleanedToken == null || cleanedToken.isBlank()) {
            if (!isDevOrTest) {
                throw new IllegalStateException("UPLOADTHING_TOKEN is required in non-dev profiles");
            }
            log.warn("UPLOADTHING_TOKEN is not configured in dev/test profile. Storage operations will fail with 502 STORAGE_ERROR.");
            return;
        }

        try {
            byte[] decoded;
            try {
                decoded = Base64.getDecoder().decode(cleanedToken);
            } catch (IllegalArgumentException e) {
                decoded = Base64.getUrlDecoder().decode(cleanedToken);
            }
            JsonNode root = objectMapper.readTree(decoded);
            if (root.has("apiKey")) {
                this.apiKey = root.get("apiKey").asText();
                this.appId = root.has("appId") ? root.get("appId").asText() : null;
            } else {
                this.apiKey = cleanedToken;
            }
        } catch (Exception e) {
            this.apiKey = cleanedToken;
        }
    }

    @Override
    public PresignedUpload createPresignedUpload(String fileName, long fileSize, String contentType) {
        ensureConfigured();

        try {
            Map<String, Object> body = Map.of(
                    "fileName", fileName,
                    "fileSize", fileSize,
                    "fileType", contentType,
                    "acl", "public-read"
            );

            String responseBody = restClient.post()
                    .uri("/v7/prepareUpload")
                    .header("x-uploadthing-api-key", apiKey)
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(body)
                    .retrieve()
                    .body(String.class);

            if (responseBody == null || responseBody.isBlank()) {
                throw new StorageException("Empty response from storage provider");
            }

            JsonNode node = objectMapper.readTree(responseBody);
            String uploadUrl = node.path("url").asText(null);
            String fileKey = node.path("key").asText(null);

            if (uploadUrl == null || fileKey == null) {
                throw new StorageException("Storage provider returned incomplete presigned upload data");
            }

            String fileUrl = "https://utfs.io/f/" + fileKey;
            Instant expiresAt = parseExpiry(uploadUrl);

            return new PresignedUpload(uploadUrl, fileKey, fileUrl, expiresAt);
        } catch (StorageException e) {
            throw e;
        } catch (Exception e) {
            log.error("Failed to prepare upload with storage provider: {}", e.getClass().getSimpleName());
            throw new StorageException("Storage provider failed to create presigned upload", e);
        }
    }

    @Override
    public void delete(String fileKey) {
        if (fileKey == null || fileKey.isBlank()) {
            return;
        }

        ensureConfigured();

        try {
            Map<String, Object> body = Map.of("fileKeys", List.of(fileKey));

            restClient.post()
                    .uri("/v6/deleteFiles")
                    .header("x-uploadthing-api-key", apiKey)
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(body)
                    .retrieve()
                    .toBodilessEntity();
        } catch (Exception e) {
            log.warn("Failed to delete file key from storage provider: {}", e.getClass().getSimpleName());
            // Best effort: log sanitized failure without leaking token or keys
        }
    }

    private void ensureConfigured() {
        if (apiKey == null || apiKey.isBlank()) {
            throw new StorageException("UploadThing token is not configured in dev profile");
        }
    }

    private String cleanToken(String token) {
        if (token == null) return null;
        String trimmed = token.trim();
        if ((trimmed.startsWith("'") && trimmed.endsWith("'")) ||
            (trimmed.startsWith("\"") && trimmed.endsWith("\""))) {
            return trimmed.substring(1, trimmed.length() - 1).trim();
        }
        return trimmed;
    }

    private Instant parseExpiry(String uploadUrl) {
        Matcher matcher = EXPIRES_PATTERN.matcher(uploadUrl);
        if (matcher.find()) {
            try {
                long epochMillis = Long.parseLong(matcher.group(1));
                Instant expiresAt = Instant.ofEpochMilli(epochMillis);
                Instant maxAllowed = Instant.now().plus(15, ChronoUnit.MINUTES);
                return expiresAt.isBefore(maxAllowed) ? expiresAt : maxAllowed;
            } catch (NumberFormatException ignored) {
            }
        }
        return Instant.now().plus(15, ChronoUnit.MINUTES);
    }

    // Helper for testing
    void setApiKey(String apiKey) {
        this.apiKey = apiKey;
    }
}
