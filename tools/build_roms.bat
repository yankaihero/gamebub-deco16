@echo off
setlocal enabledelayedexpansion
chcp 65001 >nul
echo ==========================================
echo   DECO-16 ROM Auto Builder (mra-tools-c)
echo ==========================================
if not exist "%~dp0mra.exe" (
    echo [ERROR] mra.exe not found in this folder!
    echo Download from: https://github.com/sebdel/mra-tools-c/releases
    pause
    exit /b 1
)
if not exist "%~dp0output" mkdir "%~dp0output"
set COUNT=0
for %%f in ("%~dp0*.mra") do (
    echo.
    echo [Building] %%~nxf ...
    "%~dp0mra.exe" -z "%~dp0." -O "%~dp0output" "%%f"
    if !errorlevel! equ 0 (
        set /a COUNT+=1
    ) else (
        echo [FAILED] %%~nxf - check if matching .zip exists.
    )
)
echo.
echo ==========================================
echo   Done! Generated !COUNT! ROM(s) in \output\
echo ==========================================
pause
