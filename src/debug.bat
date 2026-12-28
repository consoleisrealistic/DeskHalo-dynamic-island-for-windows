@echo off
cd /d "%~dp0"
where py >nul 2>nul
if errorlevel 1 (python main.py --debug %*) else (py -3 main.py --debug %*)
pause
