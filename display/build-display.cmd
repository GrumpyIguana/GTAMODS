@echo off
call "C:\Program Files\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvars64.bat" >nul
if errorlevel 1 exit /b 1
cl.exe /nologo /O2 /MT /W4 /std:c++17 /DTEST_READER /Fe:CheckFrameLog.exe DisplayFirst.cpp || exit /b 1
cl.exe /nologo /O2 /MT /W4 /std:c++17 /LD /Fe:DisplayFirst.asi DisplayFirst.cpp /link /OUT:DisplayFirst.asi || exit /b 1
dumpbin /dependents DisplayFirst.asi | findstr /i ".dll"

