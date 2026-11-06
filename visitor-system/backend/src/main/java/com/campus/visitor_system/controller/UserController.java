package com.campus.visitor_system.controller;

import com.campus.visitor_system.config.RequireRole;
import com.campus.visitor_system.entity.PersonnelRoster;
import com.campus.visitor_system.entity.User;
import com.campus.visitor_system.repository.PersonnelRosterRepository;
import com.campus.visitor_system.repository.UserRepository;
import com.campus.visitor_system.util.OpLogger;
import com.campus.visitor_system.util.TokenStore;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.web.bind.annotation.*;

import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;

@RestController
@RequestMapping("/api/users")
public class UserController {

    @Autowired
    private UserRepository userRepository;

    @Autowired
    private PersonnelRosterRepository rosterRepository;

    @Autowired
    private PasswordEncoder passwordEncoder;

    @Autowired
    private TokenStore tokenStore;

    @Autowired
    private OpLogger opLogger;

    /** 注册请求体。受访人比访客多一个 code（学号/工号） */
    public static class RegisterRequest {
        private String username;
        private String password;
        private String role;
        private String realName;
        private String phone;
        private String code;

        public String getUsername() { return username; }
        public void setUsername(String username) { this.username = username; }
        public String getPassword() { return password; }
        public void setPassword(String password) { this.password = password; }
        public String getRole() { return role; }
        public void setRole(String role) { this.role = role; }
        public String getRealName() { return realName; }
        public void setRealName(String realName) { this.realName = realName; }
        public String getPhone() { return phone; }
        public void setPhone(String phone) { this.phone = phone; }
        public String getCode() { return code; }
        public void setCode(String code) { this.code = code; }
    }

    // ---------------- 登录 ----------------

    @PostMapping("/login")
    public Map<String, Object> login(@RequestBody User loginUser) {
        Map<String, Object> response = new HashMap<>();

        // 前端只有一个输入框，值仍走 username 字段，这里两种都认：
        // 学生用学号、访客用手机号、管理员和门卫用用户名，输哪个都能登进来。
        String account = loginUser.getUsername() == null ? null : loginUser.getUsername().trim();
        if (isBlank(account)) {
            return fail(response, "请输入学号或手机号");
        }
        Optional<User> userOptional = userRepository.findByUsername(account);
        if (userOptional.isEmpty()) {
            userOptional = userRepository.findByPhone(account);
        }

        if (userOptional.isEmpty()) {
            return fail(response, "账号不存在");
        }

        User user = userOptional.get();
        if (!passwordMatches(loginUser.getPassword(), user.getPassword())) {
            return fail(response, "密码错误");
        }
        if ("DISABLED".equals(user.getStatus())) {
            return fail(response, "账号已被禁用，请联系管理员");
        }

        // 历史遗留的明文密码，登录成功后顺手升级成 BCrypt，下次就走加密比对了
        if (!isBcrypt(user.getPassword())) {
            user.setPassword(passwordEncoder.encode(loginUser.getPassword()));
            userRepository.save(user);
        }

        response.put("status", "success");
        response.put("role", user.getRole());
        response.put("username", user.getUsername());
        response.put("realName", user.getRealName());
        response.put("building", user.getBuilding());
        response.put("roomNumber", user.getRoomNumber());
        response.put("token", tokenStore.issue(user.getUsername()));
        return response;
    }

    // ---------------- 自助注册 ----------------

    @PostMapping("/register")
    public Map<String, Object> register(@RequestBody RegisterRequest req) {
        Map<String, Object> response = new HashMap<>();

        if (isBlank(req.getPassword())) {
            return fail(response, "密码不能为空");
        }
        if (req.getPassword().trim().length() < 6) {
            return fail(response, "密码至少 6 位");
        }

        // 账号名不再由用户自己起：访客用手机号，受访人用学号/工号，
        // 两者都是登录凭据，各自在下面的分支里生成。
        String role = isBlank(req.getRole()) ? "VISITOR" : req.getRole();
        if ("VISITOR".equals(role)) {
            return registerVisitor(req, response);
        }
        if ("HOST".equals(role)) {
            return registerHost(req, response);
        }
        // 门卫有核销通行权限、管理员有全量权限，都不能自助注册
        return fail(response, "该角色不开放注册，请联系管理员开通账号");
    }

