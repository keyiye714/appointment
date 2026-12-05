-- ===============================================================
-- 演示数据补充（seed_demo.sql）
-- 目的：任何一个种子账号登录进去，都能立刻看到数据，不用先手工造。
--   admin            → 待审批、异常工单、黑名单、公告、统计曲线
--   guard_east/west  → 校内人员、今日进出、超时未离校、核销流水
--   visitor1 / 我是访客 → 各状态预约单，含「今天可出示通行码」的单
--   17 个受访人账号   → 每人都有「待我确认」「今日访客」「历史访客」
--
-- 写法约定：
--   1) 全部固定主键 + INSERT IGNORE，反复启动不会插重；
--   2) 日期一律用 CURDATE() 相对推算，换机器重建库时仍是「最近的数据」；
--   3) 不动 seed.sql 已有的 2101-2106 / 2201-2202 / 2301 / 9001-9003。
-- ===============================================================

-- ---------------------------------------------------------------
-- 一、每个受访人 3 条预约
--   3100+n  待受访人确认（+2 天）
--   3200+n  已通过，来访日=今天（可出示通行码、可被门卫核销）
--   3300+n  已完成（-3 天，带进出记录）
-- n 就是 personnel_roster.id（1~17 连续），所以主键稳定、可重复执行。
-- ---------------------------------------------------------------
INSERT IGNORE INTO appointments (id, visitor_name, visitor_phone, visitor_id_card, host_name, host_phone,
                                 dorm_building, dorm_room, visit_reason, username, host_username, area_id,
                                 visit_date, visit_time_start, visit_time_end, status, pass_code, created_at,
                                 hidden, host_reminded)
SELECT 3100 + r.id,
       CASE WHEN r.id % 2 = 0 THEN '访客测试' ELSE '测试访客' END,
       CASE WHEN r.id % 2 = 0 THEN '13700000001' ELSE '13600000000' END,
       CASE WHEN r.id % 2 = 0 THEN '-' ELSE '522101200001010011' END,
       r.name,
       (SELECT u.phone FROM users u WHERE u.username = r.code LIMIT 1),
       r.building, r.room,
       CASE r.id % 4 WHEN 0 THEN '项目洽谈' WHEN 1 THEN '参观实验室'
                     WHEN 2 THEN '约见导师' ELSE '社团活动对接' END,
       CASE WHEN r.id % 2 = 0 THEN 'visitor1' ELSE '我是访客' END,
       r.code,
       1 + (r.id % 5),
       DATE_ADD(CURDATE(), INTERVAL 2 DAY), '10:00:00', '11:00:00', 'PENDING_HOST',
       NULL, NOW() - INTERVAL 2 HOUR, 0, 0
FROM personnel_roster r;

INSERT IGNORE INTO appointments (id, visitor_name, visitor_phone, visitor_id_card, host_name, host_phone,
                                 dorm_building, dorm_room, visit_reason, username, host_username, area_id,
                                 visit_date, visit_time_start, visit_time_end, status, pass_code, created_at,
                                 hidden, host_reminded)
SELECT 3200 + r.id,
       CASE WHEN r.id % 2 = 0 THEN '访客测试' ELSE '测试访客' END,
       CASE WHEN r.id % 2 = 0 THEN '13700000001' ELSE '13600000000' END,
       CASE WHEN r.id % 2 = 0 THEN '-' ELSE '522101200001010011' END,
       r.name,
       (SELECT u.phone FROM users u WHERE u.username = r.code LIMIT 1),
       r.building, r.room,
       CASE r.id % 3 WHEN 0 THEN '参观实验室' WHEN 1 THEN '项目洽谈' ELSE '借阅资料' END,
       CASE WHEN r.id % 2 = 0 THEN 'visitor1' ELSE '我是访客' END,
       r.code,
       1 + (r.id % 5),
       CURDATE(), '08:00:00', '23:59:00', 'APPROVED',
       CONCAT('66', LPAD(r.id, 4, '0')), NOW() - INTERVAL 1 DAY, 0, 1
FROM personnel_roster r;

INSERT IGNORE INTO appointments (id, visitor_name, visitor_phone, visitor_id_card, host_name, host_phone,
                                 dorm_building, dorm_room, visit_reason, username, host_username, area_id,
                                 visit_date, visit_time_start, visit_time_end, status, pass_code, created_at,
                                 hidden, host_reminded)
