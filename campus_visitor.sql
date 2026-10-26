/*
 Navicat Premium Data Transfer

 Source Server         : localmysql
 Source Server Type    : MySQL
 Source Server Version : 80040
 Source Host           : localhost:3306
 Source Schema         : campus_visitor

 Target Server Type    : MySQL
 Target Server Version : 80040
 File Encoding         : 65001

 Date: 24/06/2026 17:13:22
*/

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ----------------------------
-- Table structure for access_records
-- ----------------------------
DROP TABLE IF EXISTS `access_records`;
CREATE TABLE `access_records`  (
  `id` bigint(0) NOT NULL AUTO_INCREMENT,
  `appointment_id` bigint(0) NULL DEFAULT NULL,
  `pass_code` varchar(10) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `enter_time` datetime(0) NULL DEFAULT NULL,
  `exit_time` datetime(0) NULL DEFAULT NULL,
  `status` enum('ENTERED','EXITED','INSIDE') CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT 'ENTERED',
  PRIMARY KEY (`id`) USING BTREE
) ENGINE = InnoDB CHARACTER SET = utf8mb4 COLLATE = utf8mb4_unicode_ci ROW_FORMAT = Dynamic;

-- ----------------------------
-- Records of access_records
-- ----------------------------

-- ----------------------------
-- Table structure for appointments
-- ----------------------------
DROP TABLE IF EXISTS `appointments`;
CREATE TABLE `appointments`  (
  `id` bigint(0) NOT NULL AUTO_INCREMENT,
  `visitor_name` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `visitor_phone` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `visitor_id_card` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `host_name` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `host_phone` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `dorm_building` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `dorm_room` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `visit_reason` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `visit_date` date NOT NULL,
  `visit_time_start` time(0) NOT NULL,
  `visit_time_end` time(0) NOT NULL,
  `status` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `pass_code` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `created_at` datetime(0) NULL DEFAULT CURRENT_TIMESTAMP(0),
  `username` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  PRIMARY KEY (`id`) USING BTREE,
  UNIQUE INDEX `pass_code`(`pass_code`) USING BTREE
) ENGINE = InnoDB AUTO_INCREMENT = 9 CHARACTER SET = utf8mb4 COLLATE = utf8mb4_unicode_ci ROW_FORMAT = Dynamic;

-- ----------------------------
-- Records of appointments
-- ----------------------------
INSERT INTO `appointments` VALUES (1, '我是访客', '10000000000', '000000000000000000', '管理员', '10000000000', 'B栋', '522', '2', '2026-06-16', '09:00:00', '18:00:00', 'APPROVED', '726810', '2026-06-17 00:16:39', '我是访客');
INSERT INTO `appointments` VALUES (2, '我是访客', '10000000000', '000000000000000000', '管理员', '10000000000', 'B栋', '522', '探亲', '2026-06-17', '09:00:00', '18:00:00', 'PENDING', NULL, '2026-06-17 10:20:38', '我是访客');
INSERT INTO `appointments` VALUES (3, '我是访客', '10000000000', '000000000000000000', '管理员', '10000000000', 'B栋', '522', 'wan', '2026-06-17', '09:00:00', '18:00:00', 'REJECTED', NULL, '2026-06-17 10:20:54', '我是访客');
INSERT INTO `appointments` VALUES (4, 'mahaoran', '10000000000', '000000000000000000', '管理员', '10000000000', 'A栋', '1328', '访问', '2026-06-17', '09:00:00', '18:00:00', 'FINISHED', '542323', '2026-06-17 10:43:31', 'mahaoran');
INSERT INTO `appointments` VALUES (5, 'mahaoran', '10000000000', '000000000000000000', '管理员', '10000000000', 'B栋', '522', '123', '2026-06-18', '09:00:00', '18:00:00', 'REJECTED', NULL, '2026-06-17 14:52:45', 'mahaoran');
INSERT INTO `appointments` VALUES (6, 'mahaoran', '10000000000', '000000000000000000', '管理员', '10000000000', 'B栋', '522', '321', '2026-06-19', '09:00:00', '18:00:00', 'FINISHED', '651210', '2026-06-17 14:53:49', 'mahaoran');
INSERT INTO `appointments` VALUES (7, 'mahaoran', '10000000000', '000000000000000000', '管理员', '10000000000', 'B栋', '522', 'mhr', '2026-06-20', '09:00:00', '18:00:00', 'APPROVED', '169141', '2026-06-19 12:05:25', 'mahaoran');
INSERT INTO `appointments` VALUES (8, 'mahaoran', '10000000000', '000000000000000000', '管理员', '10000000000', 'B栋', '522', '333', '2026-06-21', '09:00:00', '18:00:00', 'FINISHED', '305348', '2026-06-19 12:23:04', 'mahaoran');
INSERT INTO `appointments` VALUES (9, '小黑', '10000000000', '000000000000000000', '管理员', '10000000000', 'C栋', '111', 'wan', '2026-06-19', '09:00:00', '18:00:00', 'PENDING', NULL, '2026-06-19 19:42:56', '小黑');

