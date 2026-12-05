@echo off
rem ============================================================
rem  Campus visitor system - backend launcher
rem  Auto-detects java and mysql, no path editing needed in most
rem  cases. Only edit DBPASS if your MySQL root password differs.
rem  First run: restores campus_visitor DB from the snapshot
rem  campus_visitor_backup.sql (project root) if it is missing.
rem ============================================================
setlocal
set "DBPASS=123456"

rem ---- find java (JDK 17+): known locations first, then PATH ----
set "JAVA="
for %%P in (
    "D:\sofeware\maven_ HBuilderX\zulu23.30.13-ca-jdk23.0.1-win_x64\bin\java.exe"
    "C:\Program Files\Java\jdk-17\bin\java.exe"
    "C:\Program Files\Java\jdk-21\bin\java.exe"
    "C:\Program Files\Eclipse Adoptium\jdk-17\bin\java.exe"
    "C:\Program Files\Eclipse Adoptium\jdk-21\bin\java.exe"
) do if exist %%P set "JAVA=%%~P"
if not defined JAVA (
    where java >nul 2>&1 && set "JAVA=java"
)
if not defined JAVA (
    echo [run-backend] No JDK 17+ found. Install one or edit this script.
    pause
    exit /b 1
)

rem ---- find mysql client: known locations first, then PATH ----
set "MYSQL="
for %%P in (
    "C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe"
    "C:\Program Files\MySQL\MySQL Server 8.1\bin\mysql.exe"
    "C:\Program Files\MySQL\MySQL Server 8.4\bin\mysql.exe"
    "C:\Users\45715\mysql-8.0.46-winx64\bin\mysql.exe"
) do if exist %%P set "MYSQL=%%~P"
if not defined MYSQL (
    where mysql >nul 2>&1 && set "MYSQL=mysql"
)
if not defined MYSQL (
    echo [run-backend] mysql.exe not found. Install MySQL or edit this script.
    pause
    exit /b 1
)

cd /d %~dp0

"%MYSQL%" -uroot -p%DBPASS% -e "USE campus_visitor" >nul 2>&1
if errorlevel 1 (
    echo [run-backend] campus_visitor not found, restoring from campus_visitor_backup.sql ...
    "%MYSQL%" -uroot -p%DBPASS% < "%~dp0..\..\campus_visitor_backup.sql"
    if errorlevel 1 (
        echo [run-backend] restore failed, check MySQL service and password
        pause
        exit /b 1
    )
    echo [run-backend] restore done
)

set DB_USERNAME=root
set DB_PASSWORD=%DBPASS%
set JWT_SECRET=campusVisitorSecretKey2026CampusVisitorSecretKey2026
if not exist logs mkdir logs
"%JAVA%" -jar target\visitor-system-0.0.1-SNAPSHOT.jar > logs\backend-run.log 2>&1
