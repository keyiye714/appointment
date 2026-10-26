package com.campus.visitor_system.controller;

import com.campus.visitor_system.config.RequireRole;
import com.campus.visitor_system.entity.ExceptionTicket;
import com.campus.visitor_system.entity.User;
import com.campus.visitor_system.repository.ExceptionTicketRepository;
import com.campus.visitor_system.schedule.ScheduleTasks;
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
        ticket.setStatus("RESOLVED");
        ticket.setHandler(((User) request.getAttribute("currentUser")).getUsername());
        ticket.setHandleNote(body != null ? body.get("note") : null);
        ticket.setHandledAt(LocalDateTime.now());
        exceptionTicketRepository.save(ticket);
        opLogger.log("TICKET_HANDLE", ticket.getAppointmentId(), ticket.getHandler(),
                "处理异常工单 #" + id + "（" + ticket.getType() + "）："
                        + (ticket.getHandleNote() == null ? "无备注" : ticket.getHandleNote()));
        response.put("status", "success");
        response.put("message", "工单已处理");
        return response;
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
