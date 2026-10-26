-- 先创建数据库
CREATE DATABASE IF NOT EXISTS campus_visitor CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE campus_visitor;

-- 创建用户表
CREATE TABLE IF NOT EXISTS users (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    password VARCHAR(100) NOT NULL,
    real_name VARCHAR(50),
    phone VARCHAR(20),
    role ENUM('ADMIN','VISITOR','STUDENT','DORM_ADMIN') NOT NULL DEFAULT 'VISITOR'
);

-- 创建预约表
CREATE TABLE IF NOT EXISTS appointments (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    visitor_name VARCHAR(50) NOT NULL,
    visitor_phone VARCHAR(20) NOT NULL,
    visitor_id_card VARCHAR(18) NOT NULL,
    host_name VARCHAR(50) NOT NULL,
    host_phone VARCHAR(20) NOT NULL,
    dorm_building VARCHAR(20) NOT NULL,
    dorm_room VARCHAR(10) NOT NULL,
    visit_reason TEXT NOT NULL,
    visit_date DATE NOT NULL,
    visit_time_start TIME NOT NULL,
    visit_time_end TIME NOT NULL,
    status ENUM('PENDING','APPROVED','REJECTED','EXPIRED') DEFAULT 'PENDING',
    pass_code VARCHAR(10) UNIQUE,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- 创建进出记录表
CREATE TABLE IF NOT EXISTS access_records (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    appointment_id BIGINT,
    pass_code VARCHAR(10),
    enter_time DATETIME,
    exit_time DATETIME,
    status ENUM('ENTERED','EXITED','INSIDE') DEFAULT 'ENTERED'
);

-- 插入默认管理员账号（密码为 123456）
INSERT INTO users (username, password, real_name, phone, role) 
VALUES ('admin', '$2a$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', '管理员', '13800138000', 'ADMIN')
ON DUPLICATE KEY UPDATE username = username;

SELECT '数据库初始化完成！' AS message;