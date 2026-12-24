@echo off
rem Gets the newest version of 1v1 from GitHub and starts it. Your settings are
rem kept somewhere else, so they stay as they are.
setlocal
title 1v1
pushd "%~dp0"
set "releases=https://github.com/NOVKA188/1v1/releases"

set "have="
if exist Version.txt for /f "delims=" %%v in (Version.txt) do set "have=%%v"

rem Virus scanners that look into what you load, like Avast, keep this curl from
rem working unless it gets this option. An old one does not know it.
set "windows=%SystemRoot%\System32"
set "curl=%windows%\curl.exe --ssl-revoke-best-effort"
%curl% --version >nul 2>nul
if not %errorlevel%==0 set "curl=%windows%\curl.exe"

rem This address leads on to another one, which ends with the newest number.
echo Looking for a new version...
set "page="
for /f "delims=" %%p in ('%curl% -s -o nul --max-time 15 -w "%%{redirect_url}" %releases%/latest') do set "page=%%p"
if not defined page goto unknown
set "newest=%page:*/tag/v=%"
if "%newest%"=="%page%" goto unknown
if "%newest%"=="%have%" goto newest

rem The old version stays until all of the new one is here.
echo Getting version %newest%...
if exist 1v1-update rd /s /q 1v1-update
md 1v1-update 2>nul
if not exist 1v1-update goto locked
%curl% -L --fail --progress-bar --speed-time 30 -o 1v1-update\new.zip %releases%/download/v%newest%/1v1-windows.zip
if not %errorlevel%==0 goto failed
%windows%\tar.exe -xf 1v1-update\new.zip -C 1v1-update
if not %errorlevel%==0 goto failed
if not exist 1v1-update\1v1.exe goto failed
del 1v1-update\new.zip

rem Windows keeps a running program from being replaced.
:swap
move /y 1v1-update\1v1.exe . >nul 2>nul
if not exist 1v1-update\1v1.exe goto finish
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
echo Try again later, or get the game here: %releases%/latest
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
