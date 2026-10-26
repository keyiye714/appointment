package com.campus.visitor_system.util;

import com.campus.visitor_system.entity.VisitLog;
import com.campus.visitor_system.repository.VisitLogRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

/**
 * 操作日志写入。规格第 6 节要求管理员的操作全部留痕，
 * 各控制器都调这里，免得每处都 new 一个 VisitLog。
 * 写日志失败不该影响主业务，所以整段吞异常——日志丢了比操作回滚强。
 */
@Component
public class OpLogger {

    @Autowired private VisitLogRepository visitLogRepository;

    public void log(String operation, Long appointmentId, String operator, String detail) {
        try {
            VisitLog log = new VisitLog();
            log.setOperation(operation);
            log.setAppointmentId(appointmentId);
            log.setOperator(operator);
            log.setDetail(detail);
            visitLogRepository.save(log);
        } catch (Exception e) {
            System.err.println("[OPLOG] 写操作日志失败: " + e.getMessage());
        }
    }
}
