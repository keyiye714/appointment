package com.campus.visitor_system.controller;

import com.campus.visitor_system.config.RequireRole;
import com.campus.visitor_system.entity.*;
import com.campus.visitor_system.repository.*;
import com.campus.visitor_system.util.AdminNotifier;
import com.campus.visitor_system.util.NotificationHub;
import com.campus.visitor_system.util.TotpUtil;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Sort;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.time.LocalTime;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

/**
 * 门卫岗。访客没录人脸，校门闸机不认他，所以一律走人工通道由门卫核销。
 * 进校、出校各核销一次，出校核销是物理强制的——不核销出不去。
 */
@RestController
@RequestMapping("/api/gate")
@CrossOrigin(origins = "*")
public class GateController {

    @Autowired private AppointmentRepository appointmentRepository;
    @Autowired private AccessRecordRepository accessRecordRepository;
    @Autowired private ExceptionTicketRepository exceptionTicketRepository;
    @Autowired private NotificationRepository notificationRepository;
    @Autowired private NotificationHub notificationHub;
    @Autowired private AdminNotifier adminNotifier;
    @Autowired private AreaRepository areaRepository;

    public static class VerifyRequest {
        private String code;
        private String action;   // ENTRY 进校 / EXIT 出校
        private String gateName;

        public String getCode() { return code; }
        public void setCode(String code) { this.code = code; }
        public String getAction() { return action; }
        public void setAction(String action) { this.action = action; }
        public String getGateName() { return gateName; }
        public void setGateName(String gateName) { this.gateName = gateName; }
    }

    /** 核验并核销 */
    @PostMapping("/verify")
    @RequireRole({"GUARD", "ADMIN"})
    @Transactional
    public Map<String, Object> verify(@RequestBody VerifyRequest req, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        User me = (User) request.getAttribute("currentUser");

        if (isBlank(req.getCode())) {
            return fail(response, "请输入通行码");
        }
        if (!"ENTRY".equals(req.getAction()) && !"EXIT".equals(req.getAction())) {
            return fail(response, "请选择进校或出校");
        }

        Appointment app = findByCode(req.getCode().trim());
        if (app == null) {
            return fail(response, "通行码无效或已过期");
        }

        AccessRecord record = accessRecordRepository.findByAppointmentId(app.getId()).orElse(null);

        if ("ENTRY".equals(req.getAction())) {
            if (!LocalDate.now().equals(app.getVisitDate())) {
                return fail(response, "该预约不是来访当天，不能进校");
            }
            // 只在预约时段内放行：来早了「还未到预约时间」，来晚了码已失效；
            // 出校不受这里限制，人已经在校内总得让出去
            LocalTime start = app.getVisitTimeStart();
            LocalTime end = app.getVisitTimeEnd();
            LocalTime now = LocalTime.now();
            if (start != null && now.isBefore(start)) {
                return fail(response, "还未到预约时间 " + start + "，通行码暂不能使用");
            }
            if (end != null && now.isAfter(end)) {
                return fail(response, "已超过预约时段 " + end + "，通行码已失效");
            }
            if (record != null && "INSIDE".equals(record.getStatus())) {
                return fail(response, "该访客已在校园内");
            }
            if (record != null && "EXITED".equals(record.getStatus())) {
                return fail(response, "该访客本次访问已结束，请勿重复进校");
            }
            if (record != null && "OVERDUE".equals(record.getStatus())) {
                return fail(response, "该访客已超时未离校，请按异常流程处理");
            }

            if (record == null) {
                record = new AccessRecord();
                record.setAppointmentId(app.getId());
            }
            record.setEnterTime(LocalDateTime.now());
            record.setStatus("INSIDE");
            record.setGateName(req.getGateName());
            record.setOperatorName(me.getUsername());
            accessRecordRepository.save(record);

            app.setStatus("INSIDE");
            appointmentRepository.save(app);

            notify(app.getHostUsername(), "您的访客已入校",
                    app.getVisitorName() + " 已于 " + LocalDateTime.now().toLocalTime().withNano(0) + " 进校", "GATE");
            // 门卫自己的消息页也要留一条核销记录，不然「消息」永远是空的
            notify(me.getUsername(), "进校登记成功",
                    app.getVisitorName() + "（受访人 " + app.getHostName() + "）"
                            + LocalDateTime.now().toLocalTime().withNano(0) + " 从"
                            + (req.getGateName() == null ? "门岗" : req.getGateName()) + "进校", "GATE");

            return ok(response, "进入登记成功，请放行");
        }

        // 出校
        if (record == null || record.getEnterTime() == null) {
            return fail(response, "该访客没有进校记录，无法办理出校");
        }
        if ("EXITED".equals(record.getStatus())) {
            return fail(response, "该访客已离校，请勿重复登记");
        }

        record.setExitTime(LocalDateTime.now());
        record.setStatus("EXITED");
        record.setGateName(req.getGateName());
        record.setOperatorName(me.getUsername());
        accessRecordRepository.save(record);

        app.setStatus("FINISHED");
        appointmentRepository.save(app);

        notify(me.getUsername(), "离校登记成功",
                app.getVisitorName() + "（受访人 " + app.getHostName() + "）"
                        + LocalDateTime.now().toLocalTime().withNano(0) + " 从"
                        + (req.getGateName() == null ? "门岗" : req.getGateName()) + "离校", "GATE");

        return ok(response, "离开登记成功，本次访问已结束");
    }

