package com.example.backend.repository;

import com.example.backend.entity.MaintenanceRecord;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

@Repository
public interface MaintenanceRecordRepository extends JpaRepository<MaintenanceRecord, Long>, JpaSpecificationExecutor<MaintenanceRecord> {

    Optional<MaintenanceRecord> findByIdAndVehicleId(Long id, Long vehicleId);

    void deleteByVehicleId(Long vehicleId);

    List<MaintenanceRecord> findByVehicleId(Long vehicleId);

    @Query("""
        SELECT count(m), coalesce(sum(m.cost), 0.00), max(m.serviceDate)
        FROM MaintenanceRecord m
        WHERE m.vehicle.id = :vehicleId
    """)
    List<Object[]> getVehicleMaintenanceSummary(@Param("vehicleId") Long vehicleId);

    @Query("""
        SELECT count(m), coalesce(sum(m.cost), 0.00)
        FROM MaintenanceRecord m
    """)
    List<Object[]> getTotalMaintenanceSummary();

    @Query("""
        SELECT count(m), coalesce(sum(m.cost), 0.00)
        FROM MaintenanceRecord m
        WHERE m.serviceDate >= :startOfMonth AND m.serviceDate <= :endOfMonth
    """)
    List<Object[]> getThisMonthMaintenanceSummary(@Param("startOfMonth") LocalDate startOfMonth, @Param("endOfMonth") LocalDate endOfMonth);

    @Query("""
        SELECT YEAR(m.serviceDate), MONTH(m.serviceDate), count(m), coalesce(sum(m.cost), 0.00)
        FROM MaintenanceRecord m
        WHERE m.serviceDate >= :startOf6Months AND m.serviceDate <= :endOf6Months
        GROUP BY YEAR(m.serviceDate), MONTH(m.serviceDate)
    """)
    List<Object[]> getMonthlyMaintenanceStats(@Param("startOf6Months") LocalDate startOf6Months, @Param("endOf6Months") LocalDate endOf6Months);

    List<MaintenanceRecord> findTop5ByOrderByServiceDateDescIdDesc();
}
