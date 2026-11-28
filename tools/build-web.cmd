@echo off
rem Exports the Web preset to build\web (single-threaded, so any static host can serve it), then
rem writes .gz copies of the big files, which the server sends to browsers that accept gzip.
rem Set GODOT_BIN to your Godot 4.7.2 console binary, or put it on PATH as "godot". The 4.7.2
rem web export templates must be installed.
setlocal
if "%GODOT_BIN%"=="" (
  if exist "D:\dev\tools\godot\Godot_v4.7.2-stable_win64_console.exe" (
    set "GODOT_BIN=D:\dev\tools\godot\Godot_v4.7.2-stable_win64_console.exe"
  ) else (
    set "GODOT_BIN=godot"
  )
)
cd /d "%~dp0.."
if not exist "build\web" mkdir "build\web"
rem The export path is relative to the project folder, game\.
"%GODOT_BIN%" --headless --path game --export-release "Web" ../build/web/index.html
if errorlevel 1 exit /b 1
if not exist "build\web\index.wasm" (
  echo build-web: the export wrote no index.wasm 1>&2
  exit /b 1
)
rem The art packs and the music and ambience streams the Web preset leaves out (client lane's
rem tools\art\web_packs.py: build\web\packs\ and build\web\stream\). Until that script is on
rem this branch every asset stays in index.pck, so the build still runs.
if exist "%~dp0art\web_packs.py" (
  python "%~dp0art\web_packs.py" --export
  if errorlevel 1 exit /b 1
) else (
  echo build-web: no tools\art\web_packs.py here; every asset stays in index.pck
)
python "%~dp0gzip_web.py"
exit /b %ERRORLEVEL%
