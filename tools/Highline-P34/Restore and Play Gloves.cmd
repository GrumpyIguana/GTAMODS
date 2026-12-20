@echo off
setlocal
cd /d "%~dp0"
"%LOCALAPPDATA%\Programs\Python\Python311\python.exe" "%~dp0Restore-Gloves.py"
if errorlevel 1 (
 echo P34 could not be installed. No game launched.
 pause
 exit /b 1
)
"%LOCALAPPDATA%\Programs\Python\Python311\python.exe" "%~dp0..\Highline-P33\ambience.py"
exit /b %errorlevel%
