package com.campus.visitor_system.config;

import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;

/**
 * 标在 Controller 类或方法上，声明允许哪些角色调用。
 * 不标注 = 不校验（登录、注册这类公开接口）。
 * 标了但 value 为空 = 只要登录即可，不限角色。
 */
@Target({ElementType.METHOD, ElementType.TYPE})
@Retention(RetentionPolicy.RUNTIME)
public @interface RequireRole {
    String[] value();
}
