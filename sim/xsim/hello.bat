@echo off
REM Hello world de UVM en Vivado xsim (Windows).
REM Correr desde la raiz del repo, en cmd (no en la Tcl Shell de Vivado):
REM   call <ruta de instalacion>\2025.2\Vivado\settings64.bat
REM   sim\xsim\hello.bat

setlocal
if not exist sim\out\xsim_hello mkdir sim\out\xsim_hello
pushd sim\out\xsim_hello

call xvlog -sv -L uvm ..\..\..\tb\hello\hello_uvm.sv
if errorlevel 1 goto :fail
call xelab hello_top -L uvm -s hello_snap --timescale 1ns/1ps
if errorlevel 1 goto :fail
call xsim hello_snap -R
if errorlevel 1 goto :fail

popd
echo.
echo == Busca "UVM funcionando" y "UVM_ERROR :    0" arriba ==
exit /b 0

:fail
popd
echo == FALLO: revisa el log de arriba ==
exit /b 1
