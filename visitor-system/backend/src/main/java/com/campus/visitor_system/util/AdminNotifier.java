package com.campus.visitor_system.util;

import com.campus.visitor_system.entity.Notification;
import com.campus.visitor_system.entity.User;
import com.campus.visitor_system.repository.NotificationRepository;
import com.campus.visitor_system.repository.UserRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

/**
 * 给所有管理员发站内消息。
 * 原来 9 处 notify() 全是发给访客和受访人的，管理员的消息页签永远是空的，
 * 只能靠工作台首页那几个数字猜有没有事要办。待审批、异常工单、超时未离校
 * 这三类走这里。按角色查而不是写死 "admin"，管理员不止一个也收得到。
 */
@Component
public class AdminNotifier {

    @Autowired private UserRepository userRepository;
    @Autowired private NotificationRepository notificationRepository;
    @Autowired private NotificationHub notificationHub;

    public void notifyAdmins(String title, String content, String type) {
        for (User admin : userRepository.findByRole("ADMIN")) {
            Notification n = new Notification();
            n.setReceiver(admin.getUsername());
            n.setTitle(title);
            n.setContent(content);
            n.setType(type);
            notificationRepository.save(n);
            notificationHub.wake(admin.getUsername());
        }
    }
}
