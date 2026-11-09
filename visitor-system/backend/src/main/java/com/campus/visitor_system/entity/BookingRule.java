package com.campus.visitor_system.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.LocalDateTime;

/**
 * 预约时间设置（全局单行）。管理员可配置哪些日子不能预约——
 * 比如「周六不能约」就填 closedWeekdays=6，「考试周闭校」就把具体日期加进 closedDates。
 * 访客提交预约时后端按这份配置拦截。
 */
@Entity
@Table(name = "booking_rules")
public class BookingRule {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    /** 禁约的星期，逗号分隔的 1~7（1=周一 … 7=周日），空串表示不限制 */
    @Column(length = 20)
    private String closedWeekdays = "";

    /** 禁约的具体日期，逗号分隔的 yyyy-MM-dd，空串表示不限制 */
    @Column(length = 500)
    private String closedDates = "";

    @Column(length = 50)
    private String updatedBy;

    @Column(name = "updated_at")
    private LocalDateTime updatedAt = LocalDateTime.now();

    public Long getId() { return id; }
    public void setId(Long id) { this.id = id; }

    public String getClosedWeekdays() { return closedWeekdays; }
    public void setClosedWeekdays(String closedWeekdays) { this.closedWeekdays = closedWeekdays; }

    public String getClosedDates() { return closedDates; }
    public void setClosedDates(String closedDates) { this.closedDates = closedDates; }

    public String getUpdatedBy() { return updatedBy; }
    public void setUpdatedBy(String updatedBy) { this.updatedBy = updatedBy; }

    public LocalDateTime getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(LocalDateTime updatedAt) { this.updatedAt = updatedAt; }
}
