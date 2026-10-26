package com.campus.visitor_system.entity;

import jakarta.persistence.*;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;

/** 通行记录：一次预约的进校与离校核销 */
@Data
@NoArgsConstructor
@Entity
@Table(name = "access_records")
public class AccessRecord {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "appointment_id", nullable = false)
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
}
