# -*- coding: utf-8 -*-
"""造两类管理员通知：受访人确认、受访人拒绝。
不登录 admin —— 登录会把模拟器里的管理员会话顶掉。"""
import json, random, urllib.request, urllib.error
from datetime import date, timedelta

B = "http://localhost:8080"


def call(method, path, data=None, token=None):
    body = json.dumps(data, ensure_ascii=False).encode("utf-8") if data is not None else None
    req = urllib.request.Request(B + path, data=body, method=method)
    req.add_header("Content-Type", "application/json; charset=utf-8")
    if token:
        req.add_header("Authorization", token)
    try:
        with urllib.request.urlopen(req) as r:
            return json.loads(r.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        return {"HTTP": e.code, "body": e.read().decode("utf-8", "replace")}


def login(u, p):
    r = call("POST", "/api/users/login", {"username": u, "password": p})
    assert "token" in r, r
    return r["token"]


vt = login("visitor1", "123456")
rooms = call("GET", "/api/roster/rooms?building=A%E6%A0%8B", token=vt)
# 名册里的人不一定都注册过账号，没 username 的约不到
host = next(r for r in rooms if r.get("username"))
print("用受访人 =", host["name"], host["username"])
ht = login(host["username"], "123456")

day = (date.today() + timedelta(days=1)).isoformat()


def apply(n):
    s = random.randint(8, 14)
    r = call("POST", "/api/appointments/apply", {
        "hostUsername": host["username"], "areaId": 1, "visitDate": day,
        "visitTimeStart": "%02d:00" % s, "visitTimeEnd": "%02d:00" % (s + 1),
        "visitReason": "通知联调%d" % n,
    }, token=vt)
    assert "id" in r, r
    return r["id"]


a1 = apply(1)
print("预约A", a1, "受访人确认 ->", call("POST", "/api/appointments/host/confirm/%d" % a1, token=ht))
a2 = apply(2)
print("预约B", a2, "受访人拒绝 ->",
      call("POST", "/api/appointments/host/reject/%d" % a2, {"reason": "不认识此人"}, token=ht))
