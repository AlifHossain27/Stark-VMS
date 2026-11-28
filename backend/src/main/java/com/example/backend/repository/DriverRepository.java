package com.example.backend.repository;

import com.example.backend.entity.Driver;
import com.example.backend.entity.VerificationStatus;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

@Repository
public interface DriverRepository extends JpaRepository<Driver, Long>, JpaSpecificationExecutor<Driver> {

    Optional<Driver> findByUserId(Long userId);

    boolean existsByLicenseNumberIgnoreCase(String licenseNumber);

    boolean existsByLicenseNumberIgnoreCaseAndIdNot(String licenseNumber, Long id);

    List<Driver> findByVerificationStatusOrderByFullNameAsc(VerificationStatus status);

    @Query("SELECT d.verificationStatus, count(d) FROM Driver d GROUP BY d.verificationStatus")
    List<Object[]> getDriverStatusCounts();

    @Query("""
        SELECT count(d) FROM Driver d
        WHERE d.verificationStatus = com.example.backend.entity.VerificationStatus.VERIFIED
          AND (d.licenseExpiryDate IS NOT NULL AND d.licenseExpiryDate >= :today)
          AND d.id NOT IN (SELECT v.driver.id FROM Vehicle v WHERE v.driver IS NOT NULL)
    """)
    long countAvailableDrivers(@Param("today") LocalDate today);
}
