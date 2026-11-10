package com.campus.visitor_system.controller;

import com.campus.visitor_system.config.RequireRole;
import com.campus.visitor_system.entity.Blacklist;
import com.campus.visitor_system.entity.User;
import com.campus.visitor_system.repository.BlacklistRepository;
import com.campus.visitor_system.util.OpLogger;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.*;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * 黑名单管理。原来只有实体和仓储，预约时能校验，但管理员既加不进人也删不掉——
 * 规格里「黑名单管理」是管理员的明确职责，这里补齐。
 */
@RestController
@RequestMapping("/api/blacklist")
public class BlacklistController {

    @Autowired private BlacklistRepository blacklistRepository;
    @Autowired private OpLogger opLogger;

    @GetMapping
    @RequireRole("ADMIN")
    public List<Blacklist> list() {
        return blacklistRepository.findAll();
    }

    @PostMapping
    @RequireRole("ADMIN")
    public Map<String, Object> add(@RequestBody Blacklist body, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();

        boolean noIdCard = isBlank(body.getIdCard());
        boolean noPhone = isBlank(body.getPhone());
        // 两个都不填就没法命中，等于加了个没用的条目
        if (noIdCard && noPhone) {
            return fail(response, "身份证号和手机号至少填一个");
        }
        if (!noPhone && blacklistRepository.findByPhone(body.getPhone()).isPresent()) {
            return fail(response, "该手机号已在黑名单里");
        }
        if (!noIdCard && blacklistRepository.findByIdCard(body.getIdCard()).isPresent()) {
            return fail(response, "该身份证号已在黑名单里");
        }

        Blacklist item = new Blacklist();
        item.setIdCard(noIdCard ? null : body.getIdCard().trim());
        item.setPhone(noPhone ? null : body.getPhone().trim());
        item.setReason(body.getReason());
        item.setCreatedBy(me(request).getUsername());
        blacklistRepository.save(item);

        opLogger.log("BLACKLIST_ADD", null, me(request).getUsername(),
                "拉黑 " + (noPhone ? item.getIdCard() : item.getPhone())
                        + "，原因：" + (item.getReason() == null ? "未填写" : item.getReason()));
        return ok(response, "已加入黑名单");
    }

    @DeleteMapping("/{id}")
    @RequireRole("ADMIN")
    public Map<String, Object> remove(@PathVariable Long id, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        Blacklist item = blacklistRepository.findById(id).orElse(null);
        if (item == null) {
            return fail(response, "记录不存在");
        }
        blacklistRepository.deleteById(id);
        opLogger.log("BLACKLIST_REMOVE", null, me(request).getUsername(),
                "移出黑名单：" + (item.getPhone() != null ? item.getPhone() : item.getIdCard()));
        return ok(response, "已移出黑名单");
    }

    /**
     * 审批页用：看这个访客有没有命中黑名单。
     * 预约单上存了手机号和身份证号，两边都查一下。
     */
    @GetMapping("/check")
    @RequireRole("ADMIN")
    public Map<String, Object> check(@RequestParam(required = false) String phone,
                                     @RequestParam(required = false) String idCard) {
        Map<String, Object> response = new HashMap<>();
        Blacklist hit = null;
        if (!isBlank(phone)) {
            hit = blacklistRepository.findByPhone(phone).orElse(null);
        }
        if (hit == null && !isBlank(idCard)) {
            hit = blacklistRepository.findByIdCard(idCard).orElse(null);
        }
        response.put("hit", hit != null);
        response.put("reason", hit == null ? null : hit.getReason());
        return response;
    }

    /**
     * 访客自查：本账号（按登录手机号）是否被拉黑，命中时带上原因。
     * 访客首页拿它画醒目的「账号异常」横幅，别等提交被拒才知道。
     */
    @GetMapping("/my-status")
    @RequireRole("VISITOR")
    public Map<String, Object> myStatus(HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        String phone = me(request).getPhone();
        Blacklist hit = isBlank(phone) ? null
                : blacklistRepository.findByPhone(phone).orElse(null);
        response.put("blocked", hit != null);
        response.put("reason", hit == null || isBlank(hit.getReason()) ? "" : hit.getReason());
        return response;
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
