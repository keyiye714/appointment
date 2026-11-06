package com.campus.visitor_system.repository;

import com.campus.visitor_system.entity.Notification;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface NotificationRepository extends JpaRepository<Notification, Long> {

    List<Notification> findByReceiverOrderByCreatedAtDesc(String receiver);

    /** 定时提醒去重用：同一个人同一条提醒只发一次 */
    boolean existsByReceiverAndRefKey(String receiver, String refKey);
}
