package com.campus.visitor_system.schedule;

import com.campus.visitor_system.entity.Appointment;
import com.campus.visitor_system.entity.Area;
import com.campus.visitor_system.entity.Notification;
import com.campus.visitor_system.entity.User;
import com.campus.visitor_system.repository.AppointmentRepository;
import com.campus.visitor_system.repository.AreaRepository;
import com.campus.visitor_system.repository.NotificationRepository;
import com.campus.visitor_system.repository.UserRepository;
import com.campus.visitor_system.util.NotificationHub;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.time.LocalDate;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.List;

/**
 * 到访提醒。两个时点各提醒一次，都写进 notifications，客户端收到 REMINDER 就弹窗：
 * - 当天 08:00 之后：给访客和受访人发「今日行程」，出门前就知道几点去哪儿
 * - 到访前 30 分钟：给访客、受访人、门卫、管理员发「马上有访客到校」
 * 去重靠 refKey（预约 id + 时点），重启、重复执行都不会重复弹。
 */
@Component
public class ReminderTasks {

    private static final DateTimeFormatter HM = DateTimeFormatter.ofPattern("HH:mm");
    /** 提前多久提醒到访 */
    private static final int AHEAD_MINUTES = 30;

    @Autowired private AppointmentRepository appointmentRepository;
    @Autowired private AreaRepository areaRepository;
    @Autowired private NotificationRepository notificationRepository;
    @Autowired private UserRepository userRepository;
    @Autowired private NotificationHub notificationHub;

    @Scheduled(cron = "0 * * * * ?")
    public void tick() {
        sendDaily();
        sendSoon();
    }

    /** 当天行程：早上起来看一眼今天有没有约。四个角色都收，门卫和管理员发汇总免得刷屏 */
    private void sendDaily() {
        LocalDate today = LocalDate.now();
        LocalTime now = LocalTime.now();
        if (now.isBefore(LocalTime.of(8, 0))) {
            return;
        }
        List<Appointment> todays = new java.util.ArrayList<>();
        for (Appointment app : appointmentRepository.findByStatus("APPROVED")) {
            if (!today.equals(app.getVisitDate())) {
                continue;
            }
            todays.add(app);
            String span = span(app);
            String place = areaName(app);
            push(app.getUsername(), "今日行程提醒",
                    "您今天 " + span + " 将访问" + place + "，受访人 " + app.getHostName()
                            + "。到校后请在「我的预约」里出示通行码", "REMINDER:" + app.getId() + ":DAY");
            push(app.getHostUsername(), "今天有访客",
                    "访客 " + app.getVisitorName() + " 今天 " + span + " 到访" + place
                            + "，事由：" + (app.getVisitReason() == null ? "未填写" : app.getVisitReason()),
                    "REMINDER:" + app.getId() + ":DAY");
        }
        if (todays.isEmpty()) {
            return;
        }
        // 门卫/管理员一天可能几十条，按天发一条汇总
        todays.sort(java.util.Comparator.comparing(Appointment::getVisitTimeStart,
                java.util.Comparator.nullsLast(java.util.Comparator.naturalOrder())));
        StringBuilder sb = new StringBuilder();
        for (Appointment a : todays) {
            if (sb.length() > 0) {
                sb.append("；");
            }
            sb.append(span(a)).append(" ").append(a.getVisitorName())
                    .append(" → ").append(a.getHostName());
        }
        String dayKey = "REMINDER:DAY:" + today;
        notifyRole("GUARD", "今日来访安排（" + todays.size() + " 人）", sb.toString(), dayKey);
        notifyRole("ADMIN", "今日来访安排（" + todays.size() + " 人）", sb.toString(), dayKey);
    }

    /** 到访前 30 分钟：门卫这边也要有数，提前把人放好 */
    private void sendSoon() {
        LocalDate today = LocalDate.now();
        LocalTime now = LocalTime.now();
        LocalTime soon = now.plusMinutes(AHEAD_MINUTES);
        for (Appointment app : appointmentRepository.findByStatus("APPROVED")) {
            if (!today.equals(app.getVisitDate()) || app.getVisitTimeStart() == null) {
                continue;
            }
            LocalTime start = app.getVisitTimeStart();
            // 只提醒「还没到点」的，已经过了开始时间就别吵了
            if (!start.isAfter(now) || start.isAfter(soon)) {
                continue;
            }
            String when = start.format(HM);
            String place = areaName(app);
            push(app.getUsername(), "您预约的到访时间快到了",
                    "今天 " + when + " 到访" + place + "，受访人 " + app.getHostName()
                            + "，请提前准备好通行码", "REMINDER:" + app.getId() + ":SOON");
            push(app.getHostUsername(), when + " 有访客到访",
                    "访客 " + app.getVisitorName() + " 将在 " + when + " 到访" + place,
                    "REMINDER:" + app.getId() + ":SOON");
            notifyRole("GUARD", "30 分钟后有访客到校",
                    app.getVisitorName() + " → " + app.getHostName() + "（" + place + "），"
                            + when + " 到访", "REMINDER:" + app.getId() + ":SOON");
            notifyRole("ADMIN", "30 分钟后有访客到校",
                    app.getVisitorName() + " → " + app.getHostName() + "（" + place + "），"
                            + when + " 到访", "REMINDER:" + app.getId() + ":SOON");
        }
    }

    private void notifyRole(String role, String title, String content, String refKey) {
        List<User> users = userRepository.findByRole(role);
        for (User u : users) {
            push(u.getUsername(), title, content, refKey);
        }
    }

    private void push(String receiver, String title, String content, String refKey) {
        if (receiver == null || receiver.trim().isEmpty()) {
            return;
        }
        if (notificationRepository.existsByReceiverAndRefKey(receiver, refKey)) {
            return;
        }
        Notification n = new Notification();
        n.setReceiver(receiver);
        n.setTitle(title);
        n.setContent(content);
        n.setType("REMINDER");
        n.setRefKey(refKey);
        notificationRepository.save(n);
        notificationHub.wake(receiver);
    }

    private String span(Appointment app) {
        String start = app.getVisitTimeStart() == null ? "" : app.getVisitTimeStart().format(HM);
        String end = app.getVisitTimeEnd() == null ? "" : app.getVisitTimeEnd().format(HM);
        return start + " - " + end;
    }

    private String areaName(Appointment app) {
        if (app.getAreaId() == null) {
            return "校园";
        }
        return areaRepository.findById(app.getAreaId()).map(Area::getName).orElse("校园");
    }
}
