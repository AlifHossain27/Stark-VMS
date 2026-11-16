package com.example.backend.security;

import jakarta.annotation.PostConstruct;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.env.Environment;
import org.springframework.stereotype.Component;

import java.nio.charset.StandardCharsets;
import java.util.Arrays;

@Component
public class JwtProperties {

    private static final String DEV_FALLBACK_SECRET = "stark-vms-default-development-jwt-secret-key-at-least-32-chars-long";

    @Value("${jwt.secret:${JWT_SECRET:}}")
    private String secret;

    @Value("${jwt.expiration-minutes:${JWT_EXPIRATION_MINUTES:60}}")
    private long expirationMinutes;

    private final Environment environment;

    public JwtProperties(Environment environment) {
        this.environment = environment;
    }

    @PostConstruct
    public void validate() {
        boolean isDevOrTest = Arrays.stream(environment.getActiveProfiles())
                .anyMatch(p -> p.equalsIgnoreCase("dev") || p.equalsIgnoreCase("test"));

        // If secret is blank or too short
        if (secret == null || secret.trim().length() < 32) {
            if (isDevOrTest || environment.getActiveProfiles().length == 0) {
                // In dev/test profile or default local run, use safe dev fallback if unset
                this.secret = DEV_FALLBACK_SECRET;
            } else {
                throw new IllegalStateException("JWT_SECRET must be at least 32 bytes long in non-development profiles");
            }
        }
    }

    public byte[] getSecretBytes() {
        return secret.getBytes(StandardCharsets.UTF_8);
    }

    public String getSecret() {
        return secret;
    }

    public long getExpirationMinutes() {
        return expirationMinutes > 0 ? expirationMinutes : 60;
    }

    public long getExpirationSeconds() {
        return getExpirationMinutes() * 60;
    }
}

