package com.campus.visitor_system.entity;

import jakarta.persistence.*;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;

/** 站内消息：预约被确认、审批结果、到校提醒、离校提醒都写这里 */
@Data
@NoArgsConstructor
@Entity
@Table(name = "notifications")
public class Notification {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    /** 接收人账号 */
    @Column(nullable = false, length = 50)
    private String receiver;

    @Column(length = 100)
    private String title;

    @Column(length = 500)
    private String content;

    /** 业务类型，客户端据此决定点击后跳哪里 */
    @Column(length = 32)
    private String type;

    @Column(name = "is_read", nullable = false)
    private Boolean read = false;

    @Column(name = "created_at")
    private LocalDateTime createdAt = LocalDateTime.now();
}
