@echo off
REM Reproductor de la limitacion de toggle de xsim 2025.2 (ver repro_toggle.sv).
REM Corre el mismo diseno dos veces: sin bind y con un modulo ligado por bind.
REM Uso (desde la raiz del repo, con settings64.bat cargado):
REM   sim\xsim\repro_toggle\run.bat

setlocal
set R=..\..\..
set H=%R%\sim\xsim\repro_toggle
if not exist sim\out\repro_toggle mkdir sim\out\repro_toggle
pushd sim\out\repro_toggle

call :case sin_bind
if errorlevel 1 goto :fail
call :case con_bind checker_bind.sv
if errorlevel 1 goto :fail
popd
exit /b 0

:case
echo ==== %1 ====
if exist %1 rmdir /s /q %1
mkdir %1
pushd %1
set EXTRA=
if not "%2"=="" set EXTRA=..\%H%\%2
call xvlog -sv ..\%R%\rtl\sync_2ff.sv ..\%H%\repro_toggle.sv %EXTRA% > compile.log 2>&1
if errorlevel 1 (popd & exit /b 1)
call xelab tb -s repro_snap --timescale 1ns/1ps --cc_type t --cov_db_name repro >> compile.log 2>&1
if errorlevel 1 (popd & exit /b 1)
call xsim repro_snap -R -log sim.log > nul 2>&1
findstr /C:"[REPRO]" sim.log
call xcrg -cov_db_dir . -cov_db_name repro -report_dir cov -log xcrg.log > nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -File ..\%H%\show_toggle.ps1 cov\codeCoverageReport
popd
exit /b 0

:fail
echo == FALLO de compilacion o elaboracion: ver sim\out\repro_toggle\*\compile.log ==
popd
exit /b 1
