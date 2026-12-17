@echo off
REM Corre un test UVM en Vivado xsim (Windows).
REM Uso (desde la raiz del repo, con settings64.bat cargado):
REM   sim\xsim\uvm.bat                       wr_fill_test, semilla 1
REM   sim\xsim\uvm.bat wr_fill_test 7        semilla 7
REM   sim\xsim\uvm.bat wr_fill_test 1 BUG_3  con un bug inyectado
REM Relaciones de reloj (opcional, en ps), antes de llamar:
REM   set WCLK_PS=5000
REM   set RCLK_PS=40000

setlocal
set TEST=%1
if "%TEST%"=="" set TEST=wr_fill_test
set SEED=%2
if "%SEED%"=="" set SEED=1
set DEF=
if not "%3"=="" set DEF=-d %3

set R=..\..\..
if not exist sim\out\xsim_uvm mkdir sim\out\xsim_uvm
pushd sim\out\xsim_uvm

call xvlog -sv -L uvm -d ASYNC_FIFO_UVM %DEF% -i %R%\tb ^
  %R%\rtl\sync_2ff.sv %R%\rtl\fifo_mem.sv %R%\rtl\wptr_full.sv %R%\rtl\rptr_empty.sv %R%\rtl\async_fifo.sv ^
  %R%\sva\async_fifo_sva.sv %R%\sva\bind_async_fifo.sv ^
  %R%\tb\if\fifo_wr_if.sv %R%\tb\if\fifo_rd_if.sv ^
  %R%\tb\fifo_pkg.sv %R%\tb\tb_top.sv
if errorlevel 1 goto :fail
call xelab tb_top -L uvm -s fifo_snap --timescale 1ns/1ps
if errorlevel 1 goto :fail

REM cmd parte los argumentos en '=', asi que las opciones van en un archivo (-f)
> xsim_args.txt echo -testplusarg UVM_TESTNAME=%TEST%
>> xsim_args.txt echo -testplusarg UVM_NO_RELNOTES
>> xsim_args.txt echo -sv_seed %SEED%
if defined WCLK_PS >> xsim_args.txt echo -testplusarg WCLK_PS=%WCLK_PS%
if defined RCLK_PS >> xsim_args.txt echo -testplusarg RCLK_PS=%RCLK_PS%
call xsim fifo_snap -R -f xsim_args.txt -log %TEST%_s%SEED%.log

popd
echo.
echo == Busca "*** TEST PASSED ***" y "UVM_ERROR :    0" arriba ==
echo == Log: sim\out\xsim_uvm\%TEST%_s%SEED%.log ==
exit /b 0

:fail
popd
echo == FALLO de compilacion o elaboracion ==
exit /b 1
