package com.campus.visitor_system.entity;

import jakarta.persistence.*;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;

/** 校园公告：管理员发布，所有登录用户在首页看到（例如"本周五闭校，暂停访客"） */
@Data
@NoArgsConstructor
@Entity
@Table(name = "announcements")
public class Announcement {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, length = 100)
    private String title;

    @Column(length = 1000)
    private String content;

    /** 发布人账号名 */
    @Column(length = 50)
    private String author;

    /** 配图（可选），指向 announcement_images.id，详情页展示 */
    @Column(name = "image_id")
    private Long imageId;

    @Column(name = "created_at")
    private LocalDateTime createdAt = LocalDateTime.now();
}
