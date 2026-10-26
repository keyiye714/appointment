package com.campus.visitor_system.controller;

import com.campus.visitor_system.config.RequireRole;
import com.campus.visitor_system.entity.VisitLog;
import com.campus.visitor_system.repository.VisitLogRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.*;

import java.util.List;

/**
 * 操作日志查询。原来这个控制器只有个 POST /api/appointments/log（旧版访客进出日志，
 * 前端从来没调过，属于死代码），现在换成规格第 6 节要求的操作日志。
 */
@RestController
@RequestMapping("/api/admin/logs")
public class VisitLogController {

    @Autowired private VisitLogRepository visitLogRepository;

    @GetMapping
    @RequireRole("ADMIN")
    public List<VisitLog> list(@RequestParam(required = false) String operation) {
        return isBlank(operation)
                ? visitLogRepository.findAllByOrderByLogTimeDesc()
                : visitLogRepository.findByOperationOrderByLogTimeDesc(operation);
    }

    private boolean isBlank(String s) {
        return s == null || s.trim().isEmpty();
    }
}
