@echo off
REM Humo + aserciones SVA en Vivado xsim (Windows).
REM Uso (desde la raiz del repo, con settings64.bat cargado):
REM   sim\xsim\smoke_sva.bat            RTL limpio
REM   sim\xsim\smoke_sva.bat BUG_5      con un bug inyectado

setlocal
set DEF=
if not "%1"=="" set DEF=-d %1

if not exist sim\out\xsim_smoke mkdir sim\out\xsim_smoke
pushd sim\out\xsim_smoke

call xvlog -sv %DEF% ..\..\..\rtl\sync_2ff.sv ..\..\..\rtl\fifo_mem.sv ..\..\..\rtl\wptr_full.sv ..\..\..\rtl\rptr_empty.sv ..\..\..\rtl\async_fifo.sv ..\..\..\sva\async_fifo_sva.sv ..\..\..\sva\bind_async_fifo.sv ..\..\..\tb\smoke\tb_smoke.sv
if errorlevel 1 goto :fail
call xelab tb_smoke -s smoke_snap --timescale 1ps/1ps
if errorlevel 1 goto :fail

for %%C in ("10000 10000" "10000 13000" "5000 40000" "40000 5000" "10000 10300") do call :run %%~C
popd
echo.
echo == Revisa: cada corrida debe decir [SMOKE] PASS y no debe haber lineas [SVA ...] ==
exit /b 0

:run
echo ---- wclk=%1 ps  rclk=%2 ps ----
REM cmd parte los argumentos en '=', asi que las opciones van en un archivo (-f)
> xsim_args.txt echo -testplusarg WCLK_PS=%1
>> xsim_args.txt echo -testplusarg RCLK_PS=%2
>> xsim_args.txt echo -testplusarg N=600
call xsim smoke_snap -R -f xsim_args.txt | findstr /C:"[SMOKE]" /C:"[SVA"
exit /b 0

:fail
popd
echo == FALLO de compilacion o elaboracion ==
exit /b 1
