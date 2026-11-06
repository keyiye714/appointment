package com.campus.visitor_system.schedule;

import com.campus.visitor_system.entity.AccessRecord;
import com.campus.visitor_system.entity.Appointment;
import com.campus.visitor_system.entity.ExceptionTicket;
import com.campus.visitor_system.entity.Notification;
import com.campus.visitor_system.repository.AccessRecordRepository;
import com.campus.visitor_system.repository.AppointmentRepository;
import com.campus.visitor_system.repository.ExceptionTicketRepository;
import com.campus.visitor_system.repository.NotificationRepository;
import com.campus.visitor_system.util.AdminNotifier;
import com.campus.visitor_system.util.OpLogger;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;

/**
 * 离校时间管控。学校规定 18:00 闭校，17:30 提醒，到点还没走就按异常处理。
 * 方法抽成 public 是为了让管理员能在后台手动触发——不然演示得等到下午五点半。
 */
@Component
public class ScheduleTasks {

    @Autowired private AccessRecordRepository accessRecordRepository;
    @Autowired private AppointmentRepository appointmentRepository;
    @Autowired private ExceptionTicketRepository exceptionTicketRepository;
    @Autowired private NotificationRepository notificationRepository;
    @Autowired private AdminNotifier adminNotifier;
    @Autowired private OpLogger opLogger;

    // 闭校相关的两个定时任务先停用（演示期不做 17:30/18:00 的时间管控）。
    // 方法本身保留，管理员仍可在「系统工具」里手动触发。
    // /** 17:30 提醒仍在校内的访客尽快离校 */
    // @Scheduled(cron = "0 30 17 * * ?")
    public void remindBeforeClosing() {
        remind();
    }

    // /** 18:00 闭校，还没离校记录的立刻判为异常 */
    // @Scheduled(cron = "0 0 18 * * ?")
    public void markOverdue() {
        overdue();
    }

    /** 每小时扫一遍：该催办的催办、该作废的作废、该记未到访的记未到访 */
    @Scheduled(cron = "0 0 * * * ?")
    public void sweepAppointments() {
        remindUnconfirmed();
        voidStale();
        markNoShow();
    }

    /** 给所有还在校内的访客发离校提醒，返回提醒了几个人 */
    public int remind() {
        List<AccessRecord> inside = accessRecordRepository.findByStatus("INSIDE");
        for (AccessRecord record : inside) {
            Appointment app = appointmentRepository.findById(record.getAppointmentId()).orElse(null);
            if (app == null) {
                continue;
            }
            notify(app.getUsername(), "请及时离校", "距闭校不足 30 分钟，请及时离校", "REMIND");
        }
        return inside.size();
    }

    /** 把 18:00 仍在校内的访客标为超时异常，通知门卫与受访人 */
    public int overdue() {
        int count = 0;
        for (AccessRecord record : accessRecordRepository.findByStatus("INSIDE")) {
            Appointment app = appointmentRepository.findById(record.getAppointmentId()).orElse(null);
            if (app == null) {
                continue;
            }

            record.setStatus("OVERDUE");
            accessRecordRepository.save(record);

            // 预约状态同步成 OVERDUE，否则门卫端还显示「在校内」，
            // 超时的人还能再扫进校码被覆盖成 INSIDE
            app.setStatus("OVERDUE");
            appointmentRepository.save(app);

            ExceptionTicket ticket = new ExceptionTicket();
            ticket.setType("OVERDUE");
            ticket.setAppointmentId(app.getId());
            ticket.setReporter("SYSTEM");
            ticket.setDescription("访客 " + app.getVisitorName() + " 至 18:00 仍未离校，进校时间 "
                    + record.getEnterTime());
            exceptionTicketRepository.save(ticket);

            notify(app.getHostUsername(), "您的访客超时未离校",
                    app.getVisitorName() + " 至闭校时间仍未离校，请协助联系", "EXCEPTION");
            notify(app.getUsername(), "您已超时未离校", "闭校时间已到，请立即离校", "EXCEPTION");
            adminNotifier.notifyAdmins("有访客超时未离校",
                    "访客 " + app.getVisitorName() + " 至 18:00 仍未离校，受访人 "
                            + app.getHostName() + "，已生成异常工单", "EXCEPTION");
            count++;
        }
        return count;
    }

    private void notify(String receiver, String title, String content, String type) {
        if (receiver == null) {
            return;
        }
        Notification n = new Notification();
        n.setReceiver(receiver);
        n.setTitle(title);
        n.setContent(content);
        n.setType(type);
        n.setCreatedAt(LocalDateTime.now());
        notificationRepository.save(n);
    }

