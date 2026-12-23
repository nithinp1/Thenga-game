@echo off
setlocal
set "editor=%LOCALAPPDATA%\Programs\Godot\4.8-stable\Godot_v4.8-stable_win64.exe"
if not exist "%editor%" (
  echo Open game\project.godot with Godot 4.8. See README.md for setup.
  pause
  exit /b 1
)
start "THENGA editor" "%editor%" --editor --path "%~dp0game" res://main.tscn
