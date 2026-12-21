@echo off
setlocal
cd /d "%~dp0"
"%LOCALAPPDATA%\Programs\Python\Python311\python.exe" "%~dp0OfflineLab\mods\Highline-P34\web_audio.py"
if errorlevel 1 pause
