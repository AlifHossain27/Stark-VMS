package com.example.backend.repository;

import com.example.backend.entity.DocumentType;
import com.example.backend.entity.VehicleDocument;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.util.List;

@Repository
public interface VehicleDocumentRepository extends JpaRepository<VehicleDocument, Long> {

    List<VehicleDocument> findByVehicleIdOrderByDocumentTypeAscExpiryDateAsc(Long vehicleId);

    List<VehicleDocument> findByVehicleIdAndDocumentTypeOrderByDocumentTypeAscExpiryDateAsc(Long vehicleId, DocumentType documentType);

    boolean existsByVehicleIdAndDocumentType(Long vehicleId, DocumentType documentType);

    boolean existsByVehicleIdAndDocumentTypeAndIdNot(Long vehicleId, DocumentType documentType, Long id);

    List<VehicleDocument> findByVehicleId(Long vehicleId);

    Page<VehicleDocument> findByExpiryDateLessThanOrderByExpiryDateAsc(LocalDate today, Pageable pageable);

    Page<VehicleDocument> findByExpiryDateBetweenOrderByExpiryDateAsc(LocalDate start, LocalDate end, Pageable pageable);

    @Query("""
        SELECT d FROM VehicleDocument d
        LEFT JOIN FETCH d.vehicle
        LEFT JOIN FETCH d.uploadedBy
        WHERE d.id IN :ids
        ORDER BY d.id ASC
    """)
    List<VehicleDocument> findAllWithRelationsByIdIn(@Param("ids") List<Long> ids);

    @Query("""
        SELECT d.vehicle.id,
               SUM(CASE WHEN d.expiryDate < :today THEN 1L ELSE 0L END),
               SUM(CASE WHEN d.expiryDate >= :today AND d.expiryDate <= :threshold THEN 1L ELSE 0L END)
        FROM VehicleDocument d
        WHERE d.vehicle.id IN :vehicleIds
        GROUP BY d.vehicle.id
    """)
    List<Object[]> getAlertCountsForVehicleIds(
            @Param("vehicleIds") List<Long> vehicleIds,
            @Param("today") LocalDate today,
            @Param("threshold") LocalDate threshold
    );

    @Query("""
        SELECT SUM(CASE WHEN d.expiryDate < :today THEN 1L ELSE 0L END),
               SUM(CASE WHEN d.expiryDate >= :today AND d.expiryDate <= :threshold THEN 1L ELSE 0L END)
        FROM VehicleDocument d
        WHERE d.vehicle.id = :vehicleId
    """)
    List<Object[]> getAlertCountsForVehicleId(
            @Param("vehicleId") Long vehicleId,
            @Param("today") LocalDate today,
            @Param("threshold") LocalDate threshold
    );

    @Query("""
        SELECT count(d),
               SUM(CASE WHEN d.expiryDate IS NULL THEN 1L ELSE 0L END),
               SUM(CASE WHEN d.expiryDate < :today THEN 1L ELSE 0L END),
               SUM(CASE WHEN d.expiryDate >= :today AND d.expiryDate <= :threshold THEN 1L ELSE 0L END),
               SUM(CASE WHEN d.expiryDate > :threshold THEN 1L ELSE 0L END)
        FROM VehicleDocument d
    """)
    List<Object[]> getDocumentDashboardStats(
            @Param("today") LocalDate today,
            @Param("threshold") LocalDate threshold
    );

    List<VehicleDocument> findTop5ByExpiryDateLessThanEqualAndExpiryDateIsNotNullOrderByExpiryDateAscIdAsc(LocalDate threshold);
}
