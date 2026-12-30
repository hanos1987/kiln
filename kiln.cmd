@echo off
rem Starts Kiln on Windows. The first run builds bin\kiln.exe from src\kiln.vibe with the Vibe compiler.
rem setlocal: what is set here does not stay behind in the window it was started from.
setlocal EnableExtensions DisableDelayedExpansion
call :find_home

if not defined KILN_VIBEC goto beside
rem quotes around the whole path are fine too
set "KILN_VIBEC=%KILN_VIBEC:"=%"
if exist "%KILN_VIBEC%" if not exist "%KILN_VIBEC%\*" goto have_vibec
echo kiln: KILN_VIBEC does not name a file: "%KILN_VIBEC%">&2
echo Set it to the full path of vibec.exe, or clear it with:  set KILN_VIBEC=>&2
exit /b 2

:beside
for %%F in ("%KILN_HOME%\..\vibe\bin\vibec.exe") do set "KILN_VIBEC=%%~fF"
if exist "%KILN_VIBEC%" goto have_vibec
set "beside=%KILN_VIBEC%"
set "KILN_VIBEC="
for %%F in (vibec.exe) do set "KILN_VIBEC=%%~$PATH:F"
if defined KILN_VIBEC goto have_vibec
echo kiln: cannot find the Vibe compiler, vibec.exe.>&2
echo Put the vibe folder next to the kiln folder, so that this file is there:>&2
echo   "%beside%">&2
echo or set KILN_VIBEC to the full path of vibec.exe, for example:>&2
echo   set KILN_VIBEC=C:\tools\vibe\bin\vibec.exe>&2
echo Vibe is at https://github.com/hanos1987/vibe>&2
exit /b 2

:have_vibec
for %%F in ("%KILN_VIBEC%") do set "KILN_VIBEC=%%~fF"
set "exe=%KILN_HOME%\bin\kiln.exe"
rem kiln.exe itself says whether it is newer than its source. Anything but yes builds it again.
if not exist "%exe%" goto build
"%exe%" --current >nul 2>&1
if not errorlevel 1 if errorlevel 0 goto start

:build
if not exist "%KILN_HOME%\bin\" mkdir "%KILN_HOME%\bin"
set "new=%KILN_HOME%\bin\kiln.new.%RANDOM%.exe"
call "%KILN_VIBEC%" "%KILN_HOME%\src\kiln.vibe" --target=windows -o "%new%"
if errorlevel 1 goto no_build
if not exist "%new%" goto no_build
move /y "%new%" "%exe%" >nul
if errorlevel 1 goto no_move

:start
"%exe%" %*
exit /b %errorlevel%

:no_build
echo kiln: could not build "%exe%">&2
echo with the compiler "%KILN_VIBEC%">&2
echo The lines above say why. An older Vibe cannot build Windows programs: get the newest one.>&2
exit /b 2

:no_move
echo kiln: could not replace "%exe%">&2
echo If Kiln is still running in another window, let it finish, then try again.>&2
exit /b 2

rem The folder of this file, without a \ at its end. Only inside a call is it right in every case:
rem started as "kiln" with quotes and found on PATH, this file would otherwise get the current folder.
:find_home
for %%F in ("%~dp0.") do set "KILN_HOME=%%~fF"
exit /b 0
