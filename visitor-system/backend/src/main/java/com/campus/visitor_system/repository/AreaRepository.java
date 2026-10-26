package com.campus.visitor_system.repository;

import com.campus.visitor_system.entity.Area;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface AreaRepository extends JpaRepository<Area, Long> {

    /** 访客端下拉列表用：只取启用中的，按管理员设定的顺序 */
    List<Area> findByEnabledTrueOrderBySortOrderAscIdAsc();

    Optional<Area> findByName(String name);
}
