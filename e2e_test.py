"""校园访客系统端到端冒烟测试。直接打 HTTP 接口，不依赖鸿蒙端。"""
import json
import random
import urllib.request
import urllib.error

B = "http://localhost:8080"
import datetime
D1 = (datetime.date.today() + datetime.timedelta(days=1)).isoformat()
D2 = (datetime.date.today() + datetime.timedelta(days=2)).isoformat()
D3 = (datetime.date.today() + datetime.timedelta(days=3)).isoformat()


def call(method, path, data=None, token=None):
    body = json.dumps(data, ensure_ascii=False).encode("utf-8") if data is not None else None
    req = urllib.request.Request(B + path, data=body, method=method)
    req.add_header("Content-Type", "application/json; charset=utf-8")
    if token:
        req.add_header("Authorization", token)
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read().decode("utf-8")
            return r.status, (json.loads(raw) if raw else None)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode("utf-8", "replace")


def login(u, p):
    st, r = call("POST", "/api/users/login", {"username": u, "password": p})
    assert st == 200 and r.get("status") == "success", f"登录失败 {u}: {st} {r}"
    return r["token"], r


def step(title):
    print("\n" + "=" * 60)
    print(title)
    print("=" * 60)


# ---------------------------------------------------------------- 访客
step("1. 访客提交预约")
vt, vinfo = login("visitor1", "123456")
print("登录:", vinfo["realName"], vinfo["role"])

st, rooms = call("GET", "/api/roster/rooms?building=A%E6%A0%8B", token=vt)
host = rooms[0]
print(f"选中受访人: {host['name']} ({host['building']} {host['room']}) 账号={host['username']}")

st, app = call("POST", "/api/appointments/apply", {
    "hostUsername": host["username"],
    "areaId": 1,
    "visitDate": D1,
    "visitTimeStart": "14:00",
    "visitTimeEnd": "16:00",
    "visitReason": "毕业设计演示",
}, token=vt)
assert st == 200, f"提交失败: {st} {app}"
app_id = app["id"]
print(f"预约 #{app_id} 状态={app['status']} 受访人={app['hostName']} 访客={app['visitorName']}")
assert app["status"] == "PENDING_HOST"

step("1b. 校验是否拦得住")
for name, payload in [
    ("结束时间晚于 17:30", {"hostUsername": host["username"], "areaId": 1, "visitDate": D1,
                        "visitTimeStart": "17:00", "visitTimeEnd": "18:30", "visitReason": "测试"}),
    ("受访人不存在", {"hostUsername": "9999999", "areaId": 1, "visitDate": D1,
                  "visitTimeStart": "14:00", "visitTimeEnd": "16:00", "visitReason": "测试"}),
    ("区域不可用", {"hostUsername": host["username"], "areaId": 999, "visitDate": D1,
                "visitTimeStart": "14:00", "visitTimeEnd": "16:00", "visitReason": "测试"}),
    ("只提前 1 小时", {"hostUsername": host["username"], "areaId": 1, "visitDate": D1,
                  "visitTimeStart": "11:30", "visitTimeEnd": "12:30", "visitReason": "测试"}),
    ("同一天时段重叠", {"hostUsername": host["username"], "areaId": 1, "visitDate": D1,
                  "visitTimeStart": "15:00", "visitTimeEnd": "16:30", "visitReason": "测试"}),
]:
    st, r = call("POST", "/api/appointments/apply", payload, token=vt)
    print(f"  [{st}] {name}: {r}")

step("1c. 访客此时取通行码（未审批，应被拒）")
st, r = call("GET", f"/api/appointments/credential/{app_id}", token=vt)
print(f"  [{st}] {r}")

# ---------------------------------------------------------------- 受访人
step("2. 受访人确认")
ht, _ = login(host["username"], "123456")
st, pend = call("GET", "/api/appointments/host/pending", token=ht)
print(f"待我确认: {len(pend)} 条 -> {[p['id'] for p in pend]}")
assert any(p["id"] == app_id for p in pend), "受访人没收到这条预约！"

st, r = call("POST", f"/api/appointments/host/confirm/{app_id}", token=ht)
print(f"  [{st}] {r}")
assert r.get("status") == "success"

st, r = call("POST", f"/api/appointments/host/confirm/{app_id}", token=ht)
print(f"  重复确认: [{st}] {r}")

# ---------------------------------------------------------------- 管理员
step("3. 管理员审批")
at, _ = login("admin", "123456")
st, pend = call("GET", "/api/appointments/admin/pending", token=at)
print(f"待审批: {len(pend)} 条 -> {[p['id'] for p in pend]}")
assert any(p["id"] == app_id for p in pend), "管理员没收到这条预约！"

st, r = call("POST", f"/api/appointments/admin/approve/{app_id}", token=at)
print(f"  [{st}] {r}")
assert r.get("status") == "success"

# 凭证只在来访当天有效——模拟「到访日当天到了」：把这条预约切到今天（仅测试辅助）
import subprocess
subprocess.run(["D:/mysql/bin/mysql.exe", "-uroot", "-p123456", "-D", "campus_visitor", "-e",
    f"UPDATE appointments SET visit_date=CURDATE(), visit_time_start=SEC_TO_TIME(TIME_TO_SEC(NOW())-60), visit_time_end=SEC_TO_TIME(TIME_TO_SEC(NOW())+5400) WHERE id={app_id};"],
    capture_output=True)
print("  (测试辅助)预约已切到今天，验证凭证/核销")

step("3b. 访客取动态通行码")
st, cred = call("GET", f"/api/appointments/credential/{app_id}", token=vt)
print(f"  [{st}] code={cred.get('code')} 剩余 {cred.get('secondsLeft')} 秒")
code = cred["code"]
assert code and len(code) == 6

st, cred2 = call("GET", f"/api/appointments/credential/{app_id}", token=vt)
print(f"  再取一次（60 秒内应相同）: {cred2.get('code')}  {'一致' if cred2.get('code') == code else '不一致!'}")

# ---------------------------------------------------------------- 门卫
step("4. 门卫核销")
gt, _ = login("guard_east", "123456")

st, r = call("POST", "/api/gate/verify", {"code": "000000", "action": "ENTRY", "gateName": "东门岗"}, token=gt)
print(f"  错误码: [{st}] {r}")

st, r = call("POST", "/api/gate/verify", {"code": code, "action": "ENTRY", "gateName": "东门岗"}, token=gt)
print(f"  进校: [{st}] {r}")
assert r.get("status") == "success", "进校失败"

st, r = call("POST", "/api/gate/verify", {"code": code, "action": "ENTRY", "gateName": "东门岗"}, token=gt)
print(f"  重复进校: [{st}] {r}")
assert r.get("status") == "fail"

st, ov = call("GET", "/api/gate/overview", token=gt)
print(f"  概览: 校内 {ov['insideCount']} 人 / 超时 {ov['overdueCount']} 人")

st, r = call("POST", "/api/gate/verify", {"code": code, "action": "EXIT", "gateName": "东门岗"}, token=gt)
print(f"  离校: [{st}] {r}")
assert r.get("status") == "success", "离校失败"

st, r = call("POST", "/api/gate/verify", {"code": code, "action": "EXIT", "gateName": "东门岗"}, token=gt)
print(f"  重复离校: [{st}] {r}")

# ---------------------------------------------------------------- 权限
step("5. 越权访问")
st, r = call("GET", "/api/appointments/admin/pending", token=vt)
print(f"  访客看管理员待审批: [{st}] {r}")
st, r = call("POST", "/api/areas", {"name": "访客偷加的区域", "sortOrder": "9"}, token=vt)
print(f"  访客建区域: [{st}] {r}")
st, r = call("GET", "/api/areas/all", token=vt)
print(f"  访客看全部区域: [{st}] {r}")
st, r = call("GET", "/api/areas", token="fake-token-abc")
print(f"  伪造 token: [{st}] {r}")

# ---------------------------------------------------------------- 区域 CRUD
step("6. 区域增删改")
st, r = call("POST", "/api/areas", {"name": "体育馆", "sortOrder": "6"}, token=at)
print(f"  新增: [{st}] {r}")
st, all_areas = call("GET", "/api/areas/all", token=at)
new_area = [a for a in all_areas if a["name"] == "体育馆"][0]
print(f"  当前区域: {[a['name'] for a in all_areas]}")

st, r = call("PUT", f"/api/areas/{new_area['id']}", {"name": "体育馆", "enabled": "false", "sortOrder": "6"}, token=at)
print(f"  停用: [{st}] {r}")
st, pub = call("GET", "/api/areas", token=vt)
print(f"  访客端可见区域（应无体育馆）: {[a['name'] for a in pub]}")

st, r = call("DELETE", f"/api/areas/{new_area['id']}", token=at)
print(f"  删除: [{st}] {r}")

st, r = call("DELETE", "/api/areas/1", token=at)
print(f"  删除已被预约引用的区域: [{st}] {r}")

# ---------------------------------------------------------------- 工单 / 定时
step("7. 异常工单与离校管控")
st, r = call("POST", "/api/gate/exception", {"description": "有人尾随进校，已拦下"}, token=gt)
print(f"  门岗上报: [{st}] {r}")
st, tk = call("GET", "/api/admin/exceptions", token=at)
print(f"  工单数: {len(tk)} -> {[(t['id'], t['type'], t['status']) for t in tk]}")
if tk:
    st, r = call("POST", f"/api/admin/exceptions/handle/{tk[0]['id']}", {"note": "已核实，加强巡查"}, token=at)
    print(f"  处理: [{st}] {r}")