SELECT 3300 + r.id,
       CASE WHEN r.id % 2 = 0 THEN '测试访客' ELSE '访客测试' END,
       CASE WHEN r.id % 2 = 0 THEN '13600000000' ELSE '13700000001' END,
       CASE WHEN r.id % 2 = 0 THEN '522101200001010011' ELSE '-' END,
       r.name,
       (SELECT u.phone FROM users u WHERE u.username = r.code LIMIT 1),
       r.building, r.room,
       CASE r.id % 3 WHEN 0 THEN '导师面谈' WHEN 1 THEN '设备维修' ELSE '课题讨论' END,
       CASE WHEN r.id % 2 = 0 THEN '我是访客' ELSE 'visitor1' END,
       r.code,
       1 + (r.id % 5),
       DATE_SUB(CURDATE(), INTERVAL 3 DAY), '10:00:00', '11:30:00', 'FINISHED',
       CONCAT('77', LPAD(r.id, 4, '0')), NOW() - INTERVAL 4 DAY, 0, 1
FROM personnel_roster r;

-- ---------------------------------------------------------------
-- 二、访客侧补充单：把六种状态补齐，访客列表/详情页每个分支都有样本
-- ---------------------------------------------------------------
INSERT IGNORE INTO appointments (id, visitor_name, visitor_phone, visitor_id_card, host_name, host_phone,
                                 dorm_building, dorm_room, visit_reason, username, host_username, area_id,
                                 visit_date, visit_time_start, visit_time_end, status, pass_code, created_at,
                                 hidden, host_reminded, reject_reason) VALUES
  (2401, '访客测试', '13700000001', '-', '王小明', '13700000013', 'B栋', '333', '社团活动场地借用',
   'visitor1', '2302210603', 2, DATE_ADD(CURDATE(), INTERVAL 3 DAY), '09:00:00', '10:00:00',
   'PENDING_ADMIN', NULL, NOW() - INTERVAL 30 MINUTE, 0, 1, NULL),
  (2402, '测试访客', '13600000000', '522101200001010011', '王老师', '13700000017', '行政楼', '201', '办理在读证明',
   '我是访客', 'T2019001', 3, DATE_ADD(CURDATE(), INTERVAL 4 DAY), '14:00:00', '15:00:00',
   'PENDING_ADMIN', NULL, NOW() - INTERVAL 3 HOUR, 0, 1, NULL),
  (2403, '访客测试', '13700000001', '-', '刘洋', '13700000019', 'E栋', '410', '归还实验器材',
   'visitor1', '2302210607', 2, DATE_ADD(CURDATE(), INTERVAL 1 DAY), '15:00:00', '16:00:00',
   'PENDING_HOST', NULL, NOW() - INTERVAL 40 MINUTE, 0, 0, NULL),
  (2404, '测试访客', '13600000000', '522101200001010011', '郑洁', '13700000022', 'F栋', '119', '推销学习资料',
   '我是访客', '2302210610', 1, DATE_SUB(CURDATE(), INTERVAL 2 DAY), '10:00:00', '11:00:00',
   'REJECTED_HOST', NULL, NOW() - INTERVAL 3 DAY, 0, 1, '非教学相关事由，不予接待'),
  (2405, '访客测试', '13700000001', '-', '李老师', '13700000018', '1号教学楼', '305', '临时要求进实验室拍摄',
   'visitor1', 'T2020005', 2, DATE_SUB(CURDATE(), INTERVAL 3 DAY), '09:00:00', '10:00:00',
   'REJECTED_ADMIN', NULL, NOW() - INTERVAL 4 DAY, 0, 1, '未报备拍摄需求，涉及实验室保密要求'),
  (2406, '测试访客', '13600000000', '522101200001010011', '赵小芳', '13700000014', 'C栋', '225', '送行李',
   '我是访客', '2302210604', 1, DATE_ADD(CURDATE(), INTERVAL 5 DAY), '16:00:00', '17:00:00',
   'CANCELLED', NULL, NOW() - INTERVAL 2 DAY, 0, 1, NULL),
  (2407, '访客测试', '13700000001', '-', '孙悦', '13700000020', 'E栋', '411', '送还借用的书籍',
   'visitor1', '2302210608', 5, DATE_SUB(CURDATE(), INTERVAL 1 DAY), '10:00:00', '11:00:00',
   'NO_SHOW', '662407', NOW() - INTERVAL 2 DAY, 0, 1, NULL),
  (2408, '测试访客', '13600000000', '522101200001010011', '许婷', '13700000024', 'C栋', '318', '同乡聚餐',
   '我是访客', '2302210612', 1, DATE_SUB(CURDATE(), INTERVAL 6 DAY), '17:00:00', '18:00:00',
   'EXPIRED', NULL, NOW() - INTERVAL 7 DAY, 0, 1, '距来访不足 1 小时仍未完成确认，系统自动作废'),
  (2409, '访客测试', '13700000001', '-', '陈小刚', '13700000015', 'D栋', '566', '毕业设计答疑',
   'visitor1', '2302210605', 2, DATE_SUB(CURDATE(), INTERVAL 10 DAY), '09:30:00', '11:00:00',
   'FINISHED', '772409', NOW() - INTERVAL 11 DAY, 0, 1, NULL),
  (2410, '测试访客', '13600000000', '522101200001010011', '张老师', '13700000025', '2号教学楼', '108', '旁听公开课',
   '我是访客', 'T2021012', 2, DATE_ADD(CURDATE(), INTERVAL 6 DAY), '13:30:00', '15:00:00',
   'PENDING_HOST', NULL, NOW() - INTERVAL 20 MINUTE, 0, 0, NULL);

