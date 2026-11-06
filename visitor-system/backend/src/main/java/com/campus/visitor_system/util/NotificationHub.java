package com.campus.visitor_system.util;

import org.springframework.stereotype.Component;
import org.springframework.web.context.request.async.DeferredResult;

import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.CopyOnWriteArrayList;

/**
 * 消息长轮询。客户端发一个 /api/notifications/wait 挂着（最长 30 秒），
 * 有人给它写消息就立刻返回，客户端收到再拉一次列表——比 10 秒轮询快，也不用 WebSocket。
 * 返回的是空列表，只当"有动静了"的信号，内容还是走 GET /api/notifications。
 * ponytail: 进程内 Map，多实例部署要换成 Redis 发布订阅。
 */
@Component
public class NotificationHub {

    private final Map<String, List<DeferredResult<List<Object>>>> waiters = new ConcurrentHashMap<>();

    /** 挂一个请求，30 秒内没人叫醒就自动回空列表（客户端会重连） */
    public DeferredResult<List<Object>> register(String username) {
        DeferredResult<List<Object>> result = new DeferredResult<>(30_000L, List.of());
        List<DeferredResult<List<Object>>> list =
                waiters.computeIfAbsent(username, k -> new CopyOnWriteArrayList<>());
        list.add(result);
        // 正常返回、超时、客户端断开都会走到这里，必须清掉，否则越积越多
        result.onCompletion(() -> {
            list.remove(result);
            if (list.isEmpty()) {
                waiters.remove(username, list);
            }
        });
        return result;
    }

    /** 给某个收件人写消息后调一下，把挂着的请求全部放行 */
    public void wake(String receiver) {
        List<DeferredResult<List<Object>>> list = waiters.get(receiver);
        if (list == null) {
            return;
        }
        for (DeferredResult<List<Object>> r : list) {
            if (!r.isSetOrExpired()) {
                // 非空数组 = 有动静；超时返回的是空数组，客户端据此区分
                r.setResult(List.of(Map.of("signal", "new")));
            }
        }
    }
}
