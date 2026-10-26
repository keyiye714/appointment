package com.campus.visitor_system.repository;

import com.campus.visitor_system.entity.ExceptionTicket;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface ExceptionTicketRepository extends JpaRepository<ExceptionTicket, Long> {

    List<ExceptionTicket> findAllByOrderByCreatedAtDesc();

    List<ExceptionTicket> findByStatusOrderByCreatedAtDesc(String status);
}
