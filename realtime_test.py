# -*- coding: utf-8 -*-
"""验证：消息长轮询实时性 + 预约记录删除 + 消息已读/未读切换。"""
import json, threading, time, random, urllib.request, urllib.error
from datetime import date, timedelta

B = "http://localhost:8080"


def call(method, path, data=None, token=None, timeout=45):
    body = json.dumps(data, ensure_ascii=False).encode("utf-8") if data is not None else None
    req = urllib.request.Request(B + path, data=body, method=method)
    req.add_header("Content-Type", "application/json; charset=utf-8")
    if token:
        req.add_header("Authorization", token)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return json.loads(r.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        return {"HTTP": e.code, "body": e.read().decode("utf-8", "replace")}


def login(u, p):
    r = call("POST", "/api/users/login", {"username": u, "password": p})
    assert "token" in r, r
    return r["token"]


vt = login("visitor1", "123456")
rooms = call("GET", "/api/roster/rooms?building=A%E6%A0%8B", token=vt)
host = next(r for r in rooms if r.get("username"))
ht = login(host["username"], "123456")
day = (date.today() + timedelta(days=1)).isoformat()

# ---------- 1. 长轮询：挂起期间产生消息，应当在 1 秒内返回 ----------
# 同一天只能有一条有效预约，换几天试到能建为止
applied = None
for d in range(3, 25):
    day = (date.today() + timedelta(days=d)).isoformat()
    applied = call("POST", "/api/appointments/apply", {
        "hostUsername": host["username"], "areaId": 1, "visitDate": day,
        "visitTimeStart": "10:00", "visitTimeEnd": "11:00",
        "visitReason": "实时联调",
    }, token=vt)
    if "id" in applied:
        break
print("建预约:", applied)
aid = applied["id"]

box = {}


def waiter():
    t0 = time.time()
    r = call("GET", "/api/notifications/wait", token=vt, timeout=45)
    box["elapsed"] = time.time() - t0
    box["body"] = r


th = threading.Thread(target=waiter)
th.start()
time.sleep(2)
t_confirm = time.time()
call("POST", "/api/appointments/host/confirm/%d" % aid, {}, token=ht)
th.join()
print("长轮询: 返回耗时 %.1f 秒，内容 %s" % (box["elapsed"], json.dumps(box["body"], ensure_ascii=False)))
assert box["elapsed"] < 5, "长轮询没有实时返回"
assert isinstance(box["body"], list) and box["body"], "长轮询返回空（没被叫醒）"

# ---------- 2. 删除：进行中的不能删，取消后可以删 ----------
deny = call("DELETE", "/api/appointments/%d" % aid, token=vt)
print("删进行中:", deny)
assert "fail" in json.dumps(deny, ensure_ascii=False)

call("POST", "/api/appointments/cancel/%d" % aid, {}, token=vt)
ok = call("DELETE", "/api/appointments/%d" % aid, token=vt)
print("取消后删除:", ok)
assert ok.get("status") == "success", ok

hist = call("GET", "/api/appointments/history", token=vt)
assert all(a["id"] != aid for a in hist), "删掉的记录还在列表里"
print("列表条数:", len(hist))

# ---------- 3. 已读 / 未读切换 ----------
notes = call("GET", "/api/notifications", token=vt)
assert notes, "没有消息"
nid = notes[0]["id"]
call("POST", "/api/notifications/read/%d" % nid, {}, token=vt)
assert [n for n in call("GET", "/api/notifications", token=vt) if n["id"] == nid][0]["read"] is True
call("POST", "/api/notifications/unread/%d" % nid, {}, token=vt)
assert [n for n in call("GET", "/api/notifications", token=vt) if n["id"] == nid][0]["read"] is False
print("已读/未读切换: OK")

print("\n全部通过")