    // ==================== 预约单的异常分支（规格第 4 节） ====================

    /**
     * 受访人 2 小时没确认 → 催办一次（规格 5.2）。
     * 靠 hostReminded 标记去重，不再用时间窗，避免每小时轰炸。
     */
    public int remindUnconfirmed() {
        LocalDateTime now = LocalDateTime.now();
        int count = 0;
        for (Appointment app : appointmentRepository.findByStatus("PENDING_HOST")) {
            if (app.getCreatedAt() == null || Boolean.TRUE.equals(app.getHostReminded())) {
                continue;
            }
            long hours = java.time.Duration.between(app.getCreatedAt(), now).toHours();
            if (hours < 2) {
                continue;
            }
            notify(app.getHostUsername(), "有访客申请还没确认",
                    app.getVisitorName() + " 的来访申请已投递超过 2 小时，请尽快确认或拒绝", "REMIND");
            app.setHostReminded(true);
            appointmentRepository.save(app);
            count++;
        }
        return count;
    }

    /**
     * 待确认的预约该作废的作废（规格 5.2）：
     * 1) 提交超过 24 小时仍未确认；
     * 2) 距来访开始不足 1 小时。
     */
    public int voidStale() {
        LocalDateTime now = LocalDateTime.now();
        int count = 0;
        for (Appointment app : appointmentRepository.findAll()) {
            if (!"PENDING_HOST".equals(app.getStatus()) && !"PENDING_ADMIN".equals(app.getStatus())) {
                continue;
            }
            String reason = null;
            if (app.getCreatedAt() != null
                    && java.time.Duration.between(app.getCreatedAt(), now).toHours() >= 24) {
                reason = "超过 24 小时未完成确认，系统自动作废";
            }
            if (app.getVisitDate() != null && app.getVisitTimeStart() != null) {
                LocalDateTime visitStart = LocalDateTime.of(app.getVisitDate(), app.getVisitTimeStart());
                if (!visitStart.isAfter(now.plusHours(1))) {
                    reason = "距来访不足 1 小时仍未完成确认，系统自动作废";
                }
            }
            if (reason == null) {
                continue;
            }

            app.setStatus("EXPIRED");
            app.setRejectReason(reason);
            appointmentRepository.save(app);

            notify(app.getUsername(), "预约已自动作废", "您 " + app.getVisitDate() + " "
                    + app.getVisitTimeStart() + " 的来访申请已自动作废：" + reason, "APPOINTMENT");
            notify(app.getHostUsername(), "有条申请已自动作废",
                    app.getVisitorName() + " 的来访申请已自动作废：" + reason, "APPOINTMENT");
            adminNotifier.notifyAdmins("有预约超时未确认已作废",
                    app.getVisitorName() + " 于 " + app.getVisitDate() + " 的申请自动作废", "APPOINTMENT");
            opLogger.log("AUTO_EXPIRE", app.getId(), "SYSTEM",
                    "预约超时未确认自动作废：" + app.getVisitorName() + " " + app.getVisitDate());
            count++;
        }
        return count;
    }

    /**
     * 时段结束仍未进校 → 标记未到访。
     * 已通过的预约才判——还在待确认的那些交给 voidStale()。
     */
    public int markNoShow() {
        LocalDateTime now = LocalDateTime.now();
        int count = 0;
        for (Appointment app : appointmentRepository.findByStatus("APPROVED")) {
            if (app.getVisitDate() == null || app.getVisitTimeEnd() == null) {
                continue;
            }
            // 当天不判未到访：晚到的访客当天仍应能出示通行码，
            // 第二天才收尾，否则 17:00 一过码就没了，人还在校门口
            if (!app.getVisitDate().isBefore(LocalDate.now())) {
                continue;
            }
            if (LocalDateTime.of(app.getVisitDate(), app.getVisitTimeEnd()).isAfter(now)) {
                continue;
            }

            app.setStatus("NO_SHOW");
            appointmentRepository.save(app);

            notify(app.getHostUsername(), "您的访客未到访",
                    app.getVisitorName() + " 在约定时段内没有进校，已记为未到访", "APPOINTMENT");
            opLogger.log("NO_SHOW", app.getId(), "SYSTEM",
                    "标记未到访：" + app.getVisitorName() + " " + app.getVisitDate()
                            + " " + app.getVisitTimeStart() + "-" + app.getVisitTimeEnd());
            count++;
        }
        return count;
    }
}
