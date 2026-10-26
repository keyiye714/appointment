package com.campus.visitor_system.controller;

import com.campus.visitor_system.config.RequireRole;
import com.campus.visitor_system.entity.*;
import com.campus.visitor_system.repository.*;
import com.campus.visitor_system.util.AdminNotifier;
import com.campus.visitor_system.util.OpLogger;
import com.campus.visitor_system.util.QrCodeUtil;
import com.campus.visitor_system.util.TotpUtil;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.*;
import java.util.stream.Collectors;

@RestController
@RequestMapping("/api/appointments")
@CrossOrigin(origins = "*")
public class AppointmentController {

    /** 闭校 18:00，来访时段最晚只能排到 17:30，留出走到门口的时间 */
    private static final LocalTime LATEST_VISIT_END = LocalTime.of(17, 30);

    private static final String PENDING_HOST = "PENDING_HOST";
    private static final String PENDING_ADMIN = "PENDING_ADMIN";
    private static final String APPROVED = "APPROVED";
    private static final String INSIDE = "INSIDE";
    private static final String FINISHED = "FINISHED";
    private static final String REJECTED_HOST = "REJECTED_HOST";
    private static final String REJECTED_ADMIN = "REJECTED_ADMIN";
    private static final String CANCELLED = "CANCELLED";

    @Autowired private AppointmentRepository repository;
    @Autowired private UserRepository userRepository;
    @Autowired private AreaRepository areaRepository;
    @Autowired private BlacklistRepository blacklistRepository;
    @Autowired private ExceptionTicketRepository exceptionTicketRepository;
    @Autowired private NotificationRepository notificationRepository;
    @Autowired private AdminNotifier adminNotifier;
    @Autowired private OpLogger opLogger;

    public static class RejectRequest {
        private String reason;
        public String getReason() { return reason; }
        public void setReason(String reason) { this.reason = reason; }
    }

    // ==================== 访客 ====================

    /**
     * 提交预约。原来只按访客姓名+日期查时间冲突，现在补齐了黑名单、
     * 时段上限、受访人存在性、提前预约范围四道校验。
     */
    @PostMapping("/apply")
    @RequireRole("VISITOR")
    public ResponseEntity<?> apply(@RequestBody Appointment appointment, HttpServletRequest request) {
        User me = currentUser(request);

        // 1. 黑名单
        if (appointment.getVisitorIdCard() != null
                && blacklistRepository.findByIdCard(appointment.getVisitorIdCard()).isPresent()) {
            return ResponseEntity.badRequest().body("Error: 该身份证号已被列入黑名单，无法预约");
        }
        if (appointment.getVisitorPhone() != null
                && blacklistRepository.findByPhone(appointment.getVisitorPhone()).isPresent()) {
            return ResponseEntity.badRequest().body("Error: 该手机号已被列入黑名单，无法预约");
        }

        // 2. 时段不能晚于 17:30
        if (appointment.getVisitTimeEnd() == null
                || appointment.getVisitTimeEnd().isAfter(LATEST_VISIT_END)) {
            return ResponseEntity.badRequest().body("Error: 来访结束时间不能晚于 17:30");
        }
        if (appointment.getVisitTimeStart() == null
                || appointment.getVisitTimeStart().isAfter(appointment.getVisitTimeEnd())) {
            return ResponseEntity.badRequest().body("Error: 来访时段不合法");
        }

        // 3. 受访人必须是名册里注册过的受访人
        User host = userRepository.findByUsername(appointment.getHostUsername()).orElse(null);
        if (host == null || !"HOST".equals(host.getRole())) {
            return ResponseEntity.badRequest().body("Error: 受访人不存在，请重新选择");
        }

        // 4. 访问区域必须存在且启用
        if (appointment.getAreaId() == null) {
            return ResponseEntity.badRequest().body("Error: 请选择访问区域");
        }
        Area area = areaRepository.findById(appointment.getAreaId()).orElse(null);
        if (area == null || !Boolean.TRUE.equals(area.getEnabled())) {
            return ResponseEntity.badRequest().body("Error: 访问区域不可用");
        }

        // 5. 提前预约范围：2 小时 ~ 7 天
        LocalDateTime visitStart = LocalDateTime.of(appointment.getVisitDate(), appointment.getVisitTimeStart());
        LocalDateTime now = LocalDateTime.now();
        if (visitStart.isBefore(now.plusHours(2))) {
            return ResponseEntity.badRequest().body("Error: 请至少提前 2 小时预约");
        }
        if (visitStart.isAfter(now.plusDays(7))) {
            return ResponseEntity.badRequest().body("Error: 最多只能提前 7 天预约");
        }

        // 6. 同一访客同一天的时间段不能重叠
        for (Appointment old : repository.findByUsernameAndVisitDate(me.getUsername(), appointment.getVisitDate())) {
            if (REJECTED_HOST.equals(old.getStatus()) || REJECTED_ADMIN.equals(old.getStatus())
                    || CANCELLED.equals(old.getStatus())) {
                continue;
            }
            if (appointment.getVisitTimeStart().isBefore(old.getVisitTimeEnd())
                    && appointment.getVisitTimeEnd().isAfter(old.getVisitTimeStart())) {
                return ResponseEntity.badRequest().body("Error: 预约失败，该时间段内已有其他预约！");
            }
        }

        // 访客身份一律以登录态为准，不信任请求体
        appointment.setId(null);
        appointment.setUsername(me.getUsername());
        appointment.setVisitorName(me.getRealName() != null ? me.getRealName() : me.getUsername());
        appointment.setHostName(host.getRealName());
        appointment.setHostPhone(host.getPhone());
        appointment.setStatus(PENDING_HOST);
        appointment.setSecret(null);
        appointment.setPassCode(null);

        Appointment saved = repository.save(appointment);

        notify(host.getUsername(), "新的访客预约",
                appointment.getVisitorName() + " 申请于 " + appointment.getVisitDate() + " 来访，事由："
                        + appointment.getVisitReason(), "APPOINTMENT");

        return ResponseEntity.ok(saved);
    }

