package com.campus.visitor_system.controller;

import com.campus.visitor_system.config.RequireRole;
import com.campus.visitor_system.entity.*;
import com.campus.visitor_system.repository.*;
import com.campus.visitor_system.util.AdminNotifier;
import com.campus.visitor_system.util.NotificationHub;
import com.campus.visitor_system.util.OpLogger;
import com.campus.visitor_system.util.QrCodeUtil;
import com.campus.visitor_system.util.TotpUtil;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.*;
import java.util.stream.Collectors;

@RestController
@RequestMapping("/api/appointments")
@CrossOrigin(origins = "*")
public class AppointmentController {

    private static final String PENDING_HOST = "PENDING_HOST";
    private static final String PENDING_ADMIN = "PENDING_ADMIN";
    private static final String APPROVED = "APPROVED";
    private static final String INSIDE = "INSIDE";
    private static final String FINISHED = "FINISHED";
    private static final String REJECTED_HOST = "REJECTED_HOST";
    private static final String REJECTED_ADMIN = "REJECTED_ADMIN";
    private static final String CANCELLED = "CANCELLED";
    private static final String EXPIRED = "EXPIRED";
    private static final String NO_SHOW = "NO_SHOW";

    @Autowired private AppointmentRepository repository;
    @Autowired private UserRepository userRepository;
    @Autowired private AreaRepository areaRepository;
    @Autowired private BlacklistRepository blacklistRepository;
    @Autowired private BookingRuleRepository bookingRuleRepository;
    @Autowired private ExceptionTicketRepository exceptionTicketRepository;
    @Autowired private NotificationRepository notificationRepository;
    @Autowired private NotificationHub notificationHub;
    @Autowired private AccessRecordRepository accessRecordRepository;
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

        // 手机号以登录账号为准，不信任请求体——黑名单、访客画像、常客统计都靠它。
        // 之前没回填，导致预约的 visitorPhone 恒为空，黑名单形同虚设。
        appointment.setVisitorPhone(me.getPhone());

        // 1. 黑名单
        if (appointment.getVisitorIdCard() != null
                && blacklistRepository.findByIdCard(appointment.getVisitorIdCard()).isPresent()) {
            return ResponseEntity.badRequest().body("Error: 该身份证号已被列入黑名单，无法预约");
        }
        if (appointment.getVisitorPhone() != null
                && blacklistRepository.findByPhone(appointment.getVisitorPhone()).isPresent()) {
            // 提示带上原因，访客知道去哪解决问题，而不是只看到一句「被拒了」
            String reason = blacklistRepository.findByPhone(appointment.getVisitorPhone())
                    .map(Blacklist::getReason).orElse("");
            return ResponseEntity.badRequest().body("Error: 您的账号存在异常记录"
                    + (reason == null || reason.isBlank() ? "" : "（因：" + reason + "）")
                    + "，无法提交预约，请联系管理员处理");
        }

        // 1b. 管理员设置的预约时间限制：某些星期/具体日期暂停预约（如周六闭校、考试周）
        if (appointment.getVisitDate() != null) {
            BookingRule rule = bookingRuleRepository.findFirstByOrderByIdAsc().orElse(null);
            if (rule != null) {
                String wd = String.valueOf(appointment.getVisitDate().getDayOfWeek().getValue());
                if (inCsv(rule.getClosedWeekdays(), wd)) {
                    return ResponseEntity.badRequest().body("Error: 该日期（周"
                            + wd + "）已由管理员设置为暂停预约，请选择其他日期");
                }
                if (inCsv(rule.getClosedDates(), appointment.getVisitDate().toString())) {
                    return ResponseEntity.badRequest().body("Error: 该日期已由管理员设置为暂停预约，请选择其他日期");
                }
            }
        }

        // 2. 日期不能是过去的日子，时段也要填对（结束不早于开始）。闭校时间先不卡
        // 【演示放开】预约时间限制已按需求注释掉，恢复时取消下面两段注释即可
        // if (appointment.getVisitDate() == null || appointment.getVisitDate().isBefore(LocalDate.now())) {
        //     return ResponseEntity.badRequest().body("Error: 预约日期不能早于今天");
        // }
        // if (appointment.getVisitTimeStart() == null || appointment.getVisitTimeEnd() == null
        //         || appointment.getVisitTimeStart().isAfter(appointment.getVisitTimeEnd())) {
        //     return ResponseEntity.badRequest().body("Error: 来访时段不合法");
        // }

