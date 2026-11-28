@echo off
rem Runs the simulation test suite headless. Set GODOT_BIN to your Godot 4.7.2 console binary,
rem or put it on PATH as "godot".
setlocal
if "%GODOT_BIN%"=="" (
  if exist "D:\dev\tools\godot\Godot_v4.7.2-stable_win64_console.exe" (
    set "GODOT_BIN=D:\dev\tools\godot\Godot_v4.7.2-stable_win64_console.exe"
  ) else (
    set "GODOT_BIN=godot"
  )
)
cd /d "%~dp0..\game"
if not exist ".godot\global_script_class_cache.cfg" "%GODOT_BIN%" --headless --path . --import >nul 2>&1
rem A printed SCRIPT ERROR fails the run even when the checks passed (lead, 2026-11-28).
set "LOG=%TEMP%\noonfall-test-sim-%RANDOM%.log"
"%GODOT_BIN%" --headless --path . -s res://sim/tests/run_all.gd > "%LOG%" 2>&1
set "CODE=%ERRORLEVEL%"
type "%LOG%"
findstr /c:"SCRIPT ERROR" "%LOG%" >nul && (del "%LOG%" & echo FAILED: a SCRIPT ERROR was printed, see above & exit /b 1)
del "%LOG%"
exit /b %CODE%
