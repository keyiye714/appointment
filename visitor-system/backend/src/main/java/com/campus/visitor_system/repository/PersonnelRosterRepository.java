package com.campus.visitor_system.repository;

import com.campus.visitor_system.entity.PersonnelRoster;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface PersonnelRosterRepository extends JpaRepository<PersonnelRoster, Long> {

    Optional<PersonnelRoster> findByCode(String code);

    List<PersonnelRoster> findByType(String type);

    /** 访客选人第一步：有哪些楼栋可选 */
    @Query("select distinct r.building from PersonnelRoster r "
         + "where r.building is not null and r.building <> '' order by r.building")
    List<String> findDistinctBuildings();

    /** 访客选人第二步：该楼栋下有哪些房间，进而带出姓名 */
    List<PersonnelRoster> findByBuildingOrderByRoomAsc(String building);
}
