@echo off
setlocal
title Highline DH3
set "ROOT=%~dp0DisplayFirst"
set "SWING=%~dp0."
set "STARTSAVE=%~dp0..\Reset Start"
set "LARP_DATA_DIR=%~dp0Sessions\Swing-%RANDOM%-%RANDOM%-%RANDOM%"
set "AUTO=7952987A\saves\0009000000000001\00000000-0000-0000-0000-00007952987a\SARC0015~f3ad35e1a05a7da0\v108\0"
if not exist "%STARTSAVE%\%AUTO%" goto missing
if not exist "%STARTSAVE%\7952987A\saves\0009000000000001\00000000-0000-0000-0000-00007952987a\SARC0015~f3ad35e1a05a7da0\v108\1" goto missing
set "LARP_CACHE_DIR=<CACHE>"
set "LARP_FRAME_RATE=60"
set "LARP_DLSS_PATH=%ROOT%\bin\dlss"
set "LARP_FSR_PATH=%ROOT%\bin\fsr"
set "LARP_DS_TRIGGERS=1"
set "LARP_PROMPTS=auto"
set "LARP_D3D12_DRED=0"
set "LARP_NO_MODS="
set "LARP_SCRIPTS=0"
if not exist "%ROOT%\mods\DisplayFirst.asi" goto missing
if not exist "%SWING%\mods\RhaiHook.asi" goto missing
if not exist "%SWING%\mods\RhaiHook\scripts\highline.rhai" goto missing
if not exist "%ROOT%\bin\larp.exe" goto missing
if exist "%LOCALAPPDATA%\larp\mods\*.asi" goto conflict
if exist "%LOCALAPPDATA%\larp\mods\*.dll" goto conflict
if exist "%ROOT%\bin\mods\*.asi" goto conflict
if exist "%ROOT%\bin\mods\*.dll" goto conflict
if exist "%ROOT%\mods\*.dll" goto conflict
for %%F in ("%ROOT%\mods\*.asi") do if /I not "%%~nxF"=="DisplayFirst.asi" goto conflict
for %%F in ("%SWING%\mods\RhaiHook\scripts\*.rhai") do if /I not "%%~nxF"=="highline.rhai" goto conflict
if /i not "%~1"=="--prepare-only" (
  "%SystemRoot%\System32\tasklist.exe" /FI "IMAGENAME eq larp.exe" /NH | "%SystemRoot%\System32\find.exe" /I "larp.exe" >nul
  if not errorlevel 1 goto running
)
set "GAME=<GAME>\game_scarlett_master.exe"
if /i "%~1"=="--prepare-only" goto prepare
if not exist "%ROOT%\bin\larp.exe" goto missing
if not exist "%GAME%" goto missing
:prepare
if exist "%LARP_DATA_DIR%" goto copyerror
mkdir "%LARP_DATA_DIR%" || goto copyerror
"%SystemRoot%\System32\robocopy.exe" "%STARTSAVE%" "%LARP_DATA_DIR%" /E /R:1 /W:1 /XJ /NFL /NDL /NJH /NJS /NP
if errorlevel 2 goto copyerror
"%SystemRoot%\System32\fc.exe" /B "%STARTSAVE%\%AUTO%" "%LARP_DATA_DIR%\%AUTO%" >nul
if errorlevel 1 goto copyerror
rem Only the new session gets the performance settings. F10 still controls frame generation.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -Command "$ErrorActionPreference='Stop'; $path=Join-Path $env:LARP_DATA_DIR '7952987A\settings.ini'; $text=[IO.File]::ReadAllText($path); $values=@{resolution='1920x1080';frame_rate='60';upscaler='dlss';upscaler_mode='performance';frame_generation='2x';frame_generator='dlss';reflex='on';motion_blur='off';gamma='9';exposure='+0.75';rt_dynamic_shadows='off';shadow_particle_shadows='off';particle_quality='low';volumetrics_quality='low';grass_lod='0.5';object_detail_distance='0.75'}; foreach($key in $values.Keys){ $pat='(?m)^'+$key+'[ \t]*=[^\r\n]*'; if([regex]::Matches($text,$pat).Count -ne 1){throw ('Unknown setting '+$key)}; $text=[regex]::Replace($text,$pat,($key+' = '+$values[$key])) }; [IO.File]::WriteAllText($path,$text,[Text.UTF8Encoding]::new($false))"
if errorlevel 1 goto copyerror
echo 1080p - DLSS Performance - 60 FPS cap - MVFG 3x - Reflex on
echo F9 shows performance. F10 lets you switch off frame generation.
echo Display first - waiting for the game to show frames before loading Highline.
echo Highline / on foot only. Wait for DH3 READY before swinging.
echo RB + D-pad Left toggles Highline. RB + D-pad Down or F7 toggles physics debug.
echo Hold RT to attach. Hold A to pull, release A to coast. Release RT to detach.
echo Fresh Penthouse save in "%LARP_DATA_DIR%"
if /i "%~1"=="--prepare-only" exit /b 0
cd /d "%ROOT%" || goto missing
echo Each launch resets progress. Previous runs are kept in Sessions. Leave this window open until you exit.
"%ROOT%\bin\larp.exe" run "%GAME%" --execute --console series-s -- -skipToIIS > "<PROFILE>\play-swing-display.log" 2>&1
if errorlevel 1 goto failed
exit /b 0
:failed
echo Launch stopped. See play-swing-display.log.
pause
exit /b 1
:copyerror
echo Could not prepare a fresh save. Game not started.
if /i "%~1"=="--prepare-only" exit /b 1
pause
exit /b 1
:missing
if /i "%~1"=="--prepare-only" exit /b 1
echo Cannot find the separate saves or game files. No game started.
pause
exit /b 1

:running
echo Close your current LarpCity session before starting Swing.
pause
exit /b 1
:conflict
echo Another plugin or script is present. Highline stopped to avoid loading both.
if /i "%~1"=="--prepare-only" exit /b 1
pause
exit /b 1