    /** 访客取消尚未通过的预约 */
    @PostMapping("/cancel/{id}")
    @RequireRole("VISITOR")
    public Map<String, Object> cancel(@PathVariable Long id, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        Appointment app = repository.findById(id).orElse(null);
        if (app == null || !Objects.equals(app.getUsername(), currentUser(request).getUsername())) {
            return fail(response, "预约不存在");
        }
        if (!PENDING_HOST.equals(app.getStatus()) && !PENDING_ADMIN.equals(app.getStatus())) {
            return fail(response, "该预约已进入后续流程，无法取消");
        }
        app.setStatus(CANCELLED);
        repository.save(app);
        return ok(response, "预约已取消");
    }

    /** 访客查看自己的预约 */
    @GetMapping("/history")
    @RequireRole("VISITOR")
    public List<Appointment> history(HttpServletRequest request) {
        return repository.findByUsername(currentUser(request).getUsername());
    }

    /**
     * 访客取当前的动态短码。短码每 60 秒变一次，
     * 截图转发出去很快就失效，这是防冒充的关键。
     */
    @GetMapping("/credential/{id}")
    @RequireRole({"VISITOR", "ADMIN"})
    public Map<String, Object> credential(@PathVariable Long id, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        Appointment app = repository.findById(id).orElse(null);
        // 管理员也能取——规格里「通行凭证发放」是管理员的职责，访客手机没电时得由管理员出示
        if (app == null || !canSeeCredential(app, request)) {
            return fail(response, "预约不存在");
        }
        if (!APPROVED.equals(app.getStatus()) && !INSIDE.equals(app.getStatus())) {
            return fail(response, "预约尚未通过审批");
        }

        if (app.getSecret() == null || app.getSecret().isEmpty()) {
            app.setSecret(TotpUtil.newSecret());
            repository.save(app);
        }

        response.put("status", "success");
        response.put("code", TotpUtil.currentCode(app.getSecret()));
        response.put("secondsLeft", TotpUtil.secondsLeft());
        return response;
    }

