package com.campus.visitor_system.entity;

import jakarta.persistence.*; // 如果你用的是 Spring Boot 3.x，用 jakarta；如果是老版本用 javax

@Entity
@Table(name = "users")
public class User {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    
    /** 唯一。seed.sql 靠它做 INSERT IGNORE 的幂等，少了这个每次启动都会插一批重复账号 */
    @Column(unique = true)
    private String username;
    private String password;

    /** VISITOR 访客 / HOST 受访人 / GUARD 门卫 / ADMIN 管理员 */
    private String role;

    @Column(name = "real_name")
    private String realName;

    /**
     * 手机号。学生和访客都能用它登录，所以必须唯一——
     * 否则「手机号+密码」根本定位不到是哪个账号。
     */
    @Column(unique = true)
    private String phone;

    /** ACTIVE 正常 / DISABLED 已禁用。管理员封禁账号时置 DISABLED */
    private String status = "ACTIVE";

    // 受访人的住处，注册时从名册写入，本人不可填
    @Column(name = "building")
    private String building;

    @Column(name = "room_number")
    private String roomNumber;

    // 无参构造方法（JPA必须）
    public User() {}

    // Getter 和 Setter 方法
    public Long getId() { return id; }
    public void setId(Long id) { this.id = id; }
    
    public String getUsername() { return username; }
    public void setUsername(String username) { this.username = username; }
    
    public String getPassword() { return password; }
    public void setPassword(String password) { this.password = password; }
    
    public String getRole() { return role; }
    public void setRole(String role) { this.role = role; }

    // 新增字段的 Getter 和 Setter
    public String getBuilding() { return building; }
    public void setBuilding(String building) { this.building = building; }

    public String getRoomNumber() { return roomNumber; }
    public void setRoomNumber(String roomNumber) { this.roomNumber = roomNumber; }

    public String getRealName() { return realName; }
    public void setRealName(String realName) { this.realName = realName; }

    public String getPhone() { return phone; }
    public void setPhone(String phone) { this.phone = phone; }

    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
}