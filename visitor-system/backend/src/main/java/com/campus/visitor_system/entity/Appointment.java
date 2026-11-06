package com.campus.visitor_system.entity;

import jakarta.persistence.*;
import com.fasterxml.jackson.annotation.JsonFormat;
import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;

@Entity
@Table(name = "appointments")
@JsonIgnoreProperties(ignoreUnknown = true)
public class Appointment {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    private String visitorName;
    private String visitorPhone;
    private String visitorIdCard;
    private String hostName;
    private String hostPhone;
    private String dormBuilding;
    private String dormRoom;
    private String visitReason;
    
    // 【新增字段】：登录账号，用于区分不同用户的预约
    private String username;

    /** 受访人账号。预约按这个字段精确投递，不再靠楼栋房号字符串匹配 */
    @Column(name = "host_username")
    private String hostUsername;

    /** 访问区域 id，指向 areas 表。由访客自选，与受访人住处无关 */
    @Column(name = "area_id")
    private Long areaId;

    /** 区域名称。不入库，返回列表/详情时由控制器按 areaId 反查填充 */
    @Transient
    private String areaName;

    /** 实际进校/离校时间。存 access_records 表，详情接口按 appointmentId 反查填充 */
    @Transient
    @JsonFormat(pattern = "yyyy-MM-dd HH:mm")
    private LocalDateTime enterTime;

    @Transient
    @JsonFormat(pattern = "yyyy-MM-dd HH:mm")
    private LocalDateTime exitTime;

    /** 动态凭证密钥，审批通过时生成，客户端据此算每 5 分钟变化的短码 */
    @Column(length = 64)
    private String secret;

    /** 拒绝理由 */
    @Column(name = "reject_reason", length = 200)
    private String rejectReason;

    @JsonFormat(pattern = "yyyy-MM-dd")
    private LocalDate visitDate = LocalDate.now(); 

    @JsonFormat(pattern = "HH:mm")
    private LocalTime visitTimeStart = LocalTime.of(9, 0); 

    @JsonFormat(pattern = "HH:mm")
    private LocalTime visitTimeEnd = LocalTime.of(17, 0); 

    private String status = "PENDING";

    /** 受访人催办是否已发过，避免每小时重复通知 */
    @Column(name = "host_reminded")
    private Boolean hostReminded = false;

    /**
     * 访客自己把这条记录从列表里删掉了。
     * 不物理删——进出记录、异常工单还按 appointment_id 关联着，删了就成了孤儿数据。
     */
    @Column(name = "hidden")
    private Boolean hidden = false;

    @Column(name = "pass_code", length = 50)
    private String passCode;

    /**
     * 提交时间。用来判断「受访人 24 小时未确认」和「距来访不足 2 小时仍未确认」这两条异常分支。
     * 加这个字段之前的老数据是 NULL，定时任务会跳过它们。
     */
    @Column(name = "created_at")
    private LocalDateTime createdAt = LocalDateTime.now();

    public Appointment() {}

    // Getter 和 Setter
    public Long getId() { return id; }
    public void setId(Long id) { this.id = id; }

    public String getVisitorName() { return visitorName; }
    public void setVisitorName(String visitorName) { this.visitorName = visitorName; }

    public String getVisitorPhone() { return visitorPhone; }
    public void setVisitorPhone(String visitorPhone) { this.visitorPhone = visitorPhone; }

    public String getVisitorIdCard() { return visitorIdCard; }
    public void setVisitorIdCard(String visitorIdCard) { this.visitorIdCard = visitorIdCard; }

    public String getHostName() { return hostName; }
    public void setHostName(String hostName) { this.hostName = hostName; }

    public String getHostPhone() { return hostPhone; }
    public void setHostPhone(String hostPhone) { this.hostPhone = hostPhone; }

    public String getDormBuilding() { return dormBuilding; }
    public void setDormBuilding(String dormBuilding) { this.dormBuilding = dormBuilding; }

    public String getDormRoom() { return dormRoom; }
    public void setDormRoom(String dormRoom) { this.dormRoom = dormRoom; }

    public String getVisitReason() { return visitReason; }
    public void setVisitReason(String visitReason) { this.visitReason = visitReason; }

    // 【新增】：username 的 Getter 和 Setter
    public String getUsername() { return username; }
    public void setUsername(String username) { this.username = username; }

    public LocalDate getVisitDate() { return visitDate; }
    public void setVisitDate(LocalDate visitDate) { 
        if(visitDate != null) this.visitDate = visitDate; 
    }

    public LocalTime getVisitTimeStart() { return visitTimeStart; }
    public void setVisitTimeStart(LocalTime visitTimeStart) { this.visitTimeStart = visitTimeStart; }

    public LocalTime getVisitTimeEnd() { return visitTimeEnd; }
    public void setVisitTimeEnd(LocalTime visitTimeEnd) { this.visitTimeEnd = visitTimeEnd; }

    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }

    public Boolean getHostReminded() { return hostReminded; }
    public void setHostReminded(Boolean hostReminded) { this.hostReminded = hostReminded; }

    public Boolean getHidden() { return hidden; }
    public void setHidden(Boolean hidden) { this.hidden = hidden; }

    public String getPassCode() { return passCode; }
    public void setPassCode(String passCode) { this.passCode = passCode; }

    public String getHostUsername() { return hostUsername; }
    public void setHostUsername(String hostUsername) { this.hostUsername = hostUsername; }

    public Long getAreaId() { return areaId; }
    public void setAreaId(Long areaId) { this.areaId = areaId; }

    public String getAreaName() { return areaName; }
    public void setAreaName(String areaName) { this.areaName = areaName; }

    public LocalDateTime getEnterTime() { return enterTime; }
    public void setEnterTime(LocalDateTime enterTime) { this.enterTime = enterTime; }
    public LocalDateTime getExitTime() { return exitTime; }
    public void setExitTime(LocalDateTime exitTime) { this.exitTime = exitTime; }

    public String getSecret() { return secret; }
    public void setSecret(String secret) { this.secret = secret; }

    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }

    public String getRejectReason() { return rejectReason; }
    public void setRejectReason(String rejectReason) { this.rejectReason = rejectReason; }
}