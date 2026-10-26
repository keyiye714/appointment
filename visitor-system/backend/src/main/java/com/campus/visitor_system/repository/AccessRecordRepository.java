package com.campus.visitor_system.repository;

import com.campus.visitor_system.entity.AccessRecord;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface AccessRecordRepository extends JpaRepository<AccessRecord, Long> {

    Optional<AccessRecord> findByAppointmentId(Long appointmentId);

    /** 门卫概览用：当前还在校内的、以及超时未离校的 */
    List<AccessRecord> findByStatus(String status);
}