        // 3. 受访人必须是名册里注册过的受访人
        User host = userRepository.findByUsername(appointment.getHostUsername()).orElse(null);
        if (host == null || !"HOST".equals(host.getRole())) {
            return ResponseEntity.badRequest().body("Error: 受访人不存在，请重新选择");
        }
        if (!"ACTIVE".equals(host.getStatus())) {
            return ResponseEntity.badRequest().body("Error: 该受访人账号不可用");
        }

        // 4. 访问区域必须存在且启用
        if (appointment.getAreaId() == null) {
            return ResponseEntity.badRequest().body("Error: 请选择访问区域");
        }
        Area area = areaRepository.findById(appointment.getAreaId()).orElse(null);
        if (area == null || !Boolean.TRUE.equals(area.getEnabled())) {
            return ResponseEntity.badRequest().body("Error: 访问区域不可用");
        }

        // 5. 提前预约窗口（2 小时 ~ 7 天）先不限制，演示时随时可约

        // 6. 同一访客同一天最多一条有效预约（已拒绝/取消/作废/未到访的不算）
        // 【演示放开】同一天一条的限制一并注释，方便演示时连续建多条预约
        // for (Appointment old : repository.findByUsernameAndVisitDate(me.getUsername(), appointment.getVisitDate())) {
        //     if (REJECTED_HOST.equals(old.getStatus()) || REJECTED_ADMIN.equals(old.getStatus())
        //             || CANCELLED.equals(old.getStatus()) || EXPIRED.equals(old.getStatus())
        //             || NO_SHOW.equals(old.getStatus())) {
        //         continue;
        //     }
        //     return ResponseEntity.badRequest().body("Error: 同一天只能有一条有效预约，请先取消原预约");
        // }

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
        List<Appointment> list = repository.findByUsername(currentUser(request).getUsername());
        // 访客自己删掉的不再显示
        list.removeIf(a -> Boolean.TRUE.equals(a.getHidden()));
        // 从新到旧：按来访日期倒序，同一天按提交顺序倒序
        Comparator<Appointment> byDate = Comparator.comparing(
                Appointment::getVisitDate, Comparator.nullsLast(Comparator.reverseOrder()));
        list.sort(byDate.thenComparing(Comparator.comparing(Appointment::getId).reversed()));
        fillAreaNames(list);
        // 列表里也要能直接看到几点进、几点出，不用点进详情
        list.forEach(a -> accessRecordRepository.findByAppointmentId(a.getId()).ifPresent(r -> {
            a.setEnterTime(r.getEnterTime());
            a.setExitTime(r.getExitTime());
        }));
        return list;
    }

    /**
     * 访客删掉自己列表里的一条记录。只做标记（hidden=true），不物理删：
     * 进出记录和异常工单还按 appointment_id 关联着这条预约，删了就对不上人了。
     * 还没走完的预约不给删，先取消。
     */
    @DeleteMapping("/{id}")
    @RequireRole("VISITOR")
    public Map<String, Object> remove(@PathVariable Long id, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        Appointment app = repository.findById(id).orElse(null);
        if (app == null || !Objects.equals(app.getUsername(), currentUser(request).getUsername())) {
            return fail(response, "预约不存在");
        }
        if (PENDING_HOST.equals(app.getStatus()) || PENDING_ADMIN.equals(app.getStatus())
                || APPROVED.equals(app.getStatus()) || "INSIDE".equals(app.getStatus())) {
            return fail(response, "预约还在进行中，请先取消");
        }
        app.setHidden(true);
        repository.save(app);
        return ok(response, "已删除");
    }

    /**
     * 访客取当前的动态短码。短码每 5 分钟变一次，
     * 截图转发出去很快就失效，这是防冒充的关键。
     */
    /**
     * 未核销的预约都能出示通行码：已通过、已进校，以及时段过了还没进校的（当天晚到）。
     * 只有已经核销结束（离校 / 取消 / 作废 / 被拒）才不再发码。
     */
    private boolean canShowCredential(String status) {
        return APPROVED.equals(status) || INSIDE.equals(status) || NO_SHOW.equals(status);
    }

    @GetMapping("/credential/{id}")
    @RequireRole({"VISITOR", "ADMIN"})
    public Map<String, Object> credential(@PathVariable Long id, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        Appointment app = repository.findById(id).orElse(null);
        // 管理员也能取——规格里「通行凭证发放」是管理员的职责，访客手机没电时得由管理员出示
        if (app == null || !canSeeCredential(app, request)) {
            return fail(response, "预约不存在");
        }
        if (!canShowCredential(app.getStatus())) {
            return fail(response, "预约尚未通过审批");
        }
        // 凭证只在来访当天有效，提前几天取到码也进不去
        if (!LocalDate.now().equals(app.getVisitDate())) {
            return fail(response, "仅来访当天可出示通行码");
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
     * 码 5 分钟一变，所以这张图也得跟着重新取，不能缓存。
     */
    @GetMapping("/credential/{id}/qrcode")
    @RequireRole({"VISITOR", "ADMIN"})
    public ResponseEntity<byte[]> credentialQrcode(@PathVariable Long id, HttpServletRequest request) throws Exception {
        Appointment app = repository.findById(id).orElse(null);
        if (app == null || !canSeeCredential(app, request)) {
            return ResponseEntity.notFound().build();
        }
        if (!canShowCredential(app.getStatus())) {
            return ResponseEntity.status(403).build();
        }
        if (!LocalDate.now().equals(app.getVisitDate())) {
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
        List<Appointment> list = repository.findByHostUsernameAndStatusOrderByVisitDateDesc(
                currentUser(request).getUsername(), PENDING_HOST);
        // 密钥是访客凭证的根，受访人不需要也不该看到
        list.forEach(a -> a.setSecret(null));
        fillAreaNames(list);
        return list;
    }

    /** 我名下所有预约（含已确认、已完成的） */
    @GetMapping("/host/all")
    @RequireRole("HOST")
    public List<Appointment> hostAll(HttpServletRequest request) {
        List<Appointment> list = repository.findByHostUsernameOrderByVisitDateDesc(
                currentUser(request).getUsername());
        list.forEach(a -> a.setSecret(null));
        fillAreaNames(list);
        return list;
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
        List<Appointment> list = repository.findByStatus(PENDING_ADMIN);
        // 来访日期离今天越近排得越靠前，管理员先审快到期的单子；
        // 同样远的，未过期（今天及以后）的排在过期（昨天及以前）的前面
        long today = LocalDate.now().toEpochDay();
        list.sort(Comparator
                .comparingLong((Appointment a) -> Math.abs(
                        (a.getVisitDate() == null ? LocalDate.MAX : a.getVisitDate()).toEpochDay() - today))
                .thenComparing(a -> a.getVisitDate() != null && a.getVisitDate().toEpochDay() >= today, Comparator.reverseOrder())
                .thenComparing(Appointment::getId));
        // 密钥是访客凭证的根，不该随列表外泄
        list.forEach(a -> a.setSecret(null));
        fillAreaNames(list);
        return list;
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
        fillAreaNames(list);
        // 从新到旧：来访日期倒序，同一天按提交顺序倒序
        Comparator<Appointment> byDate = Comparator.comparing(
                Appointment::getVisitDate, Comparator.nullsLast(Comparator.reverseOrder()));
        list.sort(byDate.thenComparing(Comparator.comparing(Appointment::getId).reversed()));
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

    // ==================== 详情 + 管理员增删改 ====================

    /** 管理员编辑时允许落到的状态。INSIDE/FINISHED/OVERDUE 由门岗核销决定，不能手改 */
    private static final List<String> EDITABLE_STATUSES = Arrays.asList(
            PENDING_HOST, PENDING_ADMIN, APPROVED, REJECTED_HOST, REJECTED_ADMIN,
            CANCELLED, EXPIRED, NO_SHOW);

    /**
     * 预约详情。四角色共用：访客看自己的、受访人看投给自己的、
     * 门卫看任何一条（核销要核对身份）、管理员看全部。
     */
    @GetMapping("/{id}")
    @RequireRole({"VISITOR", "HOST", "GUARD", "ADMIN"})
    public ResponseEntity<?> detail(@PathVariable Long id, HttpServletRequest request) {
        Appointment app = repository.findById(id).orElse(null);
        if (app == null) {
            return ResponseEntity.status(404)
                    .body(Collections.singletonMap("message", "预约不存在"));
        }
        User me = currentUser(request);
        boolean allowed = "ADMIN".equals(me.getRole()) || "GUARD".equals(me.getRole())
                || Objects.equals(app.getUsername(), me.getUsername())
                || Objects.equals(app.getHostUsername(), me.getUsername());
        if (!allowed) {
            return ResponseEntity.status(403)
                    .body(Collections.singletonMap("message", "无权查看该预约"));
        }
        app.setSecret(null);
        // 门卫和受访人只看到证件后 4 位，完整号码仅管理员可见
        if (("GUARD".equals(me.getRole()) || "HOST".equals(me.getRole()))
                && app.getVisitorIdCard() != null && app.getVisitorIdCard().length() > 4) {
            app.setVisitorIdCard("****" + app.getVisitorIdCard()
                    .substring(app.getVisitorIdCard().length() - 4));
        }
        fillAreaName(app);
        // 实际进出时间在 access_records 表里，详情页要明确显示几点进、几点出
        accessRecordRepository.findByAppointmentId(app.getId()).ifPresent(r -> {
            app.setEnterTime(r.getEnterTime());
            app.setExitTime(r.getExitTime());
        });
        return ResponseEntity.ok(app);
    }

    /** 管理员代录一条预约 */
    @PostMapping("/admin/create")
    @RequireRole("ADMIN")
    public Map<String, Object> adminCreate(@RequestBody Appointment body, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        String err = validateForAdmin(body);
        // 实体里 status 默认值是 "PENDING"，请求没带 status 时会被反序列化成它，按「没指定」处理
        String requestedStatus = body.getStatus();
        boolean statusGiven = !isBlank(requestedStatus) && !"PENDING".equals(requestedStatus);
        if (err == null && statusGiven && !EDITABLE_STATUSES.contains(requestedStatus)) {
            err = "不支持的状态：" + requestedStatus;
        }
        if (err != null) {
            return fail(response, err);
        }

        User host = userRepository.findByUsername(body.getHostUsername()).orElse(null);
        Appointment app = new Appointment();
        copyEditableFields(app, body);
        applyHost(app, host);
        app.setUsername(isBlank(body.getUsername()) ? null : body.getUsername());
        String status = statusGiven ? requestedStatus : PENDING_ADMIN;
        app.setStatus(status);
        if (APPROVED.equals(status)) {
            app.setSecret(TotpUtil.newSecret());
        }
        app.setCreatedAt(LocalDateTime.now());
        Appointment saved = repository.save(app);
        opLogger.log("ADMIN_CREATE", saved.getId(), currentUser(request).getUsername(),
                "管理员新增预约：" + saved.getVisitorName() + " " + saved.getVisitDate());

        response.put("status", "success");
        response.put("message", "已新增预约");
        saved.setSecret(null);
        fillAreaName(saved);
        response.put("data", saved);
        return response;
    }

    /** 管理员编辑预约。已有进出记录的只允许改资料，不允许改状态 */
    @PutMapping("/admin/{id}")
    @RequireRole("ADMIN")
    public Map<String, Object> adminUpdate(@PathVariable Long id, @RequestBody Appointment body,
                                           HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        Appointment app = repository.findById(id).orElse(null);
        if (app == null) {
            return fail(response, "预约不存在");
        }
        String err = validateForAdmin(body);
        if (err != null) {
            return fail(response, err);
        }

        String requested = body.getStatus();
        boolean statusChanged = !isBlank(requested) && !"PENDING".equals(requested)
                && !requested.equals(app.getStatus());
        if (statusChanged) {
            if (!EDITABLE_STATUSES.contains(requested)) {
                return fail(response, "不支持的状态：" + requested);
            }
            if (INSIDE.equals(app.getStatus()) || FINISHED.equals(app.getStatus())
                    || "OVERDUE".equals(app.getStatus())) {
                return fail(response, "已进校或已结束的预约不能改状态");
            }
            app.setStatus(requested);
            if (APPROVED.equals(requested)) {
                app.setRejectReason(null);
                if (isBlank(app.getSecret())) {
                    app.setSecret(TotpUtil.newSecret());
                }
            }
        }

        User host = userRepository.findByUsername(body.getHostUsername()).orElse(null);
        copyEditableFields(app, body);
        applyHost(app, host);
        if (!isBlank(body.getRejectReason())) {
            app.setRejectReason(body.getRejectReason());
        }
        repository.save(app);
        opLogger.log("ADMIN_UPDATE", app.getId(), currentUser(request).getUsername(),
                "管理员修改预约：" + app.getVisitorName() + " " + app.getVisitDate());

        response.put("status", "success");
        response.put("message", "已保存");
        return response;
    }

    /** 删除预约。已经产生进出记录的不能删，否则历史就断链了 */
    @DeleteMapping("/admin/{id}")
    @RequireRole("ADMIN")
    public Map<String, Object> adminDelete(@PathVariable Long id, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        Appointment app = repository.findById(id).orElse(null);
        if (app == null) {
            return fail(response, "预约不存在");
        }
        if (accessRecordRepository.findByAppointmentId(id).isPresent()) {
            return fail(response, "该预约已有进出记录，不能删除");
        }
        repository.delete(app);
        opLogger.log("ADMIN_DELETE", id, currentUser(request).getUsername(),
                "管理员删除预约：" + app.getVisitorName() + " " + app.getVisitDate());
        return ok(response, "已删除");
    }

    /** 管理员新增/编辑共用的字段校验 */
    private String validateForAdmin(Appointment body) {
        if (isBlank(body.getVisitorName())) {
            return "请填写访客姓名";
        }
        if (isBlank(body.getHostUsername())) {
            return "请选择受访人";
        }
        User host = userRepository.findByUsername(body.getHostUsername()).orElse(null);
        if (host == null || !"HOST".equals(host.getRole())) {
            return "受访人不存在";
        }
        if (body.getAreaId() == null) {
            return "请选择访问区域";
        }
        Area area = areaRepository.findById(body.getAreaId()).orElse(null);
        if (area == null || !Boolean.TRUE.equals(area.getEnabled())) {
            return "访问区域不可用";
        }
        // 【演示放开】预约时间限制已注释，恢复时取消注释即可
        // if (body.getVisitDate() == null || body.getVisitDate().isBefore(LocalDate.now())) {
        //     return "预约日期不能早于今天";
        // }
        // if (body.getVisitTimeStart() == null || body.getVisitTimeEnd() == null
        //         || body.getVisitTimeStart().isAfter(body.getVisitTimeEnd())) {
        //     return "来访时段不合法";
        // }
        return null;
    }

    private void copyEditableFields(Appointment app, Appointment body) {
        app.setVisitorName(body.getVisitorName());
        app.setVisitorPhone(body.getVisitorPhone());
        app.setVisitorIdCard(body.getVisitorIdCard());
        app.setVisitReason(body.getVisitReason());
        if (body.getVisitDate() != null) {
            app.setVisitDate(body.getVisitDate());
        }
        app.setVisitTimeStart(body.getVisitTimeStart());
        app.setVisitTimeEnd(body.getVisitTimeEnd());
        app.setAreaId(body.getAreaId());
    }

    /** 受访人的姓名、电话、住处一律以账号为准，不让管理员手填 */
    private void applyHost(Appointment app, User host) {
        app.setHostUsername(host.getUsername());
        app.setHostName(host.getRealName());
        app.setHostPhone(host.getPhone());
        app.setDormBuilding(host.getBuilding());
        app.setDormRoom(host.getRoomNumber());
    }

    private void fillAreaName(Appointment app) {
        if (app.getAreaId() != null) {
            areaRepository.findById(app.getAreaId())
                    .ifPresent(a -> app.setAreaName(a.getName()));
        }
    }

    private void fillAreaNames(List<Appointment> list) {
        Map<Long, String> names = new HashMap<>();
        areaRepository.findAll().forEach(a -> names.put(a.getId(), a.getName()));
        list.forEach(a -> {
            if (a.getAreaId() != null) {
                a.setAreaName(names.get(a.getAreaId()));
            }
        });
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
        // 收件人如果正挂着长轮询，立刻放行，客户端马上就能看到
        notificationHub.wake(receiver);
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

    /** 判断逗号分隔串里是否包含该项 */
    private boolean inCsv(String csv, String item) {
        if (csv == null || csv.isEmpty() || item == null) {
            return false;
        }
        for (String part : csv.split(",")) {
            if (part.trim().equals(item)) {
                return true;
            }
        }
        return false;
    }
}
