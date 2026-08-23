@echo off
cd /d "%~dp0"
echo ==============================================
echo   Jai LeetCode  (compiling + starting)
echo ==============================================
C:\jai\bin\jai.exe server.jai -release
if errorlevel 1 (
    echo.
    echo Compile failed. Check the error above.
    pause
    exit /b 1
)
echo.
echo Starting server at http://localhost:8080
echo Press Ctrl+C to stop.
echo.
server.exe
