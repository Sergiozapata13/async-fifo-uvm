@echo off
REM Regresion UVM en Vivado xsim (Windows): compila una vez y corre la lista
REM de tests x semillas x relaciones de reloj. PASS = 0 UVM_ERROR y 0 UVM_FATAL.
REM Uso (desde la raiz del repo, con settings64.bat cargado):
REM   sim\xsim\regress.bat           RTL limpio
REM   sim\xsim\regress.bat BUG_6     con un bug inyectado (se espera FAIL)
REM Cobertura de codigo (statement, branch, condition, toggle): xelab instrumenta
REM todo el diseno y las 45 corridas se acumulan en una sola base (fifo_cc).
REM xsim no permite limitar la instrumentacion al RTL: el reporte HTML completo
REM queda sin filtrar y cc_rtl_summary.ps1 arma la tabla solo con rtl\.

setlocal enabledelayedexpansion
set DEF=
if not "%1"=="" set DEF=-d %1
set R=..\..\..
if not exist sim\out\xsim_regress mkdir sim\out\xsim_regress
pushd sim\out\xsim_regress

call xvlog -sv -L uvm -d ASYNC_FIFO_UVM %DEF% -i %R%\tb ^
  %R%\rtl\sync_2ff.sv %R%\rtl\fifo_mem.sv %R%\rtl\wptr_full.sv %R%\rtl\rptr_empty.sv %R%\rtl\async_fifo.sv ^
  %R%\sva\async_fifo_sva.sv %R%\sva\bind_async_fifo.sv ^
  %R%\tb\if\fifo_wr_if.sv %R%\tb\if\fifo_rd_if.sv ^
  %R%\tb\fifo_pkg.sv %R%\tb\tb_top.sv > compile.log 2>&1
if errorlevel 1 goto :fail
if exist xsim.codeCov rmdir /s /q xsim.codeCov
call xelab tb_top -L uvm -s fifo_snap --timescale 1ns/1ps --cc_type sbct --cov_db_name fifo_cc >> compile.log 2>&1
if errorlevel 1 goto :fail

set PASS=0
set FAILN=0
> resumen.txt echo test                 semilla  wclk_ps  rclk_ps  resultado

if exist xsim.covdb rmdir /s /q xsim.covdb

REM  test               wclk   rclk
call :runseeds smoke_test       10000 13000
call :runseeds wr_fill_test     10000 13000
call :runseeds fill_drain_test  10000 10000
call :runseeds fill_drain_test  5000  40000
call :runseeds fill_drain_test  40000 5000
call :runseeds fill_drain_test  13000 10000
call :runseeds random_test      10000 10000
call :runseeds random_test      10000 13000
call :runseeds random_test      13000 10000
call :runseeds random_test      5000  40000
call :runseeds random_test      40000 5000
call :runseeds random_test      10000 10300
call :runseeds mid_reset_test   10000 10000
call :runseeds mid_reset_test   10000 13000
call :runseeds mid_reset_test   5000  40000

REM Cobertura funcional combinada de todas las corridas (una base por corrida)
call xcrg -dir xsim.covdb -report_dir cov_func -report_format html > xcrg_func.log 2>&1

REM Cobertura de codigo combinada: reporte completo sin filtrar y tabla solo del RTL
if exist cov_code rmdir /s /q cov_code
call xcrg -cov_db_dir . -cov_db_name fifo_cc -report_dir cov_code -log xcrg_code.log > nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -File %R%\sim\xsim\cc_rtl_summary.ps1 cov_code\codeCoverageReport > cc_rtl.txt

echo.
type resumen.txt
echo.
echo == PASS: !PASS!   FAIL: !FAILN!   (logs en sim\out\xsim_regress) ==
echo == Cobertura funcional combinada: sim\out\xsim_regress\cov_func\ (abrir el .html) ==
echo.
type cc_rtl.txt
echo == Cobertura de codigo, reporte completo sin filtrar: sim\out\xsim_regress\cov_code\codeCoverageReport\dashboard.html ==
popd
exit /b 0

:runseeds
for %%S in (1 2 3) do call :run %1 %%S %2 %3
exit /b 0

:run
set LOG=%1_w%3_r%4_s%2.log
> xsim_args.txt echo -testplusarg UVM_TESTNAME=%1
>> xsim_args.txt echo -testplusarg UVM_NO_RELNOTES
>> xsim_args.txt echo -testplusarg WCLK_PS=%3
>> xsim_args.txt echo -testplusarg RCLK_PS=%4
>> xsim_args.txt echo -sv_seed %2
>> xsim_args.txt echo -cov_db_name %1_w%3_r%4_s%2
call xsim fifo_snap -R -f xsim_args.txt -log !LOG! > nul 2>&1
set RES=FAIL
findstr /C:"UVM_ERROR :    0" !LOG! > nul && findstr /C:"UVM_FATAL :    0" !LOG! > nul && set RES=PASS
if "!RES!"=="PASS" (set /a PASS+=1) else (set /a FAILN+=1)
>> resumen.txt echo %1   %2   %3   %4   !RES!
echo %1 seed=%2 w=%3 r=%4 : !RES!
exit /b 0

:fail
echo == FALLO de compilacion o elaboracion: ver sim\out\xsim_regress\compile.log ==
popd
exit /b 1
