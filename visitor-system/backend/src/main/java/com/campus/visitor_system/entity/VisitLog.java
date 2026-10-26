package com.campus.visitor_system.entity;

import jakarta.persistence.*;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;

/**
 * 操作日志。需求规格说明书第 6 节要求「ADMIN 操作全部记入日志」。
 * 注意跟 access_records 不是一回事：那个记的是访客进出，这个记的是谁在系统里干了什么。
 * 表名沿用旧的 visit_log（原来那套访客进出日志的语义已经被 access_records 取代，是死代码）。
 */
@Data
@NoArgsConstructor
@Entity
@Table(name = "visit_log")
public class VisitLog {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    /** 操作类型：APPROVE / REJECT / TICKET_HANDLE / AREA_ADD / ROSTER_ADD / USER_CREATE / BLACKLIST_ADD / SCHEDULE … */
    @Column(length = 32)
    private String operation;

    /** 关联的预约单，跟预约无关的操作留空 */
    @Column(name = "appointment_id")
    private Long appointmentId;

    /** 谁干的。定时任务自动触发的写 SYSTEM */
    @Column(length = 50)
    private String operator;

    @Column(length = 300)
    private String detail;

    @Column(name = "log_time")
    private LocalDateTime logTime = LocalDateTime.now();
}