    /**
     * 同一串动态码的二维码版本，门卫扫这个就不用手输了。
     * 内容就是那 6 位数字，扫出来直接喂给 /api/gate/verify，不为扫码单开一套校验逻辑。
     * 码 60 秒一变，所以这张图也得跟着重新取，不能缓存。
     */
    @GetMapping("/credential/{id}/qrcode")
    @RequireRole({"VISITOR", "ADMIN"})
    public ResponseEntity<byte[]> credentialQrcode(@PathVariable Long id, HttpServletRequest request) throws Exception {
        Appointment app = repository.findById(id).orElse(null);
        if (app == null || !canSeeCredential(app, request)) {
            return ResponseEntity.notFound().build();
        }
        if (!APPROVED.equals(app.getStatus()) && !INSIDE.equals(app.getStatus())) {
            return ResponseEntity.status(403).build();
        }

        if (app.getSecret() == null || app.getSecret().isEmpty()) {
            app.setSecret(TotpUtil.newSecret());
            repository.save(app);
        }

        byte[] png = QrCodeUtil.png(TotpUtil.currentCode(app.getSecret()), 480);
        return ResponseEntity.ok()
                .contentType(MediaType.IMAGE_PNG)
                .header(HttpHeaders.CACHE_CONTROL, "no-store")
                .body(png);
    }

    // ==================== 受访人 ====================

    /** 待我确认的预约。按受访人账号精确投递，不再靠楼栋房号字符串匹配 */
    @GetMapping("/host/pending")
    @RequireRole("HOST")
    public List<Appointment> hostPending(HttpServletRequest request) {
        return repository.findByHostUsernameAndStatusOrderByVisitDateDesc(
                currentUser(request).getUsername(), PENDING_HOST);
    }

    /** 我名下所有预约（含已确认、已完成的） */
    @GetMapping("/host/all")
    @RequireRole("HOST")
    public List<Appointment> hostAll(HttpServletRequest request) {
        return repository.findByHostUsernameOrderByVisitDateDesc(currentUser(request).getUsername());
    }

    @PostMapping("/host/confirm/{id}")
    @RequireRole("HOST")
    public Map<String, Object> hostConfirm(@PathVariable Long id, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        Appointment app = ownedByHost(id, request);
        if (app == null) {
            return fail(response, "预约不存在");
        }
        if (!PENDING_HOST.equals(app.getStatus())) {
            return fail(response, "该预约已处理过了");
        }
        app.setStatus(PENDING_ADMIN);
        repository.save(app);
        notify(app.getUsername(), "受访人已确认", app.getHostName() + " 已确认您的来访申请，等待管理员审批", "APPOINTMENT");
        adminNotifier.notifyAdmins("有预约等待终审",
                app.getVisitorName() + " 申请于 " + app.getVisitDate() + " 来访，受访人 "
                        + app.getHostName() + " 已确认，等待审批", "APPOINTMENT");
        return ok(response, "已确认，等待管理员审批");
    }

    /** 受访人拒绝：同时生成异常工单交给管理员核实 */
    @PostMapping("/host/reject/{id}")
    @RequireRole("HOST")
    public Map<String, Object> hostReject(@PathVariable Long id,
                                          @RequestBody(required = false) RejectRequest body,
                                          HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        Appointment app = ownedByHost(id, request);
        if (app == null) {
            return fail(response, "预约不存在");
        }
        if (!PENDING_HOST.equals(app.getStatus())) {
            return fail(response, "该预约已处理过了");
        }

        String reason = body != null && body.getReason() != null ? body.getReason() : "受访人不认识此人";
        app.setStatus(REJECTED_HOST);
        app.setRejectReason(reason);
        repository.save(app);

        ExceptionTicket ticket = new ExceptionTicket();
        ticket.setType("HOST_REJECT");
        ticket.setAppointmentId(app.getId());
        ticket.setReporter(currentUser(request).getUsername());
        ticket.setDescription("受访人拒绝了 " + app.getVisitorName() + " 的来访申请，理由：" + reason);
        exceptionTicketRepository.save(ticket);

        notify(app.getUsername(), "来访申请被拒绝", "您的来访申请未获通过，理由：" + reason, "APPOINTMENT");
        adminNotifier.notifyAdmins("受访人拒绝了访客申请",
                "受访人 " + app.getHostName() + " 拒绝了 " + app.getVisitorName()
                        + " 的来访申请，理由：" + reason, "EXCEPTION");
        opLogger.log("HOST_REJECT", app.getId(), currentUser(request).getUsername(),
                "受访人拒绝 " + app.getVisitorName() + " 的来访申请，理由：" + reason);
        return ok(response, "已拒绝，管理员会核实该访客情况");
    }

