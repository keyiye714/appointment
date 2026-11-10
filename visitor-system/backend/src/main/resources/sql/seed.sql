-- 应用启动时自动执行（见 application.yml 的 spring.sql.init）。
-- 全部用 INSERT IGNORE / 条件 UPDATE，反复启动不会插重复。

-- ---------------------------------------------------------------
-- 老库升级。如果你是从旧版本升上来的，这几句把历史数据对齐到新枚举值；
-- 全新库执行也没有副作用。
-- ---------------------------------------------------------------
UPDATE users SET role = 'HOST' WHERE role = 'STUDENT';
UPDATE users SET status = 'ACTIVE' WHERE status IS NULL;
UPDATE appointments SET status = 'PENDING_HOST' WHERE status = 'PENDING';
UPDATE appointments SET status = 'REJECTED_HOST' WHERE status = 'REJECTED';

-- ---------------------------------------------------------------
-- 访问区域
-- 这只是初始数据，不是写死的。管理员可以在后台随意增删改，
-- 全删掉换成别的名字，系统照样跑，不用改一行代码。
-- ---------------------------------------------------------------
INSERT IGNORE INTO areas (name, enabled, sort_order) VALUES
  ('宿舍区', 1, 1),
  ('教学区', 1, 2),
  ('办公区', 1, 3),
  ('运动区', 1, 4),
  ('图书馆', 1, 5);

-- ---------------------------------------------------------------
-- 校内人员名册
-- 受访人注册时按「编号 + 姓名」比对这里，编号是学号或工号。
-- 比对通过后，楼栋与房间由系统从本表写入账号，本人填不了。
-- ---------------------------------------------------------------
INSERT IGNORE INTO personnel_roster (code, name, type, building, room, registered) VALUES
  ('2302210601', '张三',   'STUDENT', 'A栋',       '302', 0),
  ('2302210602', '李小红', 'STUDENT', 'A栋',       '302', 0),
  ('2302210603', '王小明', 'STUDENT', 'B栋',       '333', 0),
  ('2302210604', '赵小芳', 'STUDENT', 'C栋',       '225', 0),
  ('2302210605', '陈小刚', 'STUDENT', 'D栋',       '566', 0),
  ('2302210606', '周小雨', 'STUDENT', 'B栋',       '522', 0),
  ('2302210607', '刘洋',   'STUDENT', 'E栋',       '410', 0),
  ('2302210608', '孙悦',   'STUDENT', 'E栋',       '411', 0),
  ('2302210609', '吴斌',   'STUDENT', 'F栋',       '118', 0),
  ('2302210610', '郑洁',   'STUDENT', 'F栋',       '119', 0),
  ('2302210611', '冯磊',   'STUDENT', 'A栋',       '520', 0),
  ('2302210612', '许婷',   'STUDENT', 'C栋',       '318', 0),
  ('T2019001',   '王老师', 'STAFF',   '行政楼',    '201', 0),
  ('T2020005',   '李老师', 'STAFF',   '1号教学楼', '305', 0),
  ('T2021012',   '张老师', 'STAFF',   '2号教学楼', '108', 0),
  ('T2022015',   '刘老师', 'STAFF',   '实验楼',    '402', 0),
  ('T2023018',   '陈老师', 'STAFF',   '行政楼',    '315', 0);