    /** 访客注册：手机号即账号名 */
    private Map<String, Object> registerVisitor(RegisterRequest req, Map<String, Object> response) {
        String phoneError = checkPhone(req.getPhone());
        if (phoneError != null) {
            return fail(response, phoneError);
        }

        String username = req.getPhone().trim();
        if (userRepository.findByUsername(username).isPresent()) {
            return fail(response, "该手机号已被注册");
        }

        User user = new User();
        user.setUsername(username);
        user.setPassword(passwordEncoder.encode(req.getPassword()));
        user.setRole("VISITOR");
        user.setRealName(req.getRealName());
        user.setPhone(username);
        user.setStatus("ACTIVE");
        userRepository.save(user);
        return ok(response, "注册成功");
    }

    /** 受访人注册：必须能在名册里对上号，账号名取学号/工号，住处由名册写入，本人填不了 */
    private Map<String, Object> registerHost(RegisterRequest req, Map<String, Object> response) {
        if (isBlank(req.getCode()) || isBlank(req.getRealName())) {
            return fail(response, "请填写学号/工号与姓名");
        }
        String phoneError = checkPhone(req.getPhone());
        if (phoneError != null) {
            return fail(response, phoneError);
        }

        PersonnelRoster roster = rosterRepository.findByCode(req.getCode().trim()).orElse(null);
        if (roster == null) {
            return fail(response, "编号不存在，请联系管理员");
        }
        if (!roster.getName().equals(req.getRealName().trim())) {
            return fail(response, "编号与姓名不匹配");
        }
        if (Boolean.TRUE.equals(roster.getRegistered())) {
            return fail(response, "该编号已注册，请直接登录");
        }

        String username = req.getCode().trim();
        if (userRepository.findByUsername(username).isPresent()) {
            return fail(response, "该学号/工号已被注册");
        }

        User user = new User();
        user.setUsername(username);
        user.setPassword(passwordEncoder.encode(req.getPassword()));
        user.setRole("HOST");
        user.setRealName(roster.getName());
        user.setPhone(req.getPhone().trim());
        user.setStatus("ACTIVE");
        user.setBuilding(roster.getBuilding());
        user.setRoomNumber(roster.getRoom());
        userRepository.save(user);

        roster.setRegistered(true);
        // 记下账号名，访客端选人时才知道预约该投给谁
        roster.setUsername(user.getUsername());
        rosterRepository.save(roster);

        return ok(response, "注册成功");
    }

    // ---------------- 管理员账号管理 ----------------

    /** 管理员创建门卫 / 管理员账号 */
    @PostMapping("/create")
    @RequireRole("ADMIN")
    public Map<String, Object> create(@RequestBody RegisterRequest req, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();

        if (isBlank(req.getUsername()) || isBlank(req.getPassword()) || isBlank(req.getRole())) {
            return fail(response, "用户名、密码、角色都不能为空");
        }
        if (req.getPassword().trim().length() < 6) {
            return fail(response, "密码至少 6 位");
        }
        if (!"GUARD".equals(req.getRole()) && !"ADMIN".equals(req.getRole())) {
            return fail(response, "只能创建门卫或管理员账号");
        }
        if (userRepository.findByUsername(req.getUsername()).isPresent()) {
            return fail(response, "用户名已存在");
        }

        User user = new User();
        user.setUsername(req.getUsername());
        user.setPassword(passwordEncoder.encode(req.getPassword()));
        user.setRole(req.getRole());
        user.setRealName(req.getRealName());
        user.setPhone(req.getPhone());
        user.setStatus("ACTIVE");
        userRepository.save(user);
        opLogger.log("USER_CREATE", null, me(request).getUsername(),
                "新建" + req.getRole() + "账号 " + req.getUsername()
                        + (isBlank(req.getRealName()) ? "" : "（" + req.getRealName() + "）"));
        return ok(response, "账号创建成功");
    }

    /** 账号列表，可按角色筛 */
    @GetMapping("/list")
    @RequireRole("ADMIN")
    public List<User> list(@RequestParam(required = false) String role) {
        List<User> users = isBlank(role) ? userRepository.findAll() : userRepository.findByRole(role);
        // 密码不外传
        users.forEach(u -> u.setPassword(null));
        return users;
    }

