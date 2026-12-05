@echo off
chcp 936 >nul
title 校园访客系统 - 一键启�?echo ============================================
echo   校园访客系统 一键启动（App 配套后端�?echo ============================================
echo.

echo [1/3] 检�?MySQL80 服务...
sc query MySQL80 | findstr "RUNNING" >nul
if errorlevel 1 (
    echo       MySQL 未运行，正在请求管理员权限启�?..
    powershell -NoProfile -Command "Start-Process net -ArgumentList 'start','MySQL80' -Verb RunAs -Wait"
    timeout /t 3 /nobreak >nul
)
sc query MySQL80 | findstr "RUNNING" >nul
if errorlevel 1 (
    echo [错误] MySQL80 启动失败，请右键本脚�?以管理员身份运行"后重�?    pause
    exit /b 1
)
echo       MySQL80 已运�?
echo [2/3] 启动后端服务（端�?8080�?..
netstat -ano | findstr ":8080" | findstr "LISTENING" >nul
if errorlevel 1 (
    cd /d "D:\fangke\appointment\visitor-system\backend"
    start "visitor-backend" /min cmd /c "java -jar target\visitor-system-0.0.1-SNAPSHOT.jar --server.port=8080 > logs\backend-run.log 2>&1"
    echo       后端启动�?..
) else (
    echo       后端已在运行，跳过启�?)

echo [3/3] 等待后端就绪...
set /a cnt=0
:wait
timeout /t 2 /nobreak >nul
curl -s -o nul http://127.0.0.1:8080/api/announcements
if errorlevel 1 (
    set /a cnt+=1
    if %cnt% lss 30 goto wait
    echo [错误] 后端 60 秒内未就绪，请查�?logs\backend-run.log
    pause
    exit /b 1
)
echo.
echo ============================================
echo   启动成功�?echo   模拟�?App 直接登录即可（服务器地址 10.0.2.2:8080 已内置）
echo   账号：admin / visitor1 / 2302210601 / guard_east
echo   密码�?23456
echo ============================================
pause
