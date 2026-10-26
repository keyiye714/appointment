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
  ('T2019001',   '王老师', 'STAFF',   '行政楼',    '201', 0),
  ('T2020005',   '李老师', 'STAFF',   '1号教学楼', '305', 0);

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
  ('T2019001',   '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '王老师', '13700000017', 'HOST', 'ACTIVE', '行政楼',    '201'),
  ('T2020005',   '$2a$10$GpEsbfkUbpCAtrUsrv/pd..b6NpIgH02STMegIJI5y8pnw.vnvax6', '李老师', '13700000018', 'HOST', 'ACTIVE', '1号教学楼', '305');

-- 名册回填：凡是已经建了同名账号的，标成已注册并记下账号名。
-- 访客端就是靠 personnel_roster.username 把预约投递到人的。
UPDATE personnel_roster r
JOIN users u ON u.username = r.code
SET r.username = u.username, r.registered = 1
WHERE r.username IS NULL OR r.registered = 0;