    /**
     * 受访人主动上报异常。规格里「异常上报」是受访人的职责之一——
     * 比如约的人来了但形迹可疑、或者有人冒名顶替。跟门卫上报走同一张工单表。
     */
    @PostMapping("/host/exception")
    @RequireRole("HOST")
    public Map<String, Object> hostReportException(@RequestBody RejectRequest body,
                                                   HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        String desc = body != null ? body.getReason() : null;
        if (isBlank(desc)) {
            return fail(response, "请描述异常情况");
        }

        User me = currentUser(request);
        ExceptionTicket ticket = new ExceptionTicket();
        ticket.setType("HOST_REPORT");
        ticket.setReporter(me.getUsername());
        ticket.setDescription(me.getRealName() + " 上报：" + desc);
        ticket.setStatus("PENDING");
        ticket.setCreatedAt(LocalDateTime.now());
        exceptionTicketRepository.save(ticket);

        adminNotifier.notifyAdmins("受访人上报异常", ticket.getDescription(), "EXCEPTION");
        opLogger.log("HOST_REPORT", null, me.getUsername(), "受访人上报异常：" + desc);
        return ok(response, "已上报，管理员会尽快处理");
    }

    // ==================== 管理员 ====================

    @GetMapping("/admin/pending")
    @RequireRole("ADMIN")
    public List<Appointment> adminPending() {
        return repository.findByStatus(PENDING_ADMIN);
    }

    /**
     * 全部预约单，可按状态筛。管理员的「通行凭证发放」和总览都用它——
     * 原来管理员只能看到待审批那一小撮，看不到已经通过、正在校内、已完成的。
     */
    @GetMapping("/admin/all")
    @RequireRole("ADMIN")
    public List<Appointment> adminAll(@RequestParam(required = false) String status) {
        List<Appointment> list = isBlank(status) ? repository.findAll() : repository.findByStatus(status);
        // 密钥是访客凭证的根，不该随列表外泄
        list.forEach(a -> a.setSecret(null));
        list.sort((x, y) -> Long.compare(
                y.getId() == null ? 0 : y.getId(), x.getId() == null ? 0 : x.getId()));
        return list;
    }

    /**
     * 审批页的访客画像：规格第 4 节要求审批时能看到
     * 「该访客历史访问次数、异常记录、黑名单命中情况」。
     * 按手机号认人——访客注册时手机号是唯一约束，同一个号就是同一个人。
     */
    @GetMapping("/admin/visitor-profile")
    @RequireRole("ADMIN")
    public Map<String, Object> visitorProfile(@RequestParam String phone) {
        Map<String, Object> out = new HashMap<>();
        if (isBlank(phone)) {
            out.put("found", false);
            return out;
        }

        List<Appointment> history = repository.findAll().stream()
                .filter(a -> phone.equals(a.getVisitorPhone()))
                .collect(Collectors.toList());

        out.put("found", !history.isEmpty());
        out.put("visitCount", history.size());
        out.put("finishedCount", history.stream().filter(a -> FINISHED.equals(a.getStatus())).count());
        out.put("rejectedCount", history.stream()
                .filter(a -> REJECTED_HOST.equals(a.getStatus()) || REJECTED_ADMIN.equals(a.getStatus()))
                .count());
        out.put("noShowCount", history.stream().filter(a -> "NO_SHOW".equals(a.getStatus())).count());

        List<Long> ids = history.stream().map(Appointment::getId).collect(Collectors.toList());
        List<ExceptionTicket> tickets = exceptionTicketRepository.findAll().stream()
                .filter(t -> t.getAppointmentId() != null && ids.contains(t.getAppointmentId()))
                .collect(Collectors.toList());
        out.put("ticketCount", tickets.size());
        out.put("tickets", tickets.stream().limit(5).map(t -> {
            Map<String, Object> row = new HashMap<>();
            row.put("type", t.getType());
            row.put("description", t.getDescription());
            row.put("status", t.getStatus());
            row.put("createdAt", t.getCreatedAt());
            return row;
        }).collect(Collectors.toList()));

        boolean blacklisted = blacklistRepository.findByPhone(phone).isPresent();
        out.put("blacklistHit", blacklisted);
        out.put("blacklistReason", blacklisted
                ? blacklistRepository.findByPhone(phone).map(Blacklist::getReason).orElse(null)
                : null);

        // 上一次来访是什么时候，审批时判断"是不是常来"比只看次数有用
        history.stream()
                .filter(a -> a.getVisitDate() != null)
                .max(Comparator.comparing(Appointment::getVisitDate))
                .ifPresent(a -> out.put("lastVisitDate", a.getVisitDate().toString()));
        return out;
    }

