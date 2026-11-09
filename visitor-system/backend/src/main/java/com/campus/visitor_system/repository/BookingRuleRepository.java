package com.campus.visitor_system.repository;

import com.campus.visitor_system.entity.BookingRule;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

/** 预约时间设置。全局只有一行配置，取 id 最小的那条即可 */
public interface BookingRuleRepository extends JpaRepository<BookingRule, Long> {
    Optional<BookingRule> findFirstByOrderByIdAsc();
}
