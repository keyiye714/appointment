package com.campus.visitor_system.controller;

import com.campus.visitor_system.config.RequireRole;
import com.campus.visitor_system.entity.Area;
import com.campus.visitor_system.entity.User;
import com.campus.visitor_system.repository.AppointmentRepository;
import com.campus.visitor_system.repository.AreaRepository;
import com.campus.visitor_system.util.OpLogger;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Sort;
import org.springframework.web.bind.annotation.*;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * 访问区域管理。区域完全由管理员维护，代码里不出现任何区域名称，
 * 访客端的下拉选项一律走这里读库。
 */
@RestController
@RequestMapping("/api/areas")
public class AreaController {

    @Autowired
    private AreaRepository areaRepository;

    @Autowired
    private AppointmentRepository appointmentRepository;

    @Autowired
    private OpLogger opLogger;

    /** 访客端下拉：只给启用中的区域 */
    @GetMapping
    @RequireRole({})
    public List<Area> listEnabled() {
        return areaRepository.findByEnabledTrueOrderBySortOrderAscIdAsc();
    }

    /** 管理端列表：含已停用的 */
    @GetMapping("/all")
    @RequireRole("ADMIN")
    public List<Area> listAll() {
        return areaRepository.findAll(Sort.by(Sort.Direction.ASC, "sortOrder").and(Sort.by("id")));
    }

    @PostMapping
    @RequireRole("ADMIN")
    public Map<String, Object> create(@RequestBody Area area, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        if (isBlank(area.getName())) {
            return fail(response, "区域名称不能为空");
        }
        if (areaRepository.findByName(area.getName().trim()).isPresent()) {
            return fail(response, "该区域已存在");
        }
        area.setId(null);
        area.setName(area.getName().trim());
        if (area.getEnabled() == null) area.setEnabled(true);
        if (area.getSortOrder() == null) area.setSortOrder(0);
        areaRepository.save(area);
        opLogger.log("AREA_ADD", null, me(request).getUsername(), "新增访问区域：" + area.getName());
        return ok(response, "区域已添加");
    }

    @PutMapping("/{id}")
    @RequireRole("ADMIN")
    public Map<String, Object> update(@PathVariable Long id, @RequestBody Area body,
                                      HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        Area area = areaRepository.findById(id).orElse(null);
        if (area == null) {
            return fail(response, "区域不存在");
        }
        if (!isBlank(body.getName())) {
            String name = body.getName().trim();
            // 改名时避免撞上别的区域。在 lambda 里抛异常会被统一异常处理吞成 500，先查再判
            java.util.Optional<Area> sameName = areaRepository.findByName(name);
            if (sameName.isPresent() && !sameName.get().getId().equals(id)) {
                return fail(response, "已存在同名区域");
            }
            area.setName(name);
        }
        if (body.getEnabled() != null) area.setEnabled(body.getEnabled());
        if (body.getSortOrder() != null) area.setSortOrder(body.getSortOrder());
        areaRepository.save(area);
        opLogger.log("AREA_UPDATE", null, me(request).getUsername(),
                "更新访问区域：" + area.getName() + (Boolean.TRUE.equals(area.getEnabled()) ? "（启用）" : "（停用）"));
        return ok(response, "区域已更新");
    }

    /**
     * 删除区域。已经被预约引用过的不能删——删了那些历史预约就显示不出区域名了，
     * 这种情况让管理员改为「停用」。
     */
    @DeleteMapping("/{id}")
    @RequireRole("ADMIN")
    public Map<String, Object> delete(@PathVariable Long id, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        if (!areaRepository.existsById(id)) {
            return fail(response, "区域不存在");
        }
        long used = appointmentRepository.countByAreaId(id);
        if (used > 0) {
            return fail(response, "该区域已被 " + used + " 条预约使用，不能删除，请改为停用");
        }
        String removedName = areaRepository.findById(id).map(Area::getName).orElse(String.valueOf(id));
        areaRepository.deleteById(id);
        opLogger.log("AREA_DELETE", null, me(request).getUsername(), "删除访问区域：" + removedName);
        return ok(response, "区域已删除");
    }

    private User me(HttpServletRequest request) {
        return (User) request.getAttribute("currentUser");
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
