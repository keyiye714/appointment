package com.campus.visitor_system.config;

import com.campus.visitor_system.entity.User;
import com.campus.visitor_system.repository.UserRepository;
import com.campus.visitor_system.util.TokenStore;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;
import org.springframework.web.method.HandlerMethod;
import org.springframework.web.servlet.HandlerInterceptor;

import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.List;

/**
 * 登录态与角色校验。原来 SecurityConfig 是 permitAll 且登录不发 token，
 * 任何人直接 POST /api/appointments/approve/1 就能审批通过，这里堵上。
 */
@Component
public class AuthInterceptor implements HandlerInterceptor {

    @Autowired
    private TokenStore tokenStore;

    @Autowired
    private UserRepository userRepository;

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler)
            throws Exception {

        // 静态资源等非 Controller 请求直接放行
        if (!(handler instanceof HandlerMethod handlerMethod)) {
            return true;
        }

        RequireRole need = handlerMethod.getMethodAnnotation(RequireRole.class);
        if (need == null) {
            need = handlerMethod.getBeanType().getAnnotation(RequireRole.class);
        }
        // 没标注 = 公开接口（登录、注册）
        if (need == null) {
            return true;
        }

        String username = tokenStore.resolve(request.getHeader("Authorization"));
        if (username == null) {
            return reject(response, 401, "未登录或登录已过期");
        }

        User user = userRepository.findByUsername(username).orElse(null);
        if (user == null) {
            return reject(response, 401, "账号不存在");
        }
        if ("DISABLED".equals(user.getStatus())) {
            return reject(response, 403, "账号已被禁用，请联系管理员");
        }

        List<String> allowed = Arrays.asList(need.value());
        if (!allowed.isEmpty() && !allowed.contains(user.getRole())) {
            return reject(response, 403, "当前角色无权访问该接口");
        }

        // 交给 Controller 用，省得再查一次库
        request.setAttribute("currentUser", user);
        return true;
    }

    private boolean reject(HttpServletResponse response, int code, String message) throws Exception {
        response.setStatus(code);
        response.setCharacterEncoding(StandardCharsets.UTF_8.name());
        response.setContentType("application/json;charset=UTF-8");
        response.getWriter().write("{\"status\":\"fail\",\"message\":\"" + message + "\"}");
        return false;
    }
}
