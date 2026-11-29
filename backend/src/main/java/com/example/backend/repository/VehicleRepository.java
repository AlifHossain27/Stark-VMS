package com.example.backend.repository;

import com.example.backend.entity.Vehicle;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface VehicleRepository extends JpaRepository<Vehicle, Long>, JpaSpecificationExecutor<Vehicle> {
    boolean existsByVehicleNumberIgnoreCase(String vehicleNumber);
    boolean existsByVehicleNumberIgnoreCaseAndIdNot(String vehicleNumber, Long id);
    Optional<Vehicle> findByVehicleNumberIgnoreCase(String vehicleNumber);
    boolean existsByDriverId(Long driverId);
    boolean existsByDriverIdAndIdNot(Long driverId, Long id);
    Optional<Vehicle> findByDriverId(Long driverId);
    Optional<Vehicle> findByDriverUserId(Long userId);

    @Query("SELECT v FROM Vehicle v WHERE v.driver.id IN :driverIds")
    List<Vehicle> findAllByDriverIds(@Param("driverIds") List<Long> driverIds);

    @Override
    @EntityGraph(attributePaths = {"driver"})
    Page<Vehicle> findAll(Specification<Vehicle> spec, Pageable pageable);

    @Override
    @EntityGraph(attributePaths = {"driver"})
    Optional<Vehicle> findById(Long id);

    @Query("SELECT v.status, count(v) FROM Vehicle v GROUP BY v.status")
    List<Object[]> getVehicleStatusCounts();

    long countByDriverIsNotNull();
}
