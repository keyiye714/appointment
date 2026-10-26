package com.campus.visitor_system.repository;

import com.campus.visitor_system.entity.VisitLog;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface VisitLogRepository extends JpaRepository<VisitLog, Long> {

    List<VisitLog> findAllByOrderByLogTimeDesc();

    List<VisitLog> findByOperationOrderByLogTimeDesc(String operation);
}
