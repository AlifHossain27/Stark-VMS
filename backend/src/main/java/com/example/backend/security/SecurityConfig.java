package com.example.backend.security;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.annotation.web.configurers.HeadersConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;

import javax.crypto.spec.SecretKeySpec;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;

@Configuration
@EnableWebSecurity
@EnableMethodSecurity
public class SecurityConfig {

    private final JwtProperties jwtProperties;
    private final RestAuthenticationEntryPoint authenticationEntryPoint;
    private final RestAccessDeniedHandler accessDeniedHandler;
    private final org.springframework.core.convert.converter.Converter<org.springframework.security.oauth2.jwt.Jwt, org.springframework.security.authentication.AbstractAuthenticationToken> jwtAuthenticationConverter;

    @Value("${cors.allowed-origins:*}")
    private String allowedOrigins;

    public SecurityConfig(JwtProperties jwtProperties,
                          RestAuthenticationEntryPoint authenticationEntryPoint,
                          RestAccessDeniedHandler accessDeniedHandler,
                          org.springframework.core.convert.converter.Converter<org.springframework.security.oauth2.jwt.Jwt, org.springframework.security.authentication.AbstractAuthenticationToken> jwtAuthenticationConverter) {
        this.jwtProperties = jwtProperties;
        this.authenticationEntryPoint = authenticationEntryPoint;
        this.accessDeniedHandler = accessDeniedHandler;
        this.jwtAuthenticationConverter = jwtAuthenticationConverter;
    }