    /** 封禁 / 解封账号 */
    @PostMapping("/toggle-status")
    @RequireRole("ADMIN")
    public Map<String, Object> toggleStatus(@RequestParam String username, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        User user = userRepository.findByUsername(username).orElse(null);
        if (user == null) {
            return fail(response, "账号不存在");
        }
        boolean disable = !"DISABLED".equals(user.getStatus());
        user.setStatus(disable ? "DISABLED" : "ACTIVE");
        userRepository.save(user);
        if (disable) {
            tokenStore.revoke(username); // 封禁后已签发的 token 立刻失效
        }
        opLogger.log(disable ? "USER_DISABLE" : "USER_ENABLE", null, me(request).getUsername(),
                (disable ? "封禁" : "解封") + "账号 " + username);
        return ok(response, disable ? "账号已封禁" : "账号已解封");
    }

    /** 管理员重置任意账号的密码。重置后旧 token 立刻失效，对方得用新密码重新登录 */
    @PostMapping("/reset-password")
    @RequireRole("ADMIN")
    public Map<String, Object> resetPassword(@RequestBody RegisterRequest req, HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        if (isBlank(req.getUsername()) || isBlank(req.getPassword())) {
            return fail(response, "账号和新密码不能为空");
        }
        if (req.getPassword().trim().length() < 6) {
            return fail(response, "密码至少 6 位");
        }
        User user = userRepository.findByUsername(req.getUsername().trim()).orElse(null);
        if (user == null) {
            return fail(response, "账号不存在");
        }
        user.setPassword(passwordEncoder.encode(req.getPassword()));
        userRepository.save(user);
        tokenStore.revoke(user.getUsername());
        opLogger.log("USER_RESET_PWD", null, me(request).getUsername(),
                "重置账号密码 " + user.getUsername());
        return ok(response, "密码已重置，该账号需要重新登录");
    }

    /** 本人修改密码。改完旧 token 立即吊销，前端要回登录页重新登录 */
    @PostMapping("/change-password")
    @RequireRole({})
    public Map<String, Object> changePassword(@RequestBody Map<String, String> body,
                                              HttpServletRequest request) {
        Map<String, Object> response = new HashMap<>();
        User user = me(request);
        String oldPwd = body.get("oldPassword");
        String newPwd = body.get("newPassword");
        if (isBlank(oldPwd) || isBlank(newPwd)) {
            return fail(response, "原密码和新密码都不能为空");
        }
        if (newPwd.trim().length() < 6) {
            return fail(response, "新密码至少 6 位");
        }
        if (!passwordMatches(oldPwd, user.getPassword())) {
            return fail(response, "原密码不正确");
        }
        // 新密码和原密码一样等于没改，拦掉
        if (passwordMatches(newPwd, user.getPassword())) {
            return fail(response, "新密码不能和原密码相同");
        }
        user.setPassword(passwordEncoder.encode(newPwd));
        userRepository.save(user);
        tokenStore.revoke(user.getUsername());
        opLogger.log("USER_CHANGE_PWD", null, user.getUsername(), "修改本人登录密码");
        return ok(response, "密码已修改，请重新登录");
    }

    /** 退出登录，服务端一并吊销当前 token */
    @PostMapping("/logout")
    @RequireRole({})
    public Map<String, Object> logout(HttpServletRequest request) {
        tokenStore.logout(request.getHeader("Authorization"));
        return ok(new HashMap<>(), "已退出登录");
    }

    // ---------------- 工具方法 ----------------

    private static final String PHONE_PATTERN = "^1[3-9]\\d{9}$";

    /**
     * 手机号既是登录凭据也是账号名，格式错了或重了都会让人登不进来，
     * 所以注册时卡死。返回 null 表示通过。
     */
    private String checkPhone(String phone) {
        if (isBlank(phone)) {
            return "请填写手机号";
        }
        String trimmed = phone.trim();
        if (!trimmed.matches(PHONE_PATTERN)) {
            return "手机号格式不正确";
        }
        if (userRepository.findByPhone(trimmed).isPresent()) {
            return "该手机号已被注册";
        }
        return null;
    }

    /** 兼容历史明文密码：是 BCrypt 就比对哈希，否则直接比字符串 */
    private boolean passwordMatches(String raw, String stored) {
        if (raw == null || stored == null) {
            return false;
        }
        return isBcrypt(stored) ? passwordEncoder.matches(raw, stored) : stored.equals(raw);
    }

    private boolean isBcrypt(String password) {
        return password != null
            && (password.startsWith("$2a$") || password.startsWith("$2b$") || password.startsWith("$2y$"));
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
