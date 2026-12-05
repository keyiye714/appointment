@echo off
setlocal
chcp 936 >nul
title 校园访客系统 - 安装 App

rem ---------- 找 hdc（DevEco Studio 自带） ----------
set "HDC="
for %%P in (
    "D:\sofeware\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe"
    "C:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe"
) do if exist %%P set "HDC=%%~P"
if not defined HDC (where hdc >nul 2>&1 && set "HDC=hdc")
if not defined HDC (
    echo [错误] 没找到 hdc。请先安装 DevEco Studio（含模拟器）
    pause
    exit /b 1
)

rem ---------- 找模拟器 ----------
set "TARGET="
for /f "delims=" %%T in ('"%HDC%" list targets 2^>nul ^| findstr /r "127.0.0.1"') do set "TARGET=%%T"
if not defined TARGET (
    echo [提示] 没检测到模拟器。请先在 DevEco 里启动 Device Emulator（如 Pura 90），再运行本脚本
    pause
    exit /b 1
)
echo 设备: %TARGET%

echo [1/3] 安装 App...
"%HDC%" -t %TARGET% install -r "%~dp0dist\MyApplication-unsigned.hap"
if errorlevel 1 (
    echo [错误] 安装失败，请确认上面报错信息
    pause
    exit /b 1
)

echo [2/3] 唤醒并解锁屏幕...
"%HDC%" -t %TARGET% shell power-shell wakeup
"%HDC%" -t %TARGET% shell uinput -T -m 660 2600 660 600 200

echo [3/3] 启动 App...
"%HDC%" -t %TARGET% shell aa start -a EntryAbility -b com.example.myapplication
echo.
echo 完成！App 里用 admin / visitor1 / 2302210601 等账号登录，密码 123456
echo 注意：App 通过 10.0.2.2:8080 访问本机后端，请先运行 一键启动访客系统.bat
pause
