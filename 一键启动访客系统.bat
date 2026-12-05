@echo off
setlocal
chcp 936 >nul
title 校园访客系统 - 一键启动
set "DBPASS=123456"
rem 只有一处可能要改：上面 DBPASS（MySQL root 密码）。其余全自动探测。

rem ---------- 找 java（JDK 17+） ----------
set "JAVA="
for %%P in (
    "D:\sofeware\maven_ HBuilderX\zulu23.30.13-ca-jdk23.0.1-win_x64\bin\java.exe"
    "C:\Program Files\Java\jdk-17\bin\java.exe"
    "C:\Program Files\Java\jdk-21\bin\java.exe"
    "C:\Program Files\Eclipse Adoptium\jdk-17\bin\java.exe"
    "C:\Program Files\Eclipse Adoptium\jdk-21\bin\java.exe"
) do if exist %%P set "JAVA=%%~P"
if not defined JAVA (where java >nul 2>&1 && set "JAVA=java")
if not defined JAVA (
    echo [错误] 没找到 JDK 17+，请安装后重试
    pause
    exit /b 1
)

rem ---------- 找 mysql 客户端 ----------
set "MYSQL="
for %%P in (
    "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe"
    "C:\Program Files\MySQL\MySQL Server 8.1\bin\mysql.exe"
    "C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe"
    "C:\Users\45715\mysql-8.0.46-winx64\bin\mysql.exe"
) do if exist %%P set "MYSQL=%%~P"
if not defined MYSQL (where mysql >nul 2>&1 && set "MYSQL=mysql")
if not defined MYSQL (
    echo [错误] 没找到 mysql.exe，请安装 MySQL 后重试
    pause
    exit /b 1
)

echo [1/4] 检查 MySQL80 服务...
sc query MySQL80 | findstr "RUNNING" >nul
if errorlevel 1 (
    echo       MySQL 未运行，正在请求管理员权限启动...
    powershell -NoProfile -Command "Start-Process net -ArgumentList 'start','MySQL80' -Verb RunAs -Wait"
    timeout /t 3 /nobreak >nul
)
sc query MySQL80 | findstr "RUNNING" >nul
if errorlevel 1 (
    echo [错误] MySQL80 启动失败，请手动启动 MySQL 服务
    pause
    exit /b 1
)
echo       MySQL 已运行

echo [2/4] 检查数据库...
"%MYSQL%" -uroot -p%DBPASS% -e "USE campus_visitor" >nul 2>&1
if errorlevel 1 (
    echo       首次运行，正在导入全部演示数据（约 10 秒）...
    "%MYSQL%" -uroot -p%DBPASS% < "%~dp0campus_visitor_backup.sql"
    if errorlevel 1 (
        echo [错误] 数据导入失败，请检查 MySQL 密码是否为 123456（可改本脚本第 4 行）
        pause
        exit /b 1
    )
    echo       数据导入完成
) else (
    echo       数据库已存在
)

set "JAR=%~dp0dist\visitor-system.jar"
if not exist "%JAR%" set "JAR=%~dp0visitor-system\backend\target\visitor-system-0.0.1-SNAPSHOT.jar"

echo [3/4] 启动后端（端口 8080）...
netstat -ano | findstr ":8080" | findstr "LISTENING" >nul
if errorlevel 1 (
    if not exist "%~dp0visitor-system\backend\logs" mkdir "%~dp0visitor-system\backend\logs"
    set DB_USERNAME=root
    set DB_PASSWORD=%DBPASS%
    set JWT_SECRET=campusVisitorSecretKey2026CampusVisitorSecretKey2026
    start "visitor-backend" /min cmd /c ""%JAVA%" -jar "%JAR%" > "%~dp0visitor-system\backend\logs\backend-run.log" 2>&1"
    echo       后端启动中...
) else (
    echo       后端已在运行，跳过
)

echo [4/4] 等待后端就绪...
set /a cnt=0
:wait
timeout /t 2 /nobreak >nul
curl -s -o nul http://127.0.0.1:8080/api/announcements
if errorlevel 1 (
    set /a cnt+=1
    if %cnt% lss 30 goto wait
    echo [错误] 后端 60 秒内未就绪，请查看 visitor-system\backend\logs\backend-run.log
    pause
    exit /b 1
)

echo.
echo ============================================================
echo   校园访客系统已就绪！
echo   演示账号（密码都是 123456）：
echo     管理员  admin
echo     门卫    guard_east / guard_west
echo     访客    visitor1
echo     受访人  2302210601（张三）等学号
echo.
echo   客户端：先在 DevEco 里启动模拟器，再双击 安装App.bat
echo ============================================================
pause
