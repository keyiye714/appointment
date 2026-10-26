package com.campus.visitor_system.controller;

import com.campus.visitor_system.config.RequireRole;
import com.campus.visitor_system.entity.PersonnelRoster;
import com.campus.visitor_system.entity.User;
import com.campus.visitor_system.repository.PersonnelRosterRepository;
import com.campus.visitor_system.util.OpLogger;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.*;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * 校内人员名册。访客靠它「选楼栋 → 选房间 → 带出姓名」，
 * 受访人靠它做注册校验。管理员可维护。
 */
@RestController
@RequestMapping("/api/roster")
public class RosterController {

    @Autowired
    private PersonnelRosterRepository rosterRepository;

    @Autowired
    private OpLogger opLogger;

    /** 访客选人第一步：有哪些楼栋 */
    @GetMapping("/buildings")
    @RequireRole({})
    public List<String> buildings() {
        return rosterRepository.findDistinctBuildings();
    }

    /** 访客选人第二步：该楼栋下有哪些人，前端按房间号选中后自动带出姓名 */
    @GetMapping("/rooms")
    @RequireRole({})
    public List<PersonnelRoster> rooms(@RequestParam String building) {
        return rosterRepository.findByBuildingOrderByRoomAsc(building);
    }

    // ---------------- 管理员维护名册 ----------------

    @GetMapping("/all")
    @RequireRole("ADMIN")
    public List<PersonnelRoster> all() {
        return rosterRepository.findAll();
    }

    @PostMapping
    @RequireRole("ADMIN")
    public Map<String, Object> create(@RequestBody PersonnelRoster roster, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        if (isBlank(roster.getCode()) || isBlank(roster.getName())) {
            return fail(response, "编号和姓名不能为空");
        }
        if (rosterRepository.findByCode(roster.getCode().trim()).isPresent()) {
            return fail(response, "该编号已存在");
        }
        roster.setId(null);
        roster.setCode(roster.getCode().trim());
        roster.setName(roster.getName().trim());
        if (isBlank(roster.getType())) roster.setType("STUDENT");
        roster.setRegistered(false);
        rosterRepository.save(roster);
        opLogger.log("ROSTER_ADD", null, me(request).getUsername(),
                "名册新增：" + roster.getName() + "（" + roster.getCode() + "，"
                        + roster.getBuilding() + " " + roster.getRoom() + "）");
        return ok(response, "已添加到名册");
    }

    @PutMapping("/{id}")
    @RequireRole("ADMIN")
    public Map<String, Object> update(@PathVariable Long id, @RequestBody PersonnelRoster body) {
        Map<String, Object> response = new HashMap<>();
        PersonnelRoster roster = rosterRepository.findById(id).orElse(null);
        if (roster == null) {
            return fail(response, "名册记录不存在");
        }
        if (!isBlank(body.getName())) roster.setName(body.getName().trim());
        if (!isBlank(body.getType())) roster.setType(body.getType());
        if (body.getBuilding() != null) roster.setBuilding(body.getBuilding());
        if (body.getRoom() != null) roster.setRoom(body.getRoom());
        rosterRepository.save(roster);
        return ok(response, "已更新");
    }

    @DeleteMapping("/{id}")
    @RequireRole("ADMIN")
    public Map<String, Object> delete(@PathVariable Long id, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        PersonnelRoster roster = rosterRepository.findById(id).orElse(null);
        if (roster == null) {
            return fail(response, "名册记录不存在");
        }
        if (Boolean.TRUE.equals(roster.getRegistered())) {
            return fail(response, "该编号已注册账号，请先处理对应账号再删除");
        }
        rosterRepository.deleteById(id);
        opLogger.log("ROSTER_REMOVE", null, me(request).getUsername(),
                "名册移除：" + roster.getName() + "（" + roster.getCode() + "）");
        return ok(response, "已删除");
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
