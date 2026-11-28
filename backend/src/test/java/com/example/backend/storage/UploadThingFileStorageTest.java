package com.example.backend.storage;

import tools.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.core.env.Environment;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;

import java.util.Base64;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.*;
import static org.springframework.test.web.client.response.MockRestResponseCreators.*;

class UploadThingFileStorageTest {

    private UploadThingFileStorage fileStorage;
    private MockRestServiceServer mockServer;
    private ObjectMapper objectMapper;

    @BeforeEach
    void setUp() {
        objectMapper = new ObjectMapper();
        Environment environment = mock(Environment.class);
        when(environment.getActiveProfiles()).thenReturn(new String[]{"dev"});

        // Token encoding: {"apiKey":"sk_live_test_key_12345","appId":"app_123"}
        String tokenJson = "{\"apiKey\":\"sk_live_test_key_12345\",\"appId\":\"app_123\"}";
        String base64Token = Base64.getEncoder().encodeToString(tokenJson.getBytes());

        RestClient.Builder builder = RestClient.builder();
        fileStorage = new UploadThingFileStorage(base64Token, environment, builder, objectMapper);
        mockServer = MockRestServiceServer.bindTo(builder).build();
        fileStorage.init();
    }

    @Test
    void createPresignedUpload_success_shouldReturnPresignedUpload() {
        String providerResponse = """
                {
                  "url": "https://pdx1.ingest.uploadthing.com/testKey123?expires=1794924764794",
                  "key": "testKey123"
                }
                """;

        mockServer.expect(requestTo("https://api.uploadthing.com/v7/prepareUpload"))
                .andExpect(method(HttpMethod.POST))
                .andExpect(header("x-uploadthing-api-key", "sk_live_test_key_12345"))
                .andExpect(content().contentType(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.fileName").value("document.pdf"))
                .andExpect(jsonPath("$.fileSize").value(1024))
                .andExpect(jsonPath("$.fileType").value("application/pdf"))
                .andExpect(jsonPath("$.acl").value("public-read"))
                .andRespond(withSuccess(providerResponse, MediaType.APPLICATION_JSON));

        PresignedUpload result = fileStorage.createPresignedUpload("document.pdf", 1024L, "application/pdf");

        assertThat(result).isNotNull();
        assertThat(result.fileKey()).isEqualTo("testKey123");
        assertThat(result.fileUrl()).isEqualTo("https://utfs.io/f/testKey123");
        assertThat(result.uploadUrl()).contains("testKey123");
        mockServer.verify();
    }

    @Test
    void createPresignedUpload_providerError_shouldThrowStorageExceptionWithoutLeakingSecrets() {
        mockServer.expect(requestTo("https://api.uploadthing.com/v7/prepareUpload"))
                .andExpect(method(HttpMethod.POST))
                .andRespond(withServerError().body("{\"sensitive\":\"leak\"}"));

        assertThatThrownBy(() -> fileStorage.createPresignedUpload("document.pdf", 1024L, "application/pdf"))
                .isInstanceOf(StorageException.class)
                .hasMessageContaining("Storage provider failed")
                .hasMessageNotContaining("sk_live_test_key_12345")
                .hasMessageNotContaining("sensitive");

        mockServer.verify();
    }

    @Test
    void delete_success_shouldCallDeleteFilesEndpoint() {
        String deleteResponse = "{\"success\":true,\"deletedCount\":1}";

        mockServer.expect(requestTo("https://api.uploadthing.com/v6/deleteFiles"))
                .andExpect(method(HttpMethod.POST))
                .andExpect(header("x-uploadthing-api-key", "sk_live_test_key_12345"))
                .andExpect(content().contentType(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.fileKeys[0]").value("fileKeyToDelete"))
                .andRespond(withSuccess(deleteResponse, MediaType.APPLICATION_JSON));

        fileStorage.delete("fileKeyToDelete");
        mockServer.verify();
    }
}

