package com.campus.visitor_system.controller;

import com.campus.visitor_system.config.RequireRole;
import com.campus.visitor_system.entity.AccessRecord;
import com.campus.visitor_system.entity.Appointment;
import com.campus.visitor_system.entity.Area;
import com.campus.visitor_system.entity.ExceptionTicket;
import com.campus.visitor_system.repository.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;
import java.util.*;
import java.util.stream.Collectors;

/**
 * 访客数据统计。规格里「访客数据统计」是管理员的明确职责，原来一条都没有。
 *
 * ponytail: 全部在内存里聚合。毕业设计的量级（几百条预约）完全够用；
 * 真上生产就把这几个 group by 下推到 SQL，别把整表捞进 JVM。
 */
@RestController
@RequestMapping("/api/admin/stats")
public class StatsController {

    @Autowired private AppointmentRepository appointmentRepository;
    @Autowired private AccessRecordRepository accessRecordRepository;
    @Autowired private ExceptionTicketRepository exceptionTicketRepository;
    @Autowired private BlacklistRepository blacklistRepository;
    @Autowired private PersonnelRosterRepository rosterRepository;
    @Autowired private AreaRepository areaRepository;
    @Autowired private UserRepository userRepository;

    @GetMapping
    @RequireRole("ADMIN")
    public Map<String, Object> stats() {
        List<Appointment> all = appointmentRepository.findAll();
        List<AccessRecord> records = accessRecordRepository.findAll();
        List<ExceptionTicket> tickets = exceptionTicketRepository.findAll();
        List<Area> areas = areaRepository.findAll();
        LocalDate today = LocalDate.now();

        Map<String, Object> out = new LinkedHashMap<>();

        // ---------- 顶部概览 ----------
        Map<String, Object> overview = new LinkedHashMap<>();
        overview.put("totalAppointments", all.size());
        overview.put("todayAppointments", all.stream()
                .filter(a -> today.equals(a.getVisitDate())).count());
        overview.put("weekAppointments", all.stream()
                .filter(a -> a.getVisitDate() != null
                        && !a.getVisitDate().isBefore(today.minusDays(6))
                        && !a.getVisitDate().isAfter(today)).count());
        overview.put("insideCount", records.stream()
                .filter(r -> "INSIDE".equals(r.getStatus())).count());
        overview.put("overdueCount", records.stream()
                .filter(r -> "OVERDUE".equals(r.getStatus())).count());
        overview.put("pendingHost", countStatus(all, "PENDING_HOST"));
        overview.put("pendingAdmin", countStatus(all, "PENDING_ADMIN"));
        overview.put("finishedCount", countStatus(all, "FINISHED"));
        overview.put("openTickets", tickets.stream()
                .filter(t -> "PENDING".equals(t.getStatus())).count());
        overview.put("blacklistCount", blacklistRepository.count());
        overview.put("rosterCount", rosterRepository.count());
        overview.put("registeredCount", userRepository.findByRole("HOST").size());
        overview.put("areaCount", areas.stream()
                .filter(a -> Boolean.TRUE.equals(a.getEnabled())).count());
        overview.put("userCount", userRepository.count());
        out.put("overview", overview);

        // ---------- 按状态分布 ----------
        Map<String, Long> statusCount = all.stream()
                .filter(a -> a.getStatus() != null)
                .collect(Collectors.groupingBy(Appointment::getStatus, Collectors.counting()));
        List<Map<String, Object>> byStatus = new ArrayList<>();
        for (Map.Entry<String, Long> e : statusCount.entrySet()) {
            Map<String, Object> row = new LinkedHashMap<>();
            row.put("status", e.getKey());
            row.put("count", e.getValue());
            byStatus.add(row);
        }
        byStatus.sort((x, y) -> Long.compare((Long) y.get("count"), (Long) x.get("count")));
        out.put("byStatus", byStatus);

        // ---------- 按访问区域分布 ----------
        Map<Long, String> areaNames = areas.stream()
                .collect(Collectors.toMap(Area::getId, Area::getName));
        Map<String, Long> areaCount = all.stream()
                .filter(a -> a.getAreaId() != null)
                .collect(Collectors.groupingBy(
                        a -> areaNames.getOrDefault(a.getAreaId(), "已删除区域"),
                        Collectors.counting()));
        List<Map<String, Object>> byArea = new ArrayList<>();
        for (Map.Entry<String, Long> e : areaCount.entrySet()) {
            Map<String, Object> row = new LinkedHashMap<>();
            row.put("name", e.getKey());
            row.put("count", e.getValue());
            byArea.add(row);
        }
        byArea.sort((x, y) -> Long.compare((Long) y.get("count"), (Long) x.get("count")));
        out.put("byArea", byArea);

        // ---------- 近 7 天来访量（按来访日期，含 0 的那几天） ----------
        List<Map<String, Object>> trend = new ArrayList<>();
        for (int i = 6; i >= 0; i--) {
            LocalDate day = today.minusDays(i);
            Map<String, Object> row = new LinkedHashMap<>();
            row.put("date", day.toString());
            row.put("count", all.stream().filter(a -> day.equals(a.getVisitDate())).count());
            trend.add(row);
        }
        out.put("last7days", trend);

        // ---------- 常客排行 ----------
        Map<String, List<Appointment>> byVisitor = all.stream()
                .filter(a -> a.getVisitorPhone() != null)
                .collect(Collectors.groupingBy(Appointment::getVisitorPhone));
        List<Map<String, Object>> topVisitors = new ArrayList<>();
        byVisitor.forEach((phone, list) -> {
            Map<String, Object> row = new LinkedHashMap<>();
            row.put("name", list.get(0).getVisitorName());
            row.put("phone", phone);
            row.put("count", list.size());
            topVisitors.add(row);
        });
        // 用 Number 转型而不是 (Long)：这里的 count 是 list.size()，装箱成 Integer，
        // 直接强转 Long 会在运行期抛 ClassCastException（踩过，整个统计接口 500）
        topVisitors.sort((x, y) -> Long.compare(
                ((Number) y.get("count")).longValue(), ((Number) x.get("count")).longValue()));
        out.put("topVisitors", topVisitors.subList(0, Math.min(5, topVisitors.size())));

        return out;
    }

    private long countStatus(List<Appointment> all, String status) {
        return all.stream().filter(a -> status.equals(a.getStatus())).count();
    }
}