    /** 出入登记记录 */
    @GetMapping("/records")
    @RequireRole({"GUARD", "ADMIN"})
    public List<AccessRecord> records() {
        List<AccessRecord> list = accessRecordRepository.findAll(Sort.by(Sort.Direction.DESC, "id"));
        enrich(list);
        return list;
    }

    /**
     * 超时未离校的访客直接办理离校。动态码只用于进校核验，
     * 超时的人往往已经联系不上、更不可能出示码，所以这里按预约 id 放行。
     */
    @PostMapping("/exit/{appointmentId}")
    @RequireRole({"GUARD", "ADMIN"})
    @Transactional
    public Map<String, Object> exitById(@PathVariable Long appointmentId,
                                        @RequestBody(required = false) VerifyRequest req,
                                        HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        Appointment app = appointmentRepository.findById(appointmentId).orElse(null);
        if (app == null) {
            return fail(response, "预约不存在");
        }
        AccessRecord record = accessRecordRepository.findByAppointmentId(appointmentId).orElse(null);
        if (record == null || record.getEnterTime() == null) {
            return fail(response, "该访客没有进校记录，无法办理离校");
        }
        if ("EXITED".equals(record.getStatus())) {
            return fail(response, "该访客已离校，请勿重复登记");
        }

        record.setExitTime(LocalDateTime.now());
        record.setStatus("EXITED");
        if (req != null && !isBlank(req.getGateName())) {
            record.setGateName(req.getGateName());
        }
        record.setOperatorName(((User) request.getAttribute("currentUser")).getUsername());
        accessRecordRepository.save(record);

        app.setStatus("FINISHED");
        appointmentRepository.save(app);
        notify(record.getOperatorName(), "补登记离校成功",
                app.getVisitorName() + "（受访人 " + app.getHostName() + "）"
                        + record.getExitTime().toLocalTime().withNano(0) + " 已登记离校", "GATE");
        return ok(response, "已登记离校，本次访问结束");
    }

    /** 区域访客概览：当前校内多少人、有没有超时未走的、都分布在哪些区域 */
    @GetMapping("/overview")
    @RequireRole({"GUARD", "ADMIN"})
    public Map<String, Object> overview() {
        Map<String, Object> result = new HashMap<>();
        List<AccessRecord> inside = accessRecordRepository.findByStatus("INSIDE");
        List<AccessRecord> overdue = accessRecordRepository.findByStatus("OVERDUE");
        enrich(inside);
        enrich(overdue);

        result.put("insideCount", inside.size());
        result.put("overdueCount", overdue.size());
        result.put("inside", inside);
        result.put("overdue", overdue);

        // 按访问区域分组。区域名要从预约单上的 area_id 反查——进出记录本身不存区域
        Map<Long, String> areaNames = areaRepository.findAll().stream()
                .collect(Collectors.toMap(Area::getId, Area::getName));
        Map<String, Long> grouped = inside.stream()
                .map(r -> appointmentRepository.findById(r.getAppointmentId()).orElse(null))
                .filter(a -> a != null && a.getAreaId() != null)
                .collect(Collectors.groupingBy(
                        a -> areaNames.getOrDefault(a.getAreaId(), "已删除区域"),
                        Collectors.counting()));
        List<Map<String, Object>> byArea = new ArrayList<>();
        grouped.forEach((name, count) -> {
            Map<String, Object> row = new LinkedHashMap<>();
            row.put("name", name);
            row.put("count", count);
            byArea.add(row);
        });
        byArea.sort((x, y) -> Long.compare((Long) y.get("count"), (Long) x.get("count")));
        result.put("byArea", byArea);

        // 今日进出场次，门卫交接班时看这个
        LocalDate today = LocalDate.now();
        List<AccessRecord> all = accessRecordRepository.findAll();
        result.put("todayEnter", all.stream()
                .filter(r -> r.getEnterTime() != null && today.equals(r.getEnterTime().toLocalDate())).count());
        result.put("todayExit", all.stream()
                .filter(r -> r.getExitTime() != null && today.equals(r.getExitTime().toLocalDate())).count());
        result.put("totalRecords", all.size());
        return result;
    }

