@echo off
cd /d "%~dp0"
where py >nul 2>nul && (set PY=py -3) || (set PY=python)
%PY% -m pip install --upgrade -r requirements.txt
if errorlevel 1 (echo.& echo install failed, scroll up for the reason& pause& exit /b 1)
echo.
echo installed. start it with run.bat
pause
