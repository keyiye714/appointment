package com.campus.visitor_system.repository;

import com.campus.visitor_system.entity.Appointment;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import java.time.LocalDate; // 必须导入 LocalDate
import java.util.List;

@Repository
public interface AppointmentRepository extends JpaRepository<Appointment, Long> {
    
    // 模糊查询
    List<Appointment> findByVisitorNameContaining(String name);

    // 按状态查询 (PENDING / APPROVED)
    List<Appointment> findByStatus(String status);

    // 根据通行码查询预约记录，用于门禁校验
    Appointment findByPassCode(String passCode);

    // 【新增】：根据状态、楼栋和房间号进行多条件筛选
    List<Appointment> findByStatusAndDormBuildingAndDormRoom(String status, String dormBuilding, String dormRoom);

    // 根据访客姓名查询
    List<Appointment> findByVisitorName(String visitorName);

    // === 【核心新增】：根据用户名查询，用于实现用户数据隔离 ===
    List<Appointment> findByUsername(String username);

    // === 【已修复】：根据访客姓名和日期查询，现在第二个参数类型为 LocalDate ===
    List<Appointment> findByVisitorNameAndVisitDate(String visitorName, LocalDate visitDate);

    /**
     * 同一访客当天的预约，用于时间冲突检测。
     * 必须按 username 查——visitorName 是真实姓名，重名的人会互相干扰。
     */
    List<Appointment> findByUsernameAndVisitDate(String username, LocalDate visitDate);

    // === 【新增】：预约按受访人账号精确投递，不再依赖楼栋房号字符串匹配 ===
    List<Appointment> findByHostUsernameOrderByVisitDateDesc(String hostUsername);

    List<Appointment> findByHostUsernameAndStatusOrderByVisitDateDesc(String hostUsername, String status);

    // === 【新增】：超时未离校的扫描 ===
    List<Appointment> findByStatusAndVisitDate(String status, LocalDate visitDate);

    // === 【新增】：删除区域前先看有没有预约还在引用它 ===
    long countByAreaId(Long areaId);
}