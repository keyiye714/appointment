package com.campus.visitor_system.exception; // 这行一定要有

import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ControllerAdvice;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.http.converter.HttpMessageNotReadableException;

@ControllerAdvice
public class GlobalExceptionHandler {

    @ExceptionHandler(HttpMessageNotReadableException.class)
    public ResponseEntity<String> handleJsonError(HttpMessageNotReadableException e) {
        System.err.println("【DEBUG】JSON 解析失败，详细原因如下：");
        e.printStackTrace(); 
        return ResponseEntity.status(400).body("JSON 解析失败: " + e.getMessage());
    }

    @ExceptionHandler(Exception.class)
    public ResponseEntity<String> handleGeneralError(Exception e) {
        System.err.println("【DEBUG】发生系统错误：");
        e.printStackTrace();
        return ResponseEntity.status(500).body("服务器内部错误: " + e.getMessage());
    }
}