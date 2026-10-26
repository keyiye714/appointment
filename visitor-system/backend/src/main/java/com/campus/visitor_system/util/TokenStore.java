package com.campus.visitor_system.util;

import org.springframework.stereotype.Component;

import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

/**
 * 登录态存储。登录成功后签发 token，客户端后续请求带 Authorization 头。
 * 放在内存里，服务重启即失效——毕设够用，要持久化再换 Redis。
 */
@Component
public class TokenStore {

    private final Map<String, String> tokenToUser = new ConcurrentHashMap<>();
    private final Map<String, String> userToToken = new ConcurrentHashMap<>();

    /** 签发新 token，同一账号重复登录会顶掉旧 token */
    public String issue(String username) {
        revoke(username);
        String token = UUID.randomUUID().toString().replace("-", "");
        tokenToUser.put(token, username);
        userToToken.put(username, token);
        return token;
    }

    /** 由 token 反查用户名，查不到返回 null */
    public String resolve(String token) {
        return token == null ? null : tokenToUser.get(token);
    }

    public void revoke(String username) {
        String old = userToToken.remove(username);
        if (old != null) {
            tokenToUser.remove(old);
        }
    }
}
