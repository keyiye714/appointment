"""验证二维码接口：生成的图能不能真的扫出那 6 位动态码。"""
import json
import random
import urllib.request
import urllib.error
from datetime import date, timedelta

B = "http://localhost:8080"


def call(method, path, data=None, token=None, raw=False):
    body = json.dumps(data, ensure_ascii=False).encode("utf-8") if data is not None else None
    req = urllib.request.Request(B + path, data=body, method=method)
    req.add_header("Content-Type", "application/json; charset=utf-8")
    if token:
        req.add_header("Authorization", token)
    try:
        with urllib.request.urlopen(req) as r:
            b = r.read()
            return r.status, (b if raw else json.loads(b.decode("utf-8")))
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

# 造一条走到 APPROVED 的预约。时段随机，免得跟库里已有的撞上
day = (date.today() + timedelta(days=1)).isoformat()
start = random.randint(8, 14)
st, app = call("POST", "/api/appointments/apply", {
    "hostUsername": host["username"], "areaId": 1, "visitDate": day,
    "visitTimeStart": "%02d:00" % start, "visitTimeEnd": "%02d:00" % (start + 1),
    "visitReason": "二维码验证",
}, token=vt)
assert st == 200, app
aid = app["id"]
call("POST", "/api/appointments/host/confirm/%d" % aid, token=ht)
st, r = call("POST", "/api/appointments/admin/approve/%d" % aid, token=at)
assert r.get("status") == "success", r
print("预约 #%d 已审批通过" % aid)

st, cred = call("GET", "/api/appointments/credential/%d" % aid, token=vt)
code = cred["code"]
print("当前动态码 = %s（剩余 %s 秒）" % (code, cred["secondsLeft"]))

st, png = call("GET", "/api/appointments/credential/%d/qrcode" % aid, token=vt, raw=True)
print("二维码: HTTP %s, %d 字节, 魔数=%r" % (st, len(png), png[:4]))
assert st == 200 and png[:4] == b"\x89PNG", "二维码接口没返回 PNG"
with open("qr.png", "wb") as f:
    f.write(png)

st, _ = call("GET", "/api/appointments/credential/%d/qrcode" % aid, token=at, raw=True)
print("管理员拿访客的二维码（应 403）: HTTP %s" % st)
assert st == 403, "越权竟然拿到了二维码"

st, _ = call("GET", "/api/appointments/credential/%d/qrcode" % aid, raw=True)
print("不带 token（应 401）: HTTP %s" % st)

print("EXPECT=%s" % code)
