package com.campus.visitor_system.repository;

import com.campus.visitor_system.entity.User;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;
import java.util.List;
import java.util.Optional;

@Repository
public interface UserRepository extends JpaRepository<User, Long> {
    // 这个方法非常重要：你可以通过用户名直接找到用户对象
    Optional<User> findByUsername(String username);

    /** 手机号登录。手机号在 User 上是唯一约束，所以这里最多命中一条 */
    Optional<User> findByPhone(String phone);

    List<User> findByRole(String role);
}
