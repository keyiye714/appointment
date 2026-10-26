# -*- coding: utf-8 -*-
"""造一条已审批通过的预约，打印当前 6 位动态码，供门岗核销实测用。"""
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
            return r.status, json.loads(r.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        return e.code, e.read()


def login(u, p):
    st, r = call("POST", "/api/users/login", {"username": u, "password": p})
    assert r.get("status") == "success", r
    return r["token"]


vt = login("visitor1", "123456")
at = login("admin", "123456")

st, rooms = call("GET", "/api/roster/rooms?building=A%E6%A0%8B", token=vt)
host = rooms[0]
ht = login(host["username"], "123456")

day = (date.today() + timedelta(days=1)).isoformat()
start = random.randint(8, 14)
st, app = call("POST", "/api/appointments/apply", {
    "hostUsername": host["username"], "areaId": 1, "visitDate": day,
    "visitTimeStart": "%02d:00" % start, "visitTimeEnd": "%02d:00" % (start + 1),
    "visitReason": "门岗核销实测",
}, token=vt)
assert st == 200, app
aid = app["id"]
call("POST", "/api/appointments/host/confirm/%d" % aid, token=ht)
st, r = call("POST", "/api/appointments/admin/approve/%d" % aid, token=at)
assert r.get("status") == "success", r

st, cred = call("GET", "/api/appointments/credential/%d" % aid, token=vt)
print("APPT=%d CODE=%s LEFT=%s" % (aid, cred["code"], cred["secondsLeft"]))
