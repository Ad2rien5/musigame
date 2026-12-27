@echo off
rem Starts Musigame with LOVE 11.5, wherever it is installed.
cd /d "%~dp0"
set "LOVE="
for %%P in ("%ProgramFiles%\LOVE\love.exe" "%ProgramFiles(x86)%\LOVE\love.exe" "%LOCALAPPDATA%\Programs\LOVE\love.exe" "%USERPROFILE%\scoop\apps\love\current\love.exe") do if not defined LOVE if exist "%%~P" set "LOVE=%%~P"
if not defined LOVE for /f "delims=" %%P in ('where love.exe 2^>nul') do if not defined LOVE set "LOVE=%%P"
if not defined LOVE (
  echo Musigame needs LOVE 11.5. Install it from https://love2d.org and start this file again.
  pause
  exit /b 1
)
if "%~1"=="" (start "" "%LOVE%" src\game) else ("%LOVE%" src\game %*)