st, r = call("POST", "/api/admin/run-schedule?task=remind", token=at)
print(f"  手动跑 17:30 提醒: [{st}] {r}")
st, r = call("POST", "/api/admin/run-schedule?task=overdue", token=at)
print(f"  手动跑 18:00 超时判定: [{st}] {r}")

step("8. 受访人拒绝 -> 自动开工单")
st, app2 = call("POST", "/api/appointments/apply", {
    "hostUsername": host["username"], "areaId": 2, "visitDate": D2,
    "visitTimeStart": "10:00", "visitTimeEnd": "11:00", "visitReason": "推销",
}, token=vt)
print(f"  新预约 #{app2['id']} 状态={app2['status']}")
st, r = call("POST", f"/api/appointments/host/reject/{app2['id']}", {"reason": "不认识此人"}, token=ht)
print(f"  受访人拒绝: [{st}] {r}")
st, tk2 = call("GET", "/api/admin/exceptions", token=at)
rej = [t for t in tk2 if t["appointmentId"] == app2["id"]]
print(f"  自动生成的工单: {[(t['id'], t['type']) for t in rej]}")
assert rej, "拒绝后没生成工单！"

step("9. 消息通知")
st, notes = call("GET", "/api/notifications", token=vt)
print(f"  访客收到 {len(notes)} 条:")
for n in notes[:5]:
    print(f"    - {n['title']}: {n['content']}")

step("10. 黑名单")
st, r = call("POST", "/api/appointments/apply", {
    "hostUsername": host["username"], "areaId": 1, "visitDate": D3,
    "visitTimeStart": "10:00", "visitTimeEnd": "11:00",
    "visitReason": "测试黑名单", "visitorPhone": "13700000001",
}, token=vt)
print(f"  正常手机号: [{st}] {r if st != 200 else '预约成功 #' + str(r['id'])}")

step("11. 登录方式：学号 / 手机号 / 用户名 都能进")
for label, account, want_role in [
    ("访客用手机号", "13700000001", "VISITOR"),
    ("学生用学号", "2302210601", "HOST"),
    ("学生用手机号", "13700000011", "HOST"),
    ("管理员用用户名", "admin", "ADMIN"),
    ("门卫用手机号", "13900000001", "GUARD"),
]:
    st, r = call("POST", "/api/users/login", {"username": account, "password": "123456"})
    print(f"  {label} [{account}]: [{st}] {r.get('realName')} / {r.get('role')} / 账号={r.get('username')}")
    assert r.get("status") == "success" and r.get("role") == want_role, f"{label} 登录失败: {r}"

step("12. 自助注册：手机号即账号名")
new_phone = "136" + "".join(random.choice("0123456789") for _ in range(8))
st, r = call("POST", "/api/users/register",
             {"role": "VISITOR", "password": "123456", "realName": "新访客", "phone": new_phone})
print(f"  访客注册 [{new_phone}]: [{st}] {r}")
assert r.get("status") == "success", "访客注册失败"

st, r = call("POST", "/api/users/login", {"username": new_phone, "password": "123456"})
print(f"  用手机号登录新账号: [{st}] {r.get('realName')} / 账号={r.get('username')}")
assert r.get("status") == "success" and r.get("username") == new_phone, "新账号没以手机号为账号名"

st, r = call("POST", "/api/users/register",
             {"role": "VISITOR", "password": "123456", "realName": "重复", "phone": new_phone})
print(f"  重复手机号注册: [{st}] {r}")
assert r.get("status") == "fail", "重复手机号竟然注册成功了"

st, r = call("POST", "/api/users/register",
             {"role": "VISITOR", "password": "123456", "realName": "格式错", "phone": "12345"})
print(f"  手机号格式不对: [{st}] {r}")
assert r.get("status") == "fail", "非法手机号竟然注册成功了"

st, r = call("POST", "/api/users/register",
             {"role": "HOST", "password": "123456", "realName": "王小明",
              "phone": "13600002222", "code": "2302210603"})
print(f"  学生注册（名册编号已被占用）: [{st}] {r}")
assert r.get("status") == "fail", "已注册的编号竟然还能再注册"

st, r = call("POST", "/api/users/register",
             {"role": "HOST", "password": "123456", "realName": "查无此人",
              "phone": "13600003333", "code": "9999999"})
print(f"  学生注册（编号不在名册里）: [{st}] {r}")
assert r.get("status") == "fail", "名册里没有的编号竟然注册成功了"

print("\n" + "=" * 60)
print("全部通过")
print("=" * 60)
