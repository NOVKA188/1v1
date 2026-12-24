@echo off
rem Gets the newest version of 1v1 from GitHub and starts it. Your settings are
rem kept somewhere else, so they stay as they are.
setlocal
title 1v1
pushd "%~dp0"
set "from=https://github.com/NOVKA188/1v1/raw/HEAD/release"

rem The program itself only changes along with Godot, so most of the time a new
rem version is small. The size of the program tells which one is here.
set "have="
if exist 1v1.pck if exist Version.txt for /f %%v in (Version.txt) do set "have=%%v"
for %%f in (1v1.exe) do set "size=%%~zf"

rem Virus scanners that look into what you load, like Avast, keep this curl from
rem working unless it gets this option. An old one does not know it.
set "windows=%SystemRoot%\System32"
set "curl=%windows%\curl.exe --ssl-revoke-best-effort"
%curl% --version >nul 2>nul
if not %errorlevel%==0 set "curl=%windows%\curl.exe"
set "curl=%curl% -L --fail"

echo Looking for a new version...
set "newest="
for /f "tokens=1,2" %%a in ('%curl% -s --max-time 15 %from%/Version.txt') do (
	set "newest=%%a"
	set "needs=%%b"
)
if not defined newest goto unknown
if "%newest% %needs%"=="%have% %size%" goto newest

rem The old version stays until all of the new one is here.
echo Getting version %newest%...
if exist 1v1-update rd /s /q 1v1-update
md 1v1-update 2>nul
if not exist 1v1-update goto locked
set "files=1v1-update.zip"
if not "%needs%"=="%size%" set "files=1v1-windows.zip 1v1-update.zip"
for %%z in (%files%) do (
	%curl% --progress-bar --speed-time 30 -o 1v1-update\%%z %from%/%%z
	if errorlevel 1 goto failed
	%windows%\tar.exe -xf 1v1-update\%%z -C 1v1-update
	if errorlevel 1 goto failed
	del 1v1-update\%%z
)
if exist 1v1-update\1v1.exe for %%f in (1v1-update\1v1.exe) do set "size=%%~zf"
if not "%needs%"=="%size%" goto failed
if not exist 1v1-update\1v1.pck goto failed

rem Nothing may change under a running game.
:swap
%windows%\tasklist.exe /fi "imagename eq 1v1.exe" 2>nul | %windows%\find.exe "1v1.exe" >nul
if not %errorlevel%==0 move /y 1v1-update\1v1.* . >nul 2>nul
if not exist 1v1-update\1v1.* goto finish
echo Close the game, then press a key here.
pause >nul
goto swap

:unknown
echo Could not find out which version is the newest. Are you online?
goto by_hand

:failed
rd /s /q 1v1-update
echo The download did not work.

:by_hand
echo Try again later, or get the game here: %from%/1v1-windows.zip
goto old

:locked
echo Nothing can be saved in this folder. Move the game to another one, like Documents.

:old
if not exist 1v1.exe pause & exit /b 1
echo Press a key to start the version you have.
pause >nul
goto play

:newest
echo You have the newest version, %have%.

:play
start "" 1v1.exe
%windows%\timeout.exe /t 3 >nul 2>nul
exit /b 0

rem Now this file gets replaced as well. Windows reads it one line at a time, but a
rem block like this in one go, so everything that is left to do has to be in here.
:finish
(
	move /y 1v1-update\*.* . >nul 2>nul
	rd /s /q 1v1-update
	start "" 1v1.exe
	exit /b 0
)