-- ----------------------------
-- Table structure for users
-- ----------------------------
DROP TABLE IF EXISTS `users`;
CREATE TABLE `users`  (
  `id` bigint(0) NOT NULL AUTO_INCREMENT,
  `username` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `password` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `real_name` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `phone` varchar(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `role` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `building` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `room_number` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  PRIMARY KEY (`id`) USING BTREE,
  UNIQUE INDEX `username`(`username`) USING BTREE
) ENGINE = InnoDB AUTO_INCREMENT = 18 CHARACTER SET = utf8mb4 COLLATE = utf8mb4_unicode_ci ROW_FORMAT = Dynamic;

-- ----------------------------
-- Records of users
-- ----------------------------
INSERT INTO `users` VALUES (1, 'admin', '$2a$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', '管理员', '13800138000', 'ADMIN', NULL, NULL);
INSERT INTO `users` VALUES (2, 'student1', '$2a$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', '张三', '13912345678', 'STUDENT', 'A栋', '302');
INSERT INTO `users` VALUES (3, 'dorm_admin1', '$2a$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi', '王老师', '13987654321', 'ADMIN', NULL, NULL);
INSERT INTO `users` VALUES (5, 'panyue', '123456', NULL, NULL, 'STUDENT', 'B栋', '333');
INSERT INTO `users` VALUES (6, '我是访客', '123455', NULL, NULL, 'VISITOR', NULL, NULL);
INSERT INTO `users` VALUES (7, '子夜', '0910', NULL, NULL, 'ADMIN', NULL, NULL);
INSERT INTO `users` VALUES (8, 'student_a', '123456', '张小明', '13900000001', 'STUDENT', 'C栋', '225');
INSERT INTO `users` VALUES (9, 'student_b', '123456', '李小红', '13900000002', 'STUDENT', 'D栋', '566');
INSERT INTO `users` VALUES (10, 'student_c', '123456', '王小刚', '13900000003', 'STUDENT', 'B栋', '1345');
INSERT INTO `users` VALUES (11, 'student_d', '123456', '赵小芳', '13900000004', 'STUDENT', 'A栋', '788');
INSERT INTO `users` VALUES (12, 'haoxuesheng', '123456', NULL, NULL, 'STUDENT', 'A栋', '333');
INSERT INTO `users` VALUES (13, 'woshixuesheng', '123456', NULL, NULL, 'STUDENT', 'B栋', '522');
INSERT INTO `users` VALUES (14, '302', '123456', NULL, NULL, 'STUDENT', 'A栋', '302');
INSERT INTO `users` VALUES (15, 'jiangziye', '123456', NULL, NULL, 'STUDENT', 'A栋', '1328');
INSERT INTO `users` VALUES (16, 'mahaoran', '123456', NULL, NULL, 'VISITOR', NULL, NULL);
INSERT INTO `users` VALUES (17, '小黑', '123456', NULL, NULL, 'VISITOR', NULL, NULL);
INSERT INTO `users` VALUES (18, 'yi', '18888', NULL, NULL, 'STUDENT', 'A栋', '111');
INSERT INTO `users` VALUES (19, 'user', '123456', NULL, NULL, 'VISITOR', NULL, NULL);

-- ----------------------------
-- Table structure for visit_log
-- ----------------------------
DROP TABLE IF EXISTS `visit_log`;
CREATE TABLE `visit_log`  (
  `id` bigint(0) NOT NULL AUTO_INCREMENT,
  `action` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  `appointment_id` bigint(0) NULL DEFAULT NULL,
  `log_time` datetime(6) NULL DEFAULT NULL,
  `visitor_name` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci NULL DEFAULT NULL,
  PRIMARY KEY (`id`) USING BTREE
) ENGINE = InnoDB AUTO_INCREMENT = 32 CHARACTER SET = utf8mb4 COLLATE = utf8mb4_unicode_ci ROW_FORMAT = Dynamic;

-- ----------------------------
-- Records of visit_log
-- ----------------------------
INSERT INTO `visit_log` VALUES (1, 'ENTRY', NULL, '2026-06-13 11:00:34.468495', '访客');
INSERT INTO `visit_log` VALUES (2, 'EXIT', NULL, '2026-06-13 11:00:39.763033', '访客');
INSERT INTO `visit_log` VALUES (3, 'ENTRY', NULL, '2026-06-13 11:38:49.144795', 'rt');
INSERT INTO `visit_log` VALUES (4, 'EXIT', NULL, '2026-06-13 11:38:51.053449', 'rt');
INSERT INTO `visit_log` VALUES (5, 'ENTRY', NULL, '2026-06-13 12:35:53.258932', 'yy');
INSERT INTO `visit_log` VALUES (6, 'EXIT', NULL, '2026-06-13 12:35:56.576344', 'yy');
INSERT INTO `visit_log` VALUES (7, 'ENTRY', NULL, '2026-06-14 08:26:18.585005', 'mahaoran');
INSERT INTO `visit_log` VALUES (8, 'EXIT', NULL, '2026-06-14 08:26:20.693141', 'mahaoran');
INSERT INTO `visit_log` VALUES (9, 'ENTRY', NULL, '2026-06-14 11:21:18.731303', '小黑');
INSERT INTO `visit_log` VALUES (10, 'EXIT', NULL, '2026-06-14 11:21:20.909652', '小黑');
INSERT INTO `visit_log` VALUES (11, 'EXIT', NULL, '2026-06-14 11:24:51.530996', '小黑');
INSERT INTO `visit_log` VALUES (12, 'ENTRY', NULL, '2026-06-17 03:42:45.895051', 'mahaoran');
INSERT INTO `visit_log` VALUES (13, 'ENTRY', NULL, '2026-06-17 03:44:25.245734', 'mahaoran');
INSERT INTO `visit_log` VALUES (14, 'ENTRY', NULL, '2026-06-17 03:49:14.014501', 'mahaoran');
INSERT INTO `visit_log` VALUES (15, 'EXIT', NULL, '2026-06-17 03:49:26.827578', 'mahaoran');
INSERT INTO `visit_log` VALUES (16, 'EXIT', NULL, '2026-06-17 06:39:17.683212', 'mahaoran');
INSERT INTO `visit_log` VALUES (17, 'EXIT', NULL, '2026-06-17 06:43:50.629587', 'mahaoran');
INSERT INTO `visit_log` VALUES (18, 'EXIT', NULL, '2026-06-17 06:57:54.551929', 'mahaoran');
INSERT INTO `visit_log` VALUES (19, 'ENTRY', NULL, '2026-06-17 06:57:56.787185', 'mahaoran');
INSERT INTO `visit_log` VALUES (20, 'EXIT', NULL, '2026-06-17 06:57:58.562982', 'mahaoran');
INSERT INTO `visit_log` VALUES (21, 'EXIT', NULL, '2026-06-17 06:58:07.244177', 'mahaoran');
INSERT INTO `visit_log` VALUES (22, 'EXIT', NULL, '2026-06-17 10:17:02.404703', 'mahaoran');
INSERT INTO `visit_log` VALUES (23, 'EXIT', NULL, '2026-06-17 10:17:06.681035', 'mahaoran');
INSERT INTO `visit_log` VALUES (24, 'EXIT', NULL, '2026-06-17 10:27:04.293497', 'mahaoran');
INSERT INTO `visit_log` VALUES (25, 'ENTRY', NULL, '2026-06-19 03:52:16.324941', 'mahaoran');
INSERT INTO `visit_log` VALUES (26, 'EXIT', NULL, '2026-06-19 03:52:18.118008', 'mahaoran');
INSERT INTO `visit_log` VALUES (27, 'ENTRY', NULL, '2026-06-19 03:52:48.551163', 'mahaoran');
INSERT INTO `visit_log` VALUES (28, 'EXIT', NULL, '2026-06-19 03:52:50.420823', 'mahaoran');
INSERT INTO `visit_log` VALUES (29, 'ENTRY', NULL, '2026-06-19 04:24:09.025376', 'mahaoran');
INSERT INTO `visit_log` VALUES (30, 'ENTRY', NULL, '2026-06-19 04:24:12.383785', 'mahaoran');
INSERT INTO `visit_log` VALUES (31, 'EXIT', NULL, '2026-06-19 04:25:18.078651', 'mahaoran');
INSERT INTO `visit_log` VALUES (32, 'ENTRY', NULL, '2026-06-19 04:25:49.669948', 'mahaoran');

SET FOREIGN_KEY_CHECKS = 1;
