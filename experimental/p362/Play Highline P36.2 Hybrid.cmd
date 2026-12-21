@echo off
setlocal
if /i "%~1"=="--cpu" set "HIGHLINE_CPU_HANDS=1"
cd /d "%~dp0"
"%LOCALAPPDATA%\Programs\Python\Python311\python.exe" "%~dp0OfflineLab\mods\Highline-P362\web_audio.py"
exit /b %errorlevel%