-- ---------------------------------------------------------------
-- 三、通行记录：门卫端「校内人员 / 今日进出 / 超时未离校」都要有东西
-- ---------------------------------------------------------------
-- 今天已进校、还没离校的 6 个人（对应 3200+n 单）
INSERT IGNORE INTO access_records (id, appointment_id, pass_code, enter_time, exit_time, status, gate_name, operator_name)
SELECT 4100 + r.id, 3200 + r.id, CONCAT('66', LPAD(r.id, 4, '0')),
       TIMESTAMP(CURDATE(), '09:10:00'), NULL, 'INSIDE',
       CASE WHEN r.id % 4 = 1 THEN '东门岗' ELSE '西门岗' END,
       CASE WHEN r.id % 4 = 1 THEN 'guard_east' ELSE 'guard_west' END
FROM personnel_roster r
WHERE r.id IN (1, 4, 7, 10, 13, 16);

-- 今天超时未离校 1 个人（闭校后仍在校内）
INSERT IGNORE INTO access_records (id, appointment_id, pass_code, enter_time, exit_time, status, gate_name, operator_name)
VALUES (4202, 3202, '660002', TIMESTAMP(CURDATE(), '08:20:00'), NULL, 'OVERDUE', '东门岗', 'guard_east');

-- 今天已正常离校 1 个人（今日进出场次两边都有数）
INSERT IGNORE INTO access_records (id, appointment_id, pass_code, enter_time, exit_time, status, gate_name, operator_name)
VALUES (4305, 3205, '660005', TIMESTAMP(CURDATE(), '08:40:00'), TIMESTAMP(CURDATE(), '10:20:00'),
        'EXITED', '西门岗', 'guard_west');

-- 历史已离校：每个受访人一条（对应 3300+n 单）
INSERT IGNORE INTO access_records (id, appointment_id, pass_code, enter_time, exit_time, status, gate_name, operator_name)
SELECT 4400 + r.id, 3300 + r.id, CONCAT('77', LPAD(r.id, 4, '0')),
       TIMESTAMP(DATE_SUB(CURDATE(), INTERVAL 3 DAY), '10:05:00'),
       TIMESTAMP(DATE_SUB(CURDATE(), INTERVAL 3 DAY), '11:40:00'),
       'EXITED',
       CASE WHEN r.id % 2 = 0 THEN '东门岗' ELSE '西门岗' END,
       CASE WHEN r.id % 2 = 0 THEN 'guard_east' ELSE 'guard_west' END
FROM personnel_roster r;

-- 2409 那条历史单也补一条进出记录（访客自己的历史里能看到进校时间）
INSERT IGNORE INTO access_records (id, appointment_id, pass_code, enter_time, exit_time, status, gate_name, operator_name)
VALUES (4409, 2409, '772409',
        TIMESTAMP(DATE_SUB(CURDATE(), INTERVAL 10 DAY), '09:35:00'),
        TIMESTAMP(DATE_SUB(CURDATE(), INTERVAL 10 DAY), '11:05:00'),
        'EXITED', '东门岗', 'guard_east');

-- 预约状态跟通行记录对齐：在校内/超时/已离校，不能全都挂着 APPROVED
UPDATE appointments a
JOIN access_records ar ON ar.appointment_id = a.id
SET a.status = CASE ar.status
                   WHEN 'INSIDE'  THEN 'INSIDE'
                   WHEN 'OVERDUE' THEN 'OVERDUE'
                   WHEN 'EXITED'  THEN 'FINISHED'
                   ELSE a.status END
WHERE a.id BETWEEN 3201 AND 3217;

