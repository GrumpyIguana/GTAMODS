@echo off
setlocal
cd /d "%~dp0"
"%LOCALAPPDATA%\Programs\Python\Python311\python.exe" "%~dp0Install-Swing.py"
if errorlevel 1 (
 echo P34 could not be installed. No game launched.
 pause
 exit /b 1
)
"%LOCALAPPDATA%\Programs\Python\Python311\python.exe" "%~dp0web_audio.py"
exit /b %errorlevel%
