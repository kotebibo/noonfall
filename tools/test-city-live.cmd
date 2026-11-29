@echo off
rem The city screens against net's real city server (T-139), headless: starts the live server
rem harness (game/scenes/city/tests/live_server.mts: the server on the chain's in-memory program,
rem on a port of its own) and drives every city flow and page through it, then stops it; then the
rem party board (lobby_live_checks.gd) on a harness of its own.
rem Needs "pnpm install" once, Node 24+ on PATH (or NODE_BIN) and Godot 4.7.2 (GODOT_BIN).
setlocal
if "%GODOT_BIN%"=="" (
  if exist "D:\dev\tools\godot\Godot_v4.7.2-stable_win64_console.exe" (
    set "GODOT_BIN=D:\dev\tools\godot\Godot_v4.7.2-stable_win64_console.exe"
  ) else (
    set "GODOT_BIN=godot"
  )
)
if "%NODE_BIN%"=="" set "NODE_BIN=node"
cd /d "%~dp0..\game"
if not exist ".godot\global_script_class_cache.cfg" "%GODOT_BIN%" --headless --path . --import >nul 2>&1
"%GODOT_BIN%" --headless --path . -s res://scenes/city/tests/city_live_checks.gd -- --node "%NODE_BIN%" %*
set "CODE=%ERRORLEVEL%"
rem The party board on the same harness, its clock on a Bell that wakes Morrowgrim (T-014, T-136).
"%GODOT_BIN%" --headless --path . -s res://scenes/lobby/tests/lobby_live_checks.gd -- --node "%NODE_BIN%" %*
if not "%ERRORLEVEL%"=="0" exit /b %ERRORLEVEL%
exit /b %CODE%
