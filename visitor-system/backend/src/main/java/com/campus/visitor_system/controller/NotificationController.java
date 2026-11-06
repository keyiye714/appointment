package com.campus.visitor_system.controller;

import com.campus.visitor_system.config.RequireRole;
import com.campus.visitor_system.entity.Notification;
import com.campus.visitor_system.entity.User;
import com.campus.visitor_system.repository.NotificationRepository;
import com.campus.visitor_system.util.NotificationHub;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.context.request.async.DeferredResult;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** 站内消息：预约进展、访客到校、离校提醒 */
@RestController
@RequestMapping("/api/notifications")
public class NotificationController {

    @Autowired
    private NotificationRepository notificationRepository;

    @Autowired
    private NotificationHub notificationHub;

    @GetMapping
    @RequireRole({})
    public List<Notification> myNotifications(HttpServletRequest request) {
        return notificationRepository.findByReceiverOrderByCreatedAtDesc(
                ((User) request.getAttribute("currentUser")).getUsername());
    }

    /**
     * 长轮询：挂着最多 30 秒，期间有新消息就立刻返回（内容是空数组，只当信号），
     * 客户端收到后自己再拉一次 {@link #myNotifications}。
     */
    @GetMapping("/wait")
    @RequireRole({})
    public DeferredResult<List<Object>> wait(HttpServletRequest request) {
        return notificationHub.register(((User) request.getAttribute("currentUser")).getUsername());
    }

    @PostMapping("/read/{id}")
    @RequireRole({})
    public Map<String, Object> markRead(@PathVariable Long id, HttpServletRequest request) {
        return setRead(id, true, request);
    }

    @PostMapping("/unread/{id}")
    @RequireRole({})
    public Map<String, Object> markUnread(@PathVariable Long id, HttpServletRequest request) {
        return setRead(id, false, request);
    }

    private Map<String, Object> setRead(Long id, boolean read, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        Notification n = notificationRepository.findById(id).orElse(null);
        if (n == null || !n.getReceiver().equals(((User) request.getAttribute("currentUser")).getUsername())) {
            response.put("status", "fail");
            response.put("message", "消息不存在");
            return response;
        }
        n.setRead(read);
        notificationRepository.save(n);
        response.put("status", "success");
        response.put("message", read ? "已标记为已读" : "已标记为未读");
        return response;
    }
}