    @Bean
    public SecurityFilterChain securityFilterChain(HttpSecurity http) throws Exception {
        http
                .csrf(AbstractHttpConfigurer::disable)
                .cors(cors -> cors.configurationSource(corsConfigurationSource()))
                .sessionManagement(sm -> sm.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .headers(headers -> headers.frameOptions(HeadersConfigurer.FrameOptionsConfig::disable))
                .authorizeHttpRequests(auth -> auth
                        // Public endpoints
                        .requestMatchers(HttpMethod.POST, "/api/auth/register", "/api/auth/login").permitAll()
                        .requestMatchers("/h2-console/**", "/error").permitAll()

                        // Auth me endpoint (all authenticated users)
                        .requestMatchers(HttpMethod.GET, "/api/auth/me").hasAnyRole("ADMIN", "USER", "DRIVER")

                        // Drivers self-service (/me) strictly DRIVER only
                        .requestMatchers("/api/drivers/me").hasRole("DRIVER")

                        // All other driver endpoints strictly ADMIN only
                        .requestMatchers("/api/drivers", "/api/drivers/**").hasRole("ADMIN")

                        // Presign upload: ADMIN and DRIVER
                        .requestMatchers(HttpMethod.POST, "/api/uploads/presign").hasAnyRole("ADMIN", "DRIVER")

                        // Dashboard summary: ADMIN only
                        .requestMatchers(HttpMethod.GET, "/api/dashboard/summary").hasRole("ADMIN")

                        // Vehicle maintenance: reads for ADMIN, USER, DRIVER; writes for ADMIN and assigned DRIVER
                        .requestMatchers(HttpMethod.GET, "/api/vehicles/{vehicleId}/maintenance", "/api/vehicles/{vehicleId}/maintenance/**").hasAnyRole("ADMIN", "USER", "DRIVER")
                        .requestMatchers(HttpMethod.POST, "/api/vehicles/{vehicleId}/maintenance").hasAnyRole("ADMIN", "DRIVER")
                        .requestMatchers(HttpMethod.PUT, "/api/vehicles/{vehicleId}/maintenance/{recordId}").hasAnyRole("ADMIN", "DRIVER")
                        .requestMatchers(HttpMethod.DELETE, "/api/vehicles/{vehicleId}/maintenance/{recordId}").hasRole("ADMIN")
                        .requestMatchers("/api/vehicles/{vehicleId}/maintenance", "/api/vehicles/{vehicleId}/maintenance/**").hasRole("ADMIN")

                        // Legacy document alerts: ADMIN only
                        .requestMatchers(HttpMethod.GET, "/api/documents/alerts").hasRole("ADMIN")

                        // Unified alerts: ADMIN sees all, DRIVER is scoped in the service
                        .requestMatchers(HttpMethod.GET, "/api/alerts", "/api/alerts/counts").hasAnyRole("ADMIN", "DRIVER")

                        // Vehicle documents: ADMIN, USER, DRIVER (DRIVER checked for assigned ownership)
                        .requestMatchers(HttpMethod.GET, "/api/vehicles/{vehicleId}/documents", "/api/vehicles/{vehicleId}/documents/**").hasAnyRole("ADMIN", "USER", "DRIVER")
                        .requestMatchers("/api/vehicles/{vehicleId}/documents", "/api/vehicles/{vehicleId}/documents/**").hasRole("ADMIN")

                        // Vehicles list: ADMIN and USER (DRIVER is forbidden per matrix)
                        .requestMatchers(HttpMethod.GET, "/api/vehicles").hasAnyRole("ADMIN", "USER")

                        // Vehicles get one: ADMIN, USER, DRIVER (DRIVER checked for assigned ownership)
                        .requestMatchers(HttpMethod.GET, "/api/vehicles/{id}").hasAnyRole("ADMIN", "USER", "DRIVER")

                        // Vehicles write endpoints: ADMIN only
                        .requestMatchers(HttpMethod.POST, "/api/vehicles").hasRole("ADMIN")
                        .requestMatchers(HttpMethod.PUT, "/api/vehicles/**").hasRole("ADMIN")
                        .requestMatchers(HttpMethod.PATCH, "/api/vehicles/**").hasRole("ADMIN")
                        .requestMatchers(HttpMethod.DELETE, "/api/vehicles/**").hasRole("ADMIN")

                        // Default deny: any other request requires ADMIN
                        .anyRequest().hasRole("ADMIN")
                )
                .oauth2ResourceServer(oauth2 -> oauth2
                        .jwt(jwt -> jwt
                                .decoder(jwtDecoder())
                                .jwtAuthenticationConverter(jwtAuthenticationConverter)
                        )
                        .authenticationEntryPoint(authenticationEntryPoint)
                        .accessDeniedHandler(accessDeniedHandler)
                )
                .exceptionHandling(ex -> ex
                        .authenticationEntryPoint(authenticationEntryPoint)
                        .accessDeniedHandler(accessDeniedHandler)
                );

        return http.build();
    }

    @Bean
    public JwtDecoder jwtDecoder() {
        return NimbusJwtDecoder.withSecretKey(new SecretKeySpec(jwtProperties.getSecretBytes(), "HmacSHA256"))
                .macAlgorithm(MacAlgorithm.HS256)
                .build();
    }

    @Bean
    public PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder();
    }

    @Bean
    public CorsConfigurationSource corsConfigurationSource() {
        CorsConfiguration config = new CorsConfiguration();

        if (allowedOrigins != null && !allowedOrigins.isBlank()) {
            if ("*".equals(allowedOrigins.trim())) {
                config.addAllowedOriginPattern("*");
            } else {
                List<String> origins = Arrays.stream(allowedOrigins.split(","))
                        .map(String::trim)
                        .filter(s -> !s.isEmpty())
                        .toList();
                config.setAllowedOrigins(origins);
            }
        } else {
            config.addAllowedOriginPattern("*");
        }

        config.setAllowedMethods(Arrays.asList("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"));
        config.setAllowedHeaders(Arrays.asList("Authorization", "Content-Type", "Accept", "X-Requested-With", "Origin"));
        config.setExposedHeaders(Collections.singletonList("Location"));
        config.setAllowCredentials(true);
        config.setMaxAge(3600L);

        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/**", config);
        return source;
    }
}