    /** 核验不通过时登记异常：码无效、人证不符、无预约强行进入 */
    @PostMapping("/exception")
    @RequireRole({"GUARD", "ADMIN"})
    public Map<String, Object> reportException(@RequestBody ExceptionTicket ticket, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        if (isBlank(ticket.getDescription())) {
            return fail(response, "请填写异常情况说明");
        }
        ticket.setId(null);
        ticket.setType("GATE_DENIED");
        ticket.setReporter(((User) request.getAttribute("currentUser")).getUsername());
        ticket.setStatus("PENDING");
        ticket.setCreatedAt(LocalDateTime.now());
        ticket.setHandledAt(null);
        // 关联预约的三个来源，按优先级：门卫上报时明确选了访客 > 输入框里留着的通行码 > 不关联。
        // 有预约才能定位到人，管理员才能拉黑/警告；只有描述的工单只能「仅处理」
        if (ticket.getAppointmentId() != null
                && !appointmentRepository.existsById(ticket.getAppointmentId())) {
            ticket.setAppointmentId(null);
        }
        if (ticket.getAppointmentId() == null && !isBlank(ticket.getCode())) {
            Appointment app = findByCode(ticket.getCode().trim());
            if (app != null) {
                ticket.setAppointmentId(app.getId());
            }
        }
        exceptionTicketRepository.save(ticket);
        adminNotifier.notifyAdmins("门岗上报异常",
                ticket.getDescription() + "（上报人：" + ticket.getReporter() + "）", "EXCEPTION");
        return ok(response, ticket.getAppointmentId() != null
                ? "异常已登记，并关联预约 #" + ticket.getAppointmentId() + "，已通知管理员"
                : "异常已登记，已通知管理员");
    }

    /**
     * 按短码反查预约。短码只有 6 位，没法直接定位到某条预约，
     * 所以逐个比对当前待核销的预约。
     * ponytail: 线性扫描，6 位码在几百条量级下碰撞概率可忽略；
     * 数据量上来了就改成扫码带预约 ID（CVMS:{id}:{code}）。
     */
    private Appointment findByCode(String code) {
        List<Appointment> candidates = new ArrayList<>();
        candidates.addAll(appointmentRepository.findByStatus("APPROVED"));
        candidates.addAll(appointmentRepository.findByStatus("INSIDE"));
        // OVERDUE 也要能查到，门卫再次扫码才能给出「已超时未离校」的明确提示
        candidates.addAll(appointmentRepository.findByStatus("OVERDUE"));
        // 当天晚到的（被标了未到访）也要认码，否则访客手机上明明有码，门卫一扫却说无效
        candidates.addAll(appointmentRepository.findByStatus("NO_SHOW"));
        for (Appointment app : candidates) {
            if (TotpUtil.verify(app.getSecret(), code)) {
                return app;
            }
        }
        return null;
    }

    /** 给进出记录补上访客、受访人、区域——记录只存 appointmentId 的话，列表里看不出是谁 */
    private void enrich(List<AccessRecord> records) {
        Map<Long, String> areaNames = areaRepository.findAll().stream()
                .collect(Collectors.toMap(Area::getId, Area::getName));
        for (AccessRecord r : records) {
            appointmentRepository.findById(r.getAppointmentId()).ifPresent(a -> {
                r.setVisitorName(a.getVisitorName());
                r.setVisitorPhone(a.getVisitorPhone());
                r.setHostName(a.getHostName());
                r.setVisitDate(a.getVisitDate());
                r.setVisitTimeStart(a.getVisitTimeStart());
                r.setVisitTimeEnd(a.getVisitTimeEnd());
                r.setAppointmentStatus(a.getStatus());
                if (a.getAreaId() != null) {
                    r.setAreaName(areaNames.get(a.getAreaId()));
                }
            });
        }
    }

    private void notify(String receiver, String title, String content, String type) {
        if (receiver == null) return;
        Notification n = new Notification();
        n.setReceiver(receiver);
        n.setTitle(title);
        n.setContent(content);
        n.setType(type);
        notificationRepository.save(n);
        notificationHub.wake(receiver);
    }

    private boolean isBlank(String s) {
        return s == null || s.trim().isEmpty();
    }

    private Map<String, Object> ok(Map<String, Object> response, String message) {
        response.put("status", "success");
        response.put("message", message);
        return response;
    }

    private Map<String, Object> fail(Map<String, Object> response, String message) {
        response.put("status", "fail");
        response.put("message", message);
        return response;
    }
}
