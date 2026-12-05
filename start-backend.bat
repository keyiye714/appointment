@echo off
chcp 936 >nul
rem ============================================================
rem  校园访客系统 - 后台启动后端（静默、无 pause，供计划任务调用�?rem  特点�?) 已在运行则直接退出，不重复起
rem        2) java 意外退出后 5 秒自动拉起（守护�?rem        3) 所有输出写�?logs\backend-run.log
rem ============================================================
set "BASE=D:\fangke\appointment"
set "BACKEND=%BASE%\visitor-system\backend"
set "JAR=%BACKEND%\target\visitor-system-0.0.1-SNAPSHOT.jar"
set "LOG=%BACKEND%\logs\backend-run.log"

netstat -ano | findstr ":8080" | findstr "LISTENING" >nul
if not errorlevel 1 exit /b 0

if not exist "%BACKEND%\logs" mkdir "%BACKEND%\logs"
cd /d "%BACKEND%"

set "JAVA=java"
where java >nul 2>&1
if errorlevel 1 (
    if exist "D:\jdk\bin\java.exe" (
        set "JAVA=D:\jdk\bin\java.exe"
    ) else (
        echo [%date% %time%] 找不�?java，请�?JDK �?bin 目录加进 PATH >> "%LOG%"
        exit /b 1
    )
)

:loop
echo [%date% %time%] 启动后端 >> "%LOG%"
"%JAVA%" -jar "%JAR%" --server.port=8080 >> "%LOG%" 2>&1
echo [%date% %time%] 后端进程退出，5 秒后重启 >> "%LOG%"
timeout /t 5 /nobreak >nul
goto loop
