package com.campus.visitor_system.entity;

import jakarta.persistence.*;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * 公告配图。直接存库（LONGBLOB），不落磁盘——
 * 这个规模没必要再搞一套文件目录和静态资源映射。
 */
@Data
@NoArgsConstructor
@Entity
@Table(name = "announcement_images")
public class AnnouncementImage {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "content_type", length = 50)
    private String contentType;

    @Lob
    @Column(columnDefinition = "LONGBLOB")
    private byte[] data;
}
