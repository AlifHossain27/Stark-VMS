package com.example.backend.security;

import com.example.backend.entity.Driver;
import com.example.backend.entity.Role;
import com.example.backend.entity.User;
import com.example.backend.entity.Vehicle;
import com.example.backend.repository.UserRepository;
import com.example.backend.repository.VehicleRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.core.Authentication;

import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class VehicleSecurityServiceTest {

    @Mock
    private VehicleRepository vehicleRepository;

    @Mock
    private UserRepository userRepository;

    @InjectMocks
    private VehicleSecurityService vehicleSecurityService;

    @Test
    void adminCanViewPrivateDriverDetails() {
        User admin = user(1L, "admin@stark.com", Role.ADMIN);
        Authentication authentication = authenticationFor("admin@stark.com");
        when(userRepository.findByEmailIgnoreCase("admin@stark.com")).thenReturn(Optional.of(admin));

        assertThat(vehicleSecurityService.canViewPrivateDriverDetails(authentication, 5L)).isTrue();
    }

    @Test
    void assignedDriverCanViewOwnPrivateDriverDetails() {
        User driverUser = user(7L, "driver@stark.com", Role.DRIVER);
        Authentication authentication = authenticationFor("driver@stark.com");
        when(userRepository.findByEmailIgnoreCase("driver@stark.com")).thenReturn(Optional.of(driverUser));

        Vehicle vehicle = vehicleOwnedBy(driverUser);
        when(vehicleRepository.findById(5L)).thenReturn(Optional.of(vehicle));

        assertThat(vehicleSecurityService.canViewPrivateDriverDetails(authentication, 5L)).isTrue();
    }

    @Test
    void otherDriverCannotViewPrivateDriverDetails() {
        User otherDriver = user(8L, "other@stark.com", Role.DRIVER);
        Authentication authentication = authenticationFor("other@stark.com");
        when(userRepository.findByEmailIgnoreCase("other@stark.com")).thenReturn(Optional.of(otherDriver));

        User assignedUser = user(7L, "driver@stark.com", Role.DRIVER);
        when(vehicleRepository.findById(5L)).thenReturn(Optional.of(vehicleOwnedBy(assignedUser)));

        assertThat(vehicleSecurityService.canViewPrivateDriverDetails(authentication, 5L)).isFalse();
    }

    @Test
    void regularUserCannotViewPrivateDriverDetails() {
        User regularUser = user(9L, "user@stark.com", Role.USER);
        Authentication authentication = authenticationFor("user@stark.com");
        when(userRepository.findByEmailIgnoreCase("user@stark.com")).thenReturn(Optional.of(regularUser));

        assertThat(vehicleSecurityService.canViewPrivateDriverDetails(authentication, 5L)).isFalse();
    }

    @Test
    void disabledAdminCannotViewPrivateDriverDetails() {
        User admin = user(1L, "admin@stark.com", Role.ADMIN);
        admin.setEnabled(false);
        Authentication authentication = authenticationFor("admin@stark.com");
        when(userRepository.findByEmailIgnoreCase("admin@stark.com")).thenReturn(Optional.of(admin));

        assertThat(vehicleSecurityService.canViewPrivateDriverDetails(authentication, 5L)).isFalse();
    }

    @Test
    void adminCanWriteMaintenance() {
        User admin = user(1L, "admin@stark.com", Role.ADMIN);
        Authentication authentication = authenticationFor("admin@stark.com");
        when(userRepository.findByEmailIgnoreCase("admin@stark.com")).thenReturn(Optional.of(admin));

        assertThat(vehicleSecurityService.canWriteMaintenance(authentication, 5L)).isTrue();
    }

    @Test
    void assignedDriverCanWriteMaintenance() {
        User driverUser = user(7L, "driver@stark.com", Role.DRIVER);
        Authentication authentication = authenticationFor("driver@stark.com");
        when(userRepository.findByEmailIgnoreCase("driver@stark.com")).thenReturn(Optional.of(driverUser));
        when(vehicleRepository.findById(5L)).thenReturn(Optional.of(vehicleOwnedBy(driverUser)));

        assertThat(vehicleSecurityService.canWriteMaintenance(authentication, 5L)).isTrue();
    }

    @Test
    void otherDriverCannotWriteMaintenance() {
        User otherDriver = user(8L, "other@stark.com", Role.DRIVER);
        Authentication authentication = authenticationFor("other@stark.com");
        when(userRepository.findByEmailIgnoreCase("other@stark.com")).thenReturn(Optional.of(otherDriver));
        when(vehicleRepository.findById(5L)).thenReturn(Optional.of(vehicleOwnedBy(user(7L, "driver@stark.com", Role.DRIVER))));

        assertThat(vehicleSecurityService.canWriteMaintenance(authentication, 5L)).isFalse();
    }

    @Test
    void regularUserCannotWriteMaintenance() {
        User regularUser = user(9L, "user@stark.com", Role.USER);
        Authentication authentication = authenticationFor("user@stark.com");
        when(userRepository.findByEmailIgnoreCase("user@stark.com")).thenReturn(Optional.of(regularUser));

        assertThat(vehicleSecurityService.canWriteMaintenance(authentication, 5L)).isFalse();
    }

    private User user(long id, String email, Role role) {
        User user = new User("Test User", email, "hash", role);
        user.setId(id);
        return user;
    }

    private Authentication authenticationFor(String email) {
        Authentication authentication = mock(Authentication.class);
        when(authentication.isAuthenticated()).thenReturn(true);
        when(authentication.getName()).thenReturn(email);
        return authentication;
    }

    private Vehicle vehicleOwnedBy(User user) {
        Driver driver = new Driver();
        driver.setId(3L);
        driver.setUser(user);

        Vehicle vehicle = new Vehicle(
                "DHAKA-METRO-GA-11-2233",
                "Toyota",
                "Hiace",
                "Stark Logistics",
                com.example.backend.entity.VehicleType.VAN,
                com.example.backend.entity.VehicleStatus.ACTIVE,
                driver
        );
        vehicle.setId(5L);
        return vehicle;
    }
}
