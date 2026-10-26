package com.campus.visitor_system.entity;

import jakarta.persistence.*;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * 校内人员名册：学生与教职工统一放这里。
 * 受访人注册时按「编号 + 姓名」比对，比对通过才允许建账号。
 */
@Data
@NoArgsConstructor
@Entity
@Table(name = "personnel_roster")
public class PersonnelRoster {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    /** 学号 / 工号，唯一 */
    @Column(nullable = false, unique = true, length = 32)
    private String code;

    @Column(nullable = false, length = 50)
    private String name;

    /** STUDENT 学生 / STAFF 教职工 */
    @Column(nullable = false, length = 16)
    private String type = "STUDENT";

    /** 住处，注册成功后写入 users，本人不可填 */
    private String building;

    private String room;

    /** 是否已注册账号，防止一个编号注册多次 */
    @Column(nullable = false)
    private Boolean registered = false;

    /**
     * 该编号注册后的登录账号名，未注册时为空。
     * 访客端的预约就是按这个投递的——没有它，访客只知道学号，找不到人。
     */
    @Column(length = 50)
    private String username;
}
