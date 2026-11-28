package com.example.backend.repository;

import com.example.backend.entity.UploadTicket;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.UUID;

@Repository
public interface UploadTicketRepository extends JpaRepository<UploadTicket, UUID> {
    long countByUserIdAndCreatedAtAfter(Long userId, java.time.Instant after);
}
