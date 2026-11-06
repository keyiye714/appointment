package com.campus.visitor_system.entity;

import jakarta.persistence.*;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;

/** 异常工单：受访人拒绝、门卫拦截、超时未离校都汇总到这里由管理员处置 */
@Data
@NoArgsConstructor
@Entity
@Table(name = "exception_tickets")
public class ExceptionTicket {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    /** HOST_REJECT 受访人拒绝 / GATE_DENIED 门卫拦截 / OVERDUE 超时未离校 */
    @Column(nullable = false, length = 32)
    private String type;

    @Column(name = "appointment_id")
    private Long appointmentId;

    /** 上报人账号 */
    @Column(length = 50)
    private String reporter;

    @Column(length = 500)
    private String description;

    /** PENDING 待处理 / RESOLVED 已处理 */
    @Column(nullable = false, length = 16)
    private String status = "PENDING";

    @Column(length = 50)
    private String handler;

    @Column(name = "handle_note", length = 500)
    private String handleNote;

    @Column(name = "created_at")
    private LocalDateTime createdAt = LocalDateTime.now();

    @Column(name = "handled_at")
    private LocalDateTime handledAt;

    /**
     * 上报时门卫手里那个 6 位通行码。不落库，只用来反查是哪条预约，
     * 查到了就把 appointmentId 填上，管理员处理时能直接跳预约详情。
     */
    @Transient
    private String code;

    public String getCode() { return code; }
    public void setCode(String code) { this.code = code; }
}