-- ---------------------------------------------------------------
-- 四、异常工单：待处理 / 已处理各来几条，管理员工单页两种分支都能点
-- ---------------------------------------------------------------
INSERT IGNORE INTO exception_tickets (id, appointment_id, type, description, reporter, status,
                                      created_at, handler, handle_note, handled_at) VALUES
  (2601, 3202, 'OVERDUE', '访客超时未离校，已自动生成工单，请管理员跟进处理',
   'system', 'PENDING', NOW() - INTERVAL 2 HOUR, NULL, NULL, NULL),
  (2602, 2404, 'CODE_INVALID', '被拒绝的预约仍持旧码要求进校，门岗已阻止并登记',
   'guard_east', 'PENDING', NOW() - INTERVAL 90 MINUTE, NULL, NULL, NULL),
  (2603, 2405, 'NO_SHOW', '访客投诉审批不公，要求复核',
   'visitor1', 'RESOLVED', NOW() - INTERVAL 2 DAY, 'admin',
   '已向访客说明实验室拍摄需提前报备，访客表示理解', NOW() - INTERVAL 1 DAY),
  (2604, 2407, 'NO_SHOW', '预约时段已过访客未到校，门岗确认无人在门口等待',
   'guard_west', 'RESOLVED', NOW() - INTERVAL 1 DAY, 'admin',
   '已电话回访，访客临时有事改期', NOW() - INTERVAL 20 HOUR);

-- ---------------------------------------------------------------
-- 五、站内消息：每个角色登录后「消息」页都不是空的
-- ---------------------------------------------------------------
-- 每个受访人一条「有新的访客预约」
INSERT IGNORE INTO notifications (id, receiver, title, content, type, ref_key, is_read, created_at)
SELECT 5100 + r.id, r.code, '新的访客预约',
       CONCAT('有访客申请在 ', DATE_FORMAT(DATE_ADD(CURDATE(), INTERVAL 2 DAY), '%m-%d'),
              ' 10:00 到访，请及时确认'),
       'APPOINTMENT', NULL, 0, NOW() - INTERVAL 2 HOUR
FROM personnel_roster r;

-- 访客：审批结果 + 今日行程提醒
INSERT IGNORE INTO notifications (id, receiver, title, content, type, ref_key, is_read, created_at) VALUES
  (5201, 'visitor1',  '预约已通过', '您的来访申请已通过审批，请出示动态通行码进校', 'APPOINTMENT', NULL, 0, NOW() - INTERVAL 1 DAY),
  (5202, 'visitor1',  '今日行程提醒', '您今天 08:00-23:59 有来访安排，出门前记得带身份证', 'REMINDER', 'seed-demo-5202', 0, NOW() - INTERVAL 8 HOUR),
  (5203, '我是访客',  '来访申请被拒绝', '您的来访申请未获通过，理由：非教学相关事由，不予接待', 'APPOINTMENT', NULL, 1, NOW() - INTERVAL 3 DAY),
  (5204, '我是访客',  '预约已自动作废', '距来访不足 1 小时仍未完成确认，系统自动作废', 'APPOINTMENT', NULL, 0, NOW() - INTERVAL 7 DAY);

-- 门卫：核销流水 + 超时提醒
INSERT IGNORE INTO notifications (id, receiver, title, content, type, ref_key, is_read, created_at) VALUES
  (5301, 'guard_east', '进校登记成功', '访客测试（受访人 张三）09:10 从东门岗进校', 'GATE', NULL, 1, NOW() - INTERVAL 3 HOUR),
  (5302, 'guard_west', '有访客超时未离校', '访客测试（受访人 李小红）仍在校内未离校，请跟进', 'EXCEPTION', NULL, 0, NOW() - INTERVAL 2 HOUR);

-- 管理员：待审批 + 工单
INSERT IGNORE INTO notifications (id, receiver, title, content, type, ref_key, is_read, created_at) VALUES
  (5401, 'admin', '有预约待审批', '当前有 3 条预约等待管理员审批，请及时处理', 'APPOINTMENT', NULL, 0, NOW() - INTERVAL 90 MINUTE),
  (5402, 'admin', '有访客超时未离校', '访客 李小红 至闭校仍未离校，已生成异常工单', 'EXCEPTION', NULL, 0, NOW() - INTERVAL 2 HOUR);

