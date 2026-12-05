# 校园访客管理系统

鸿蒙客户端 + Spring Boot 后端。**仓库里带了编译好的成品和数据，clone 下来不用改任何路径。**

## 快速开始（3 步）

1. 装环境：MySQL 8（服务名 MySQL80）+ JDK 17+ + DevEco Studio（含模拟器）
2. 双击 **`一键启动访客系统.bat`** —— 自动启动 MySQL、首次运行自动导入全部演示数据、启动后端（8080）
3. 在 DevEco 里启动模拟器（如 Pura 90），双击 **`安装App.bat`** —— 自动装 App 并启动

只有 MySQL root 密码不是 `123456` 时才需要改脚本第 4 行。

## 演示账号（密码都是 123456）

| 角色 | 账号 |
|---|---|
| 管理员 | admin |
| 门卫 | guard_east / guard_west |
| 访客 | visitor1 |
| 受访人 | 2302210601（张三）等名册学号 |

## 目录说明

- `一键启动访客系统.bat` / `安装App.bat` —— 零配置启动脚本（自动探测 java/mysql/hdc 路径）
- `dist/visitor-system.jar` —— 后端成品；`dist/MyApplication-unsigned.hap` —— 客户端成品（模拟器可装未签名包）
- `campus_visitor_backup.sql` —— 完整数据快照（首次运行自动恢复）
- `visitor-system/backend/` —— 后端源码；`MyApplication/` —— 鸿蒙端源码

## 数据是怎么"自带"的

- 首次启动：bat 用 `campus_visitor_backup.sql` 建库 + 灌全部数据
- 后端每次启动：`sql/seed.sql → seed_demo.sql → seed_user.sql` 以 `INSERT IGNORE` 兜底（公告、配图、87 条预约、27 个账号都在里面）
- 要固化新产生的数据：重新导出快照并更新种子
  ```
  mysqldump -uroot -p123456 --no-create-info --insert-ignore --complete-insert --skip-add-locks --skip-comments campus_visitor > visitor-system/backend/src/main/resources/sql/seed_user.sql
  mysqldump -uroot -p123456 --databases campus_visitor --add-drop-database --single-transaction > campus_visitor_backup.sql
  ```
  然后重新打包 jar 放进 `dist/`，提交推送。

## 手动构建（可选）

- 后端：`cd visitor-system/backend && mvn package -DskipTests`
- 客户端：DevEco Studio 打开 `MyApplication` 构建 HAP（模拟器接受未签名包）

## 技术要点

- 四角色鉴权（TokenStore + `@RequireRole`）、动态通行码（TOTP，5 分钟一换）、二维码核销（zxing）
- 公告配图存库（LONGBLOB），管理员也可从项目 `announcement_images/` 文件夹选图导入
- 客户端长轮询 `/api/notifications/wait` 实现消息实时刷新
- App 通过 `http://10.0.2.2:8080` 访问宿主机后端（模拟器内置别名）
