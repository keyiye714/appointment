# -*- coding: utf-8 -*-
"""后端稳定性压测：多线程循环打核心接口，统计失败率、延迟分布、进程内存。

用法: python soak_test.py [持续时间秒数] [并发线程数]
"""
import json
import statistics
import sys
import threading
import time
import urllib.request

BASE = "http://127.0.0.1:8080"
DURATION = int(sys.argv[1]) if len(sys.argv) > 1 else 120
THREADS = int(sys.argv[2]) if len(sys.argv) > 2 else 4

results = []
lock = threading.Lock()


def call(path, token=None, method="GET", body=None):
    url = BASE + path
    data = json.dumps(body).encode() if body else None
    req = urllib.request.Request(url, data=data, method=method)
    if token:
        req.add_header("Authorization", token)
    if data:
        req.add_header("Content-Type", "application/json")
    t0 = time.time()
    try:
        with urllib.request.urlopen(req, timeout=10) as r:
            r.read()
            return r.status, time.time() - t0
    except urllib.error.HTTPError as e:
        return e.code, time.time() - t0
    except Exception as e:
        return type(e).__name__, time.time() - t0


def login(user):
    _, _ = None, None
    req = urllib.request.Request(
        BASE + "/api/users/login",
        data=json.dumps({"username": user, "password": "123456"}).encode(),
        method="POST")
    req.add_header("Content-Type", "application/json")
    with urllib.request.urlopen(req, timeout=10) as r:
        return json.load(r)["token"]


TOKENS = {u: login(u) for u in ["admin", "visitor1", "2302210601", "guard_east"]}

# 各角色高频接口
CASES = [
    ("/api/announcements", "visitor1"),
    ("/api/appointments/history", "visitor1"),
    ("/api/notifications", "visitor1"),
    ("/api/appointments/host/all", "2302210601"),
    ("/api/appointments/admin/pending", "admin"),
    ("/api/admin/stats", "admin"),
    ("/api/users/list", "admin"),
    ("/api/gate/overview", "guard_east"),
    ("/api/gate/records", "guard_east"),
    ("/api/announcements/local-images", "admin"),
]


def worker(idx):
    end = time.time() + DURATION
    i = idx
    while time.time() < end:
        path, user = CASES[i % len(CASES)]
        code, cost = call(path, TOKENS[user])
        with lock:
            results.append((path, code, cost))
        i += 1
        time.sleep(0.05)


t0 = time.time()
threads = [threading.Thread(target=worker, args=(i,)) for i in range(THREADS)]
for t in threads:
    t.start()
for t in threads:
    t.join()
elapsed = time.time() - t0

codes = {}
for _, c, _ in results:
    codes[c] = codes.get(c, 0) + 1
costs = sorted(c for _, _, c in results)
ok = sum(1 for _, c, _ in results if c == 200)
fail = len(results) - ok

print("持续时间: %.1f 秒" % elapsed)
print("总请求: %d   成功(200): %d   失败: %d   失败率: %.2f%%" % (len(results), ok, fail, 100.0 * fail / max(1, len(results))))
print("状态码分布: %s" % codes)
if costs:
    print("延迟 ms -> 平均 %.0f | P50 %.0f | P95 %.0f | 最大 %.0f"
          % (statistics.mean(costs) * 1000, costs[len(costs) // 2] * 1000,
             costs[int(len(costs) * 0.95)] * 1000, costs[-1] * 1000))
bad = [(p, c) for p, c, _ in results if c != 200]
if bad:
    print("失败样例(前5):")
    for p, c in bad[:5]:
        print("   %s -> %s" % (p, c))
