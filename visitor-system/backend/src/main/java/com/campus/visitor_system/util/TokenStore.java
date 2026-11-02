package com.campus.visitor_system.util;

import org.springframework.stereotype.Component;

import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

/**
 * 登录态存储。登录成功后签发 token，客户端后续请求带 Authorization 头。
 * 放在内存里，服务重启即失效——毕设够用，要持久化再换 Redis。
 * 12 小时过期；退出登录或改密会立刻吊销。
 */
@Component
public class TokenStore {

    private static final long TTL_MILLIS = 12L * 60 * 60 * 1000;

    private static class Session {
        final String username;
        final long expiresAt;

        Session(String username, long expiresAt) {
            this.username = username;
            this.expiresAt = expiresAt;
        }
    }

    private final Map<String, Session> tokenToUser = new ConcurrentHashMap<>();
    private final Map<String, String> userToToken = new ConcurrentHashMap<>();

    /** 签发新 token，同一账号重复登录会顶掉旧 token */
    public String issue(String username) {
        revoke(username);
        String token = UUID.randomUUID().toString().replace("-", "");
        tokenToUser.put(token, new Session(username, System.currentTimeMillis() + TTL_MILLIS));
        userToToken.put(username, token);
        return token;
    }

    /** 由 token 反查用户名，查不到或已过期返回 null */
    public String resolve(String token) {
        if (token == null) {
            return null;
        }
        Session session = tokenToUser.get(token);
        if (session == null) {
            return null;
        }
        if (session.expiresAt < System.currentTimeMillis()) {
            tokenToUser.remove(token);
            userToToken.remove(session.username, token);
            return null;
        }
        return session.username;
    }

    /** 退出登录：只吊销这一枚 token */
    public void logout(String token) {
        if (token == null) {
            return;
        }
        Session session = tokenToUser.remove(token);
        if (session != null) {
            userToToken.remove(session.username, token);
        }
    }

    public void revoke(String username) {
        String old = userToToken.remove(username);
        if (old != null) {
            tokenToUser.remove(old);
        }
    }
}
