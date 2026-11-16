package com.example.backend.security;

import com.example.backend.dto.ErrorResponse;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.core.AuthenticationException;
import org.springframework.security.oauth2.server.resource.InvalidBearerTokenException;
import org.springframework.security.web.AuthenticationEntryPoint;
import org.springframework.stereotype.Component;
import tools.jackson.databind.ObjectMapper;

import java.io.IOException;
import java.time.Instant;

@Component
public class RestAuthenticationEntryPoint implements AuthenticationEntryPoint {

    private final ObjectMapper objectMapper;

    public RestAuthenticationEntryPoint(ObjectMapper objectMapper) {
        this.objectMapper = objectMapper;
    }

    @Override
    public void commence(HttpServletRequest request, HttpServletResponse response,
                         AuthenticationException authException) throws IOException {
        response.setStatus(HttpStatus.UNAUTHORIZED.value());
        response.setContentType(MediaType.APPLICATION_JSON_VALUE);
        response.setCharacterEncoding("UTF-8");

        String code = "UNAUTHORIZED";
        String message = "Authentication is required to access this resource";

        String exceptionMsg = authException.getMessage() != null ? authException.getMessage().toLowerCase() : "";
        if (exceptionMsg.contains("expired") ||
            (authException.getCause() != null && authException.getCause().getMessage() != null &&
             authException.getCause().getMessage().toLowerCase().contains("expired"))) {
            code = "TOKEN_EXPIRED";
            message = "Access token has expired. Please sign in again.";
        } else if (authException instanceof InvalidBearerTokenException) {
            code = "INVALID_TOKEN";
            message = "Invalid access token";
        }

        ErrorResponse errorResponse = new ErrorResponse(
                Instant.now(),
                HttpStatus.UNAUTHORIZED.value(),
                HttpStatus.UNAUTHORIZED.getReasonPhrase(),
                code,
                message,
                null
        );

        response.getWriter().write(objectMapper.writeValueAsString(errorResponse));
    }
}