-- ---------------------------------------------------------------
-- 六、操作日志：管理员「操作日志」页有内容，可按操作类型筛
-- ---------------------------------------------------------------
INSERT IGNORE INTO visit_log (id, operation, appointment_id, operator, detail, log_time) VALUES
  (5501, 'APPROVE',        2101, 'admin',      '审批通过：访客测试 参观实验室',        NOW() - INTERVAL 1 DAY),
  (5502, 'REJECT',         2105, 'admin',      '审批拒绝：推销设备',                  NOW() - INTERVAL 5 HOUR),
  (5503, 'HOST_CONFIRM',   2103, '2302210603', '受访人确认来访：社团活动对接',        NOW() - INTERVAL 3 HOUR),
  (5504, 'GATE_ENTRY',     3201, 'guard_east', '进校登记：访客测试 从东门岗进校',      NOW() - INTERVAL 3 HOUR),
  (5505, 'GATE_EXIT',      3205, 'guard_west', '离校登记：测试访客 从西门岗离校',      NOW() - INTERVAL 2 HOUR),
  (5506, 'AUTO_EXPIRE',    2408, 'SYSTEM',     '预约超时未确认自动作废：测试访客',      NOW() - INTERVAL 7 DAY),
  (5507, 'BLACKLIST_ADD',  9003, 'admin',      '拉入黑名单：推销人员多次伪造事由入校',  NOW() - INTERVAL 2 DAY),
  (5508, 'USER_DISABLE',   NULL, 'admin',      '封禁账号（示例日志）',                NOW() - INTERVAL 6 DAY);

-- ---------------------------------------------------------------
-- 七、留白补齐（幂等，可重复执行）
-- 1) 历史老单（id 1/2/3/10）补受访人信息与区域
-- 2) APPROVED/INSIDE 单补 TOTP secret（运行时动态码依赖）
-- 3) 演示访客补姓名电话
-- 4) 清理无预约关联的孤儿进出日志
-- ---------------------------------------------------------------
UPDATE appointments a JOIN users h ON h.username='2302210601'
  SET a.host_username='2302210601', a.host_name=h.real_name, a.host_phone=h.phone,
      a.dorm_building=h.building, a.dorm_room=h.room_number, a.area_id=1
  WHERE a.id IN (1,3) AND (a.host_username IS NULL OR a.host_username='');
UPDATE appointments a JOIN users h ON h.username='2302210602'
  SET a.host_username='2302210602', a.host_name=h.real_name, a.host_phone=h.phone,
      a.dorm_building=h.building, a.dorm_room=h.room_number, a.area_id=1
  WHERE a.id=2 AND (a.host_username IS NULL OR a.host_username='');
UPDATE appointments a JOIN users h ON h.username='2302210603'
  SET a.host_username='2302210603', a.host_name=h.real_name, a.host_phone=h.phone,
      a.dorm_building=h.building, a.dorm_room=h.room_number, a.area_id=1
  WHERE a.id=10 AND (a.host_username IS NULL OR a.host_username='');
UPDATE appointments SET pass_code='726811' WHERE id=2  AND (pass_code IS NULL OR pass_code='');
UPDATE appointments SET pass_code='726812' WHERE id=3  AND (pass_code IS NULL OR pass_code='');
UPDATE appointments SET pass_code='726813' WHERE id=10 AND (pass_code IS NULL OR pass_code='');
UPDATE appointments SET secret='KI+aeWsgEoEKUmJZ2CmW1srxf5Xv/sXX+qQ1djN0OJM=' WHERE id=2101 AND (secret IS NULL OR secret='');
UPDATE appointments SET secret='7ib0SCKO+BTRcrNnatOIHJB39gGOyvz8EBKkhpta1iE=' WHERE id=3201 AND (secret IS NULL OR secret='');
UPDATE appointments SET secret='nRTmCSNW0U3P9qxOU0obPc4DF3ZY98sOcFsKXBYFaRw=' WHERE id=3204 AND (secret IS NULL OR secret='');
UPDATE appointments SET secret='xIIwvSI6XXWeasNuopDDckcisPhxL8mbsdWH46RSmVY=' WHERE id=3207 AND (secret IS NULL OR secret='');
UPDATE appointments SET secret='JqgOAq7uVCGpz01IMWCEXmFH4oFPiiEOhXRuImyxMdM=' WHERE id=3210 AND (secret IS NULL OR secret='');
UPDATE appointments SET secret='ykXdqH+q3JiSrmeyKSqbJjsb80Ly7DA628y/eMGlx08=' WHERE id=3213 AND (secret IS NULL OR secret='');
UPDATE appointments SET secret='x2jcscN+ADRp0GpRltJICK5Pi6p9L8ipa1pzanNmvYk=' WHERE id=3216 AND (secret IS NULL OR secret='');
UPDATE users SET real_name='演示访客', phone='13800000001'
  WHERE username='我是访客' AND (real_name IS NULL OR real_name='');
DELETE FROM visit_log WHERE action IN ('ENTRY','EXIT') AND appointment_id IS NULL;