-- ---------------------------------------------------------------
-- 初始账号，密码统一为 123456（BCrypt 加密存储）
-- 门卫和管理员不开放自助注册，只能由管理员在后台创建，
-- 这里是初始化脚本预置的种子账号。
-- ---------------------------------------------------------------
INSERT IGNORE INTO users (username, password, real_name, phone, role, status) VALUES
  ('admin',      '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '系统管理员', '13800138000', 'ADMIN',   'ACTIVE'),
  ('guard_east', '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '东门岗',     '13900000001', 'GUARD',   'ACTIVE'),
  ('guard_west', '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '西门岗',     '13900000002', 'GUARD',   'ACTIVE'),
  ('visitor1',   '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '访客测试',   '13700000001', 'VISITOR', 'ACTIVE');

-- ---------------------------------------------------------------
-- 受访人账号：用户名就是学号/工号。
-- 少了这一段，访客在楼栋→房间里选出来的人是没有账号的，
-- 预约投过去后端只会回「受访人不存在」。
-- 密码同样是 123456。
-- ---------------------------------------------------------------
INSERT IGNORE INTO users (username, password, real_name, phone, role, status, building, room_number) VALUES
  ('2302210601', '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '张三',   '13700000011', 'HOST', 'ACTIVE', 'A栋',       '302'),
  ('2302210602', '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '李小红', '13700000012', 'HOST', 'ACTIVE', 'A栋',       '302'),
  ('2302210603', '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '王小明', '13700000013', 'HOST', 'ACTIVE', 'B栋',       '333'),
  ('2302210604', '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '赵小芳', '13700000014', 'HOST', 'ACTIVE', 'C栋',       '225'),
  ('2302210605', '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '陈小刚', '13700000015', 'HOST', 'ACTIVE', 'D栋',       '566'),
  ('2302210606', '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '周小雨', '13700000016', 'HOST', 'ACTIVE', 'B栋',       '522'),
  ('2302210607', '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '刘洋',   '13700000019', 'HOST', 'ACTIVE', 'E栋',       '410'),
  ('2302210608', '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '孙悦',   '13700000020', 'HOST', 'ACTIVE', 'E栋',       '411'),
  ('2302210609', '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '吴斌',   '13700000021', 'HOST', 'ACTIVE', 'F栋',       '118'),
  ('2302210610', '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '郑洁',   '13700000022', 'HOST', 'ACTIVE', 'F栋',       '119'),
  ('2302210611', '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '冯磊',   '13700000023', 'HOST', 'ACTIVE', 'A栋',       '520'),
  ('2302210612', '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '许婷',   '13700000024', 'HOST', 'ACTIVE', 'C栋',       '318'),
  ('T2019001',   '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '王老师', '13700000017', 'HOST', 'ACTIVE', '行政楼',    '201'),
  ('T2020005',   '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '李老师', '13700000018', 'HOST', 'ACTIVE', '1号教学楼', '305'),
  ('T2021012',   '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '张老师', '13700000025', 'HOST', 'ACTIVE', '2号教学楼', '108'),
  ('T2022015',   '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '刘老师', '13700000026', 'HOST', 'ACTIVE', '实验楼',    '402'),
  ('T2023018',   '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '陈老师', '13700000027', 'HOST', 'ACTIVE', '行政楼',    '315');

-- 名册回填：凡是已经建了同名账号的，标成已注册并记下账号名。
-- 访客端就是靠 personnel_roster.username 把预约投递到人的。
UPDATE personnel_roster r
JOIN users u ON u.username = r.code
SET r.username = u.username, r.registered = 1
WHERE r.username IS NULL OR r.registered = 0;


-- ---------------------------------------------------------------
-- 演示数据（换电脑克隆仓库后，后端首次启动自动生成）
-- 带固定主键的 INSERT IGNORE：重复启动、重复导入都不会插重。
-- 帐号部分靠 username 唯一键天然去重。
-- ---------------------------------------------------------------

-- 演示访客账号（密码都是 123456）
INSERT IGNORE INTO users (username, password, real_name, phone, role, status) VALUES
  ('visitor1', '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '访客测试', '13700000001', 'VISITOR', 'ACTIVE'),
  ('我是访客', '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '我是访客', NULL, 'VISITOR', 'ACTIVE');

-- 演示公告（管理员首页/访客首页公告栏展示）
INSERT IGNORE INTO announcements (id, title, content, author, created_at) VALUES
  (2001, '关于考试周来访时间调整的通知', '11月16日至11月20日为全校考试周，期间来访时间统一调整为 9:00 - 16:00，请访客合理安排行程，受访人请提前报备。', 'admin', NOW() - INTERVAL 1 DAY),
  (2002, '周六闭校维护公告', '本周六全校进行电力设备检修，暂停一切来访预约，给您带来不便敬请谅解。恢复时间另行通知。', 'admin', NOW() - INTERVAL 2 DAY),
  (2003, '流感防控提示', '近期流感高发，来访人员请自觉佩戴口罩，入校时配合门岗进行体温检测。有发热、咳嗽等症状的访客请改期来访。', 'admin', NOW() - INTERVAL 3 DAY),
  (2004, '家长开放日欢迎公告', '本周日为学院家长开放日，欢迎家长预约来访参观校园。来访时请携带身份证，在东门岗登记核验后入校。', 'admin', NOW() - INTERVAL 4 DAY),
  (2005, '宿舍区消防演练通知', '下周三 14:00 - 16:00 宿舍区进行消防演练，期间暂停宿舍区来访预约，教学区、图书馆来访不受影响。', 'admin', NOW() - INTERVAL 5 DAY),
  (2006, '门岗核销流程更新提醒', '即日起东门、西门均支持扫码核销，访客出示动态通行码即可，无需携带纸质单据。请相互转告。', 'admin', NOW() - INTERVAL 6 DAY);

-- 演示预约（覆盖各状态：待确认/待审批/已通过/已完成/已拒绝/超时）
INSERT IGNORE INTO appointments (id, visitor_name, visitor_phone, visitor_id_card, host_name, host_phone, dorm_building, dorm_room, visit_reason, username, host_username, area_id, visit_date, visit_time_start, visit_time_end, status, pass_code, created_at, hidden, host_reminded) VALUES
  (2101, '访客测试', '13700000001', '-', '张三', '13700000011', 'A栋', '302', '参观实验室', 'visitor1', '2302210601', 2, DATE_ADD(CURDATE(), INTERVAL 1 DAY), '10:00:00', '11:00:00', 'APPROVED', '662201', NOW() - INTERVAL 1 HOUR, 0, 0),
  (2102, '测试访客', '13600000000', '522101200001010011', '李小红', '13700000012', 'A栋', '302', '约见导师', '我是访客', '2302210602', 5, DATE_ADD(CURDATE(), INTERVAL 2 DAY), '14:00:00', '15:00:00', 'PENDING_HOST', NULL, NOW() - INTERVAL 2 HOUR, 0, 0),
  (2103, '访客测试', '13700000001', '-', '王小明', '13700000013', 'B栋', '333', '社团活动对接', 'visitor1', '2302210603', 2, DATE_ADD(CURDATE(), INTERVAL 3 DAY), '09:00:00', '10:00:00', 'PENDING_ADMIN', NULL, NOW() - INTERVAL 3 HOUR, 0, 0),
  (2104, '测试访客', '13600000000', '522101200001010011', '王小明', '13700000013', 'B栋', '333', '借阅图书', '我是访客', '2302210603', 5, DATE_SUB(CURDATE(), INTERVAL 2 DAY), '10:00:00', '11:00:00', 'FINISHED', '778801', NOW() - INTERVAL 2 DAY, 0, 0),
  (2105, '访客测试', '13700000001', '-', '李小红', '13700000012', 'A栋', '302', '推销设备', 'visitor1', '2302210602', 2, DATE_ADD(CURDATE(), INTERVAL 4 DAY), '15:00:00', '16:00:00', 'REJECTED_ADMIN', NULL, NOW() - INTERVAL 5 HOUR, 0, 0),
  (2106, '测试访客', '13600000000', '522101200001010011', '张三', '13700000011', 'A栋', '302', '项目洽谈', '我是访客', '2302210601', 3, DATE_SUB(CURDATE(), INTERVAL 1 DAY), '14:00:00', '16:00:00', 'APPROVED', '990301', NOW() - INTERVAL 1 DAY, 0, 0);

UPDATE appointments SET reject_reason = '来访事由不明，请补充材料后重新申请' WHERE id = 2105 AND reject_reason IS NULL;

-- 已完成预约的进出记录 + 超时未离校的记录
INSERT IGNORE INTO access_records (id, appointment_id, pass_code, enter_time, exit_time, status, gate_name, operator_name) VALUES
  (2201, 2104, '778801', NOW() - INTERVAL 2 DAY + INTERVAL 10 HOUR, NOW() - INTERVAL 2 DAY + INTERVAL 11 HOUR, 'EXITED', '东门岗', 'guard_east'),
  (2202, 2106, '990301', NOW() - INTERVAL 1 DAY + INTERVAL 14 HOUR, NULL, 'OVERDUE', '西门岗', 'guard_west');

-- 超时未离校自动生成的异常工单
INSERT IGNORE INTO exception_tickets (id, appointment_id, type, description, reporter, status, created_at) VALUES
  (2301, 2106, 'OVERDUE', '访客超时未离校，已自动生成工单，请管理员跟进处理', 'system', 'PENDING', NOW());

-- 预约时间设置演示：每周六暂停预约（管理员可在「工作台-预约设置」修改）
INSERT IGNORE INTO booking_rules (id, closed_weekdays, closed_dates, updated_by, updated_at) VALUES
  (1, '6', '', 'admin', NOW());

-- 黑名单演示数据（固定主键，重复启动不会插重）。
-- 手机号故意用不存在的号段，避免误伤真实测试账号；
-- 需要演示「拉黑某个真实访客」，走工单处理页的「拉入黑名单」。
INSERT IGNORE INTO blacklist (id, id_card, phone, reason, created_by, created_at) VALUES
  (9001, NULL, '13900011111', '多次爽约且拒不配合门岗登记', 'admin', NOW() - INTERVAL 7 DAY),
  (9002, '522101199902020022', NULL, '冒用他人身份申请预约', 'admin', NOW() - INTERVAL 5 DAY),
  (9003, NULL, '13900033333', '推销人员多次伪造事由入校', 'admin', NOW() - INTERVAL 2 DAY);
