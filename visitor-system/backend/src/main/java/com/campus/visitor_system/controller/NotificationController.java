package com.campus.visitor_system.controller;

import com.campus.visitor_system.config.RequireRole;
import com.campus.visitor_system.entity.Notification;
import com.campus.visitor_system.entity.User;
import com.campus.visitor_system.repository.NotificationRepository;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.*;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** 站内消息：预约进展、访客到校、离校提醒 */
@RestController
@RequestMapping("/api/notifications")
public class NotificationController {

    @Autowired
    private NotificationRepository notificationRepository;

    @GetMapping
    @RequireRole({})
    public List<Notification> myNotifications(HttpServletRequest request) {
        return notificationRepository.findByReceiverOrderByCreatedAtDesc(
                ((User) request.getAttribute("currentUser")).getUsername());
    }

    @PostMapping("/read/{id}")
    @RequireRole({})
    public Map<String, Object> markRead(@PathVariable Long id, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        Notification n = notificationRepository.findById(id).orElse(null);
        if (n == null || !n.getReceiver().equals(((User) request.getAttribute("currentUser")).getUsername())) {
            response.put("status", "fail");
            response.put("message", "消息不存在");
            return response;
        }
        n.setRead(true);
        notificationRepository.save(n);
        response.put("status", "success");
        return response;
    }
}
