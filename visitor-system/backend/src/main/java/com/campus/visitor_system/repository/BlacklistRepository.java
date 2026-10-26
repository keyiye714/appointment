package com.campus.visitor_system.repository;

import com.campus.visitor_system.entity.Blacklist;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;

@Repository
public interface BlacklistRepository extends JpaRepository<Blacklist, Long> {

    Optional<Blacklist> findByIdCard(String idCard);

    Optional<Blacklist> findByPhone(String phone);
}
