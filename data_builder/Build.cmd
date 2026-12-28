@echo off
cd /d "%~dp0"
where py >nul 2>&1
if errorlevel 1 (
    python setup_data.py %*
) else (
    py -3 setup_data.py %*
)
set result=%errorlevel%
pause
exit /b %result%
