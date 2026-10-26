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

    /** 17:30 提醒仍在校内的访客尽快离校 */
    @Scheduled(cron = "0 30 17 * * ?")
    public void remindBeforeClosing() {
        remind();
    }

    /** 18:00 闭校，还没离校记录的立刻判为异常 */
    @Scheduled(cron = "0 0 18 * * ?")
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
     * 受访人 24 小时没确认 → 催办一次。
     * 只在 24~48 小时这个窗口里催，不然每小时跑一次会把受访人轰炸死。
     * ponytail: 靠时间窗去重，没加「已催办」标记位。真要做精确的"只催一次"，
     * 得在 appointments 上加 reminded 字段。
     */
    public int remindUnconfirmed() {
        LocalDateTime now = LocalDateTime.now();
        int count = 0;
        for (Appointment app : appointmentRepository.findByStatus("PENDING_HOST")) {
            if (app.getCreatedAt() == null) {
                continue;
            }
            long hours = java.time.Duration.between(app.getCreatedAt(), now).toHours();
            if (hours < 24 || hours >= 48) {
                continue;
            }
            notify(app.getHostUsername(), "有访客申请还没确认",
                    app.getVisitorName() + " 的来访申请已投递超过 24 小时，请尽快确认或拒绝", "REMIND");
            count++;
        }
        return count;
    }

    /**
     * 距来访不足 2 小时还没确认 → 自动作废。
     * 不管卡在受访人那一步还是管理员那一步，都作废：再批也来不及了。
     */
    public int voidStale() {
        LocalDateTime now = LocalDateTime.now();
        int count = 0;
        for (Appointment app : appointmentRepository.findAll()) {
            if (!"PENDING_HOST".equals(app.getStatus()) && !"PENDING_ADMIN".equals(app.getStatus())) {
                continue;
            }
            if (app.getVisitDate() == null || app.getVisitTimeStart() == null) {
                continue;
            }
            LocalDateTime visitStart = LocalDateTime.of(app.getVisitDate(), app.getVisitTimeStart());
            if (visitStart.isAfter(now.plusHours(2))) {
                continue;
            }

            app.setStatus("EXPIRED");
            app.setRejectReason("距来访不足 2 小时仍未完成确认，系统自动作废");
            appointmentRepository.save(app);

            notify(app.getUsername(), "预约已自动作废",
                    "您 " + app.getVisitDate() + " " + app.getVisitTimeStart()
                            + " 的来访申请因未在来访前 2 小时完成确认，已自动作废", "APPOINTMENT");
            notify(app.getHostUsername(), "有条申请已自动作废",
                    app.getVisitorName() + " 的来访申请因超时未确认已作废", "APPOINTMENT");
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
