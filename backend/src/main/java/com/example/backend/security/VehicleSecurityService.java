package com.example.backend.security;

import com.example.backend.entity.Role;
import com.example.backend.entity.User;
import com.example.backend.entity.Vehicle;
import com.example.backend.repository.UserRepository;
import com.example.backend.repository.VehicleRepository;
import org.springframework.security.core.Authentication;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service("vehicleSecurityService")
public class VehicleSecurityService {

    private final VehicleRepository vehicleRepository;
    private final UserRepository userRepository;

    public VehicleSecurityService(VehicleRepository vehicleRepository, UserRepository userRepository) {
        this.vehicleRepository = vehicleRepository;
        this.userRepository = userRepository;
    }

    @Transactional(readOnly = true)
    public boolean canAccessVehicle(Authentication authentication, Long vehicleId) {
        if (authentication == null || !authentication.isAuthenticated()) {
            return false;
        }

        String email = authentication.getName();
        User user = userRepository.findByEmailIgnoreCase(email).orElse(null);
        if (user == null || !user.isEnabled()) {
            return false;
        }

        if (user.getRole() == Role.ADMIN || user.getRole() == Role.USER) {
            return true;
        }

        if (user.getRole() == Role.DRIVER) {
            Vehicle vehicle = vehicleRepository.findById(vehicleId).orElse(null);
            if (vehicle == null) {
                return true;
            }
            return vehicle.getDriver() != null
                    && vehicle.getDriver().getUser() != null
                    && vehicle.getDriver().getUser().getId().equals(user.getId());
        }

        return false;
    }

    @Transactional(readOnly = true)
    public boolean canWriteMaintenance(Authentication authentication, Long vehicleId) {
        if (authentication == null || !authentication.isAuthenticated()) {
            return false;
        }

        String email = authentication.getName();
        User user = userRepository.findByEmailIgnoreCase(email).orElse(null);
        if (user == null || !user.isEnabled()) {
            return false;
        }

        if (user.getRole() == Role.ADMIN) {
            return true;
        }

        if (user.getRole() == Role.DRIVER) {
            Vehicle vehicle = vehicleRepository.findById(vehicleId).orElse(null);
            return vehicle != null
                    && vehicle.getDriver() != null
                    && vehicle.getDriver().getUser() != null
                    && vehicle.getDriver().getUser().getId().equals(user.getId());
        }

        return false;
    }

    @Transactional(readOnly = true)
    public boolean canViewPrivateDriverDetails(Authentication authentication, Long vehicleId) {
        if (authentication == null || !authentication.isAuthenticated()) {
            return false;
        }

        String email = authentication.getName();
        User user = userRepository.findByEmailIgnoreCase(email).orElse(null);
        if (user == null || !user.isEnabled()) {
            return false;
        }

        if (user.getRole() == Role.ADMIN) {
            return true;
        }

        if (user.getRole() == Role.DRIVER && vehicleId != null) {
            Vehicle vehicle = vehicleRepository.findById(vehicleId).orElse(null);
            return vehicle != null
                    && vehicle.getDriver() != null
                    && vehicle.getDriver().getUser() != null
                    && vehicle.getDriver().getUser().getId().equals(user.getId());
        }

        return false;
    }
}
