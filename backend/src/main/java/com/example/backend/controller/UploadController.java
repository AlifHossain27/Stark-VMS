package com.example.backend.controller;

import com.example.backend.dto.PresignRequest;
import com.example.backend.dto.PresignResponse;
import com.example.backend.service.UploadPresignService;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/uploads")
public class UploadController {

    private final UploadPresignService uploadPresignService;

    public UploadController(UploadPresignService uploadPresignService) {
        this.uploadPresignService = uploadPresignService;
    }

    @PostMapping("/presign")
    @PreAuthorize("hasAnyRole('ADMIN', 'DRIVER')")
    public ResponseEntity<PresignResponse> presignUpload(
            Authentication authentication,
            @Valid @RequestBody PresignRequest request
    ) {
        PresignResponse response = uploadPresignService.presignUpload(authentication.getName(), request);
        return ResponseEntity.ok(response);
    }
}