    /** 审批通过：生成动态凭证密钥下发给访客 */
    @PostMapping("/admin/approve/{id}")
    @RequireRole("ADMIN")
    public Map<String, Object> approve(@PathVariable Long id, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        Appointment app = repository.findById(id).orElse(null);
        if (app == null) {
            return fail(response, "预约不存在");
        }
        if (!PENDING_ADMIN.equals(app.getStatus())) {
            return fail(response, "该预约当前不是待审批状态");
        }

        app.setStatus(APPROVED);
        app.setSecret(TotpUtil.newSecret());
        repository.save(app);

        notify(app.getUsername(), "预约已通过", "您的来访申请已通过审批，请出示动态通行码进校", "APPOINTMENT");
        opLogger.log("APPROVE", app.getId(), currentUser(request).getUsername(),
                "审批通过 " + app.getVisitorName() + " 于 " + app.getVisitDate() + " 的来访申请，凭证已下发");
        return ok(response, "已通过，凭证已下发给访客");
    }

    @PostMapping("/admin/reject/{id}")
    @RequireRole("ADMIN")
    public Map<String, Object> adminReject(@PathVariable Long id,
                                           @RequestBody(required = false) RejectRequest body,
                                           HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        Appointment app = repository.findById(id).orElse(null);
        if (app == null) {
            return fail(response, "预约不存在");
        }
        if (!PENDING_ADMIN.equals(app.getStatus())) {
            return fail(response, "该预约当前不是待审批状态");
        }

        String reason = body != null && body.getReason() != null ? body.getReason() : "管理员未通过";
        app.setStatus(REJECTED_ADMIN);
        app.setRejectReason(reason);
        repository.save(app);

        notify(app.getUsername(), "预约未通过", "您的来访申请未获通过，理由：" + reason, "APPOINTMENT");
        opLogger.log("REJECT", app.getId(), currentUser(request).getUsername(),
                "驳回 " + app.getVisitorName() + " 的来访申请，理由：" + reason);
        return ok(response, "已拒绝");
    }

    // ==================== 工具方法 ====================

    private Appointment ownedByHost(Long id, HttpServletRequest request) {
        Appointment app = repository.findById(id).orElse(null);
        if (app == null || !Objects.equals(app.getHostUsername(), currentUser(request).getUsername())) {
            return null;
        }
        return app;
    }

    private User currentUser(HttpServletRequest request) {
        return (User) request.getAttribute("currentUser");
    }

    /**
     * 谁能看这条预约的动态凭证：访客本人，或者管理员。
     * 管理员放行是因为规格把「通行凭证发放」算作管理员的职责——
     * 访客手机没电、扫码扫不出来时，得由管理员在后台把码调出来给门卫。
     */
    private boolean canSeeCredential(Appointment app, HttpServletRequest request) {
        User me = currentUser(request);
        return Objects.equals(app.getUsername(), me.getUsername()) || "ADMIN".equals(me.getRole());
    }

    private boolean isBlank(String s) {
        return s == null || s.trim().isEmpty();
    }

    private void notify(String receiver, String title, String content, String type) {
        Notification n = new Notification();
        n.setReceiver(receiver);
        n.setTitle(title);
        n.setContent(content);
        n.setType(type);
        notificationRepository.save(n);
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
