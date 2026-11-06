package com.campus.visitor_system.controller;

import com.campus.visitor_system.config.RequireRole;
import com.campus.visitor_system.entity.Appointment;
import com.campus.visitor_system.entity.Blacklist;
import com.campus.visitor_system.entity.ExceptionTicket;
import com.campus.visitor_system.entity.Notification;
import com.campus.visitor_system.entity.User;
import com.campus.visitor_system.repository.AppointmentRepository;
import com.campus.visitor_system.repository.BlacklistRepository;
import com.campus.visitor_system.repository.ExceptionTicketRepository;
import com.campus.visitor_system.repository.NotificationRepository;
import com.campus.visitor_system.schedule.ScheduleTasks;
import com.campus.visitor_system.util.NotificationHub;
import com.campus.visitor_system.util.OpLogger;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/** 管理员的异常工单处置，以及定时任务的手动触发（答辩演示用） */
@RestController
@RequestMapping("/api/admin")
public class AdminController {

    @Autowired private ExceptionTicketRepository exceptionTicketRepository;
    @Autowired private AppointmentRepository appointmentRepository;
    @Autowired private BlacklistRepository blacklistRepository;
    @Autowired private NotificationRepository notificationRepository;
    @Autowired private NotificationHub notificationHub;
    @Autowired private ScheduleTasks scheduleTasks;
    @Autowired private OpLogger opLogger;

    @GetMapping("/exceptions")
    @RequireRole("ADMIN")
    public List<ExceptionTicket> exceptions(@RequestParam(required = false) String status) {
        return isBlank(status)
                ? exceptionTicketRepository.findAllByOrderByCreatedAtDesc()
                : exceptionTicketRepository.findByStatusOrderByCreatedAtDesc(status);
    }

    @PostMapping("/exceptions/handle/{id}")
    @RequireRole("ADMIN")
    public Map<String, Object> handle(@PathVariable Long id,
                                      @RequestBody(required = false) Map<String, String> body,
                                      HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        ExceptionTicket ticket = exceptionTicketRepository.findById(id).orElse(null);
        if (ticket == null) {
            response.put("status", "fail");
            response.put("message", "工单不存在");
            return response;
        }
        String handler = ((User) request.getAttribute("currentUser")).getUsername();
        // 处理动作：RESOLVE 只处理 / WARN 警告访客 / BLACKLIST 拉黑。后两个要靠工单关联的预约定位人
        String action = body != null && !isBlank(body.get("action")) ? body.get("action") : "RESOLVE";
        String note = body == null ? null : body.get("note");
        Appointment app = ticket.getAppointmentId() == null ? null
                : appointmentRepository.findById(ticket.getAppointmentId()).orElse(null);
        if (!"RESOLVE".equals(action) && app == null) {
            response.put("status", "fail");
            response.put("message", "这条工单没关联预约，定位不到访客，只能直接处理");
            return response;
        }

        String extra = "";
        if ("BLACKLIST".equals(action)) {
            String reason = isBlank(note) ? ticket.getDescription() : note;
            boolean exists = (app.getVisitorPhone() != null
                        && blacklistRepository.findByPhone(app.getVisitorPhone()).isPresent())
                    || (app.getVisitorIdCard() != null
                        && blacklistRepository.findByIdCard(app.getVisitorIdCard()).isPresent());
            if (exists) {
                extra = "，该访客已在黑名单中";
            } else {
                Blacklist item = new Blacklist();
                item.setPhone(isBlank(app.getVisitorPhone()) ? null : app.getVisitorPhone());
                item.setIdCard(isBlank(app.getVisitorIdCard()) ? null : app.getVisitorIdCard());
                item.setReason(reason);
                item.setCreatedBy(handler);
                blacklistRepository.save(item);
                extra = "，已加入黑名单";
            }
            notifyUser(app.getUsername() == null ? app.getVisitorPhone() : app.getUsername(),
                    "您已被列入黑名单", reason + "（管理员 " + handler + "）");
        } else if ("WARN".equals(action)) {
            notifyUser(app.getUsername() == null ? app.getVisitorPhone() : app.getUsername(),
                    "访客行为警告",
                    (isBlank(note) ? ticket.getDescription() : note) + "（管理员 " + handler + "）");
            extra = "，已向访客发出警告";
        }

        ticket.setStatus("RESOLVED");
        ticket.setHandler(handler);
        ticket.setHandleNote(note);
        ticket.setHandledAt(LocalDateTime.now());
        exceptionTicketRepository.save(ticket);
        // 处理完回一条给上报人，门卫/受访人在自己的消息页就能看到结论，不用跑去问
        if (!isBlank(ticket.getReporter()) && !"SYSTEM".equals(ticket.getReporter())) {
            notifyUser(ticket.getReporter(), "您的异常上报已处理",
                    (ticket.getHandleNote() == null ? "无备注" : ticket.getHandleNote())
                            + "（处理人：" + handler + "）");
        }
        opLogger.log("TICKET_HANDLE", ticket.getAppointmentId(), handler,
                "处理异常工单 #" + id + "（" + ticket.getType() + "，动作 " + action + "）："
                        + (ticket.getHandleNote() == null ? "无备注" : ticket.getHandleNote()));
        response.put("status", "success");
        response.put("message", "工单已处理" + extra);
        return response;
    }

    /** 站内消息 + 长轮询唤醒，收件人为空就跳过 */
    private void notifyUser(String receiver, String title, String content) {
        if (isBlank(receiver)) {
            return;
        }
        Notification n = new Notification();
        n.setReceiver(receiver);
        n.setTitle(title);
        n.setContent(content);
        n.setType("EXCEPTION");
        notificationRepository.save(n);
        notificationHub.wake(receiver);
    }

    /**
     * 手动跑离校管控。真实环境由定时任务在 17:30 / 18:00 自动执行，
     * 这里是为了演示时不用真等到下午。
     */
    @PostMapping("/run-schedule")
    @RequireRole("ADMIN")
    public Map<String, Object> runSchedule(@RequestParam String task, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        String message;
        if ("remind".equals(task)) {
            message = "已向 " + scheduleTasks.remind() + " 位在校访客发送离校提醒";
        } else if ("overdue".equals(task)) {
            message = "已标记 " + scheduleTasks.overdue() + " 位访客超时未离校";
        } else if ("urge".equals(task)) {
            message = "已向 " + scheduleTasks.remindUnconfirmed() + " 位受访人发送确认催办";
        } else if ("expire".equals(task)) {
            message = "已作废 " + scheduleTasks.voidStale() + " 条超时未确认的预约";
        } else if ("noshow".equals(task)) {
            message = "已标记 " + scheduleTasks.markNoShow() + " 条未到访记录";
        } else {
            response.put("status", "fail");
            response.put("message", "task 只能是 remind / overdue / urge / expire / noshow");
            return response;
        }
        opLogger.log("SCHEDULE", null, me(request).getUsername(), "手动触发定时任务 " + task + "：" + message);
        response.put("status", "success");
        response.put("message", message);
        return response;
    }

    private User me(HttpServletRequest request) {
        return (User) request.getAttribute("currentUser");
    }

    private boolean isBlank(String s) {
        return s == null || s.trim().isEmpty();
    }
}
