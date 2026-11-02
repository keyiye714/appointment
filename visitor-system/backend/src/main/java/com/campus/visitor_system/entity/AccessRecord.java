package com.campus.visitor_system.entity;

import jakarta.persistence.*;
import lombok.Data;
import lombok.NoArgsConstructor;
import com.fasterxml.jackson.annotation.JsonFormat;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;

/** 通行记录：一次预约的进校与离校核销 */
@Data
@NoArgsConstructor
@Entity
@Table(name = "access_records")
public class AccessRecord {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    /** 一次预约只有一条进出记录，唯一约束兜住并发核销 */
    @Column(name = "appointment_id", nullable = false, unique = true)
    private Long appointmentId;

    @Column(name = "enter_time")
    private LocalDateTime enterTime;

    @Column(name = "exit_time")
    private LocalDateTime exitTime;

    /** INSIDE 在校内 / EXITED 已离校 / OVERDUE 超时未离校 */
    @Column(nullable = false, length = 16)
    private String status = "INSIDE";

    /** 从哪个门岗进出 */
    @Column(name = "gate_name", length = 50)
    private String gateName;

    /** 哪位门卫核销的 */
    @Column(name = "operator_name", length = 50)
    private String operatorName;

    // ---------- 以下字段不入库，查询时按 appointmentId 关联预约单填充 ----------
    // 只存 appointmentId 的话，记录列表里只能显示「预约 #18」，看不出是谁。

    @Transient
    private String visitorName;

    @Transient
    private String visitorPhone;

    @Transient
    private String hostName;

    @Transient
    private String areaName;

    @Transient
    private LocalDate visitDate;

    @Transient
    @JsonFormat(pattern = "HH:mm")
    private LocalTime visitTimeStart;

    @Transient
    @JsonFormat(pattern = "HH:mm")
    private LocalTime visitTimeEnd;

    /** 预约单当前状态，核销时用来判断能不能重复进出 */
    @Transient
    private String appointmentStatus;
}
