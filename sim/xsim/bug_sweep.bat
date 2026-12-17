@echo off
REM Barrido de bugs: corre la regresion completa con cada bug inyectado y
REM cuenta cuantas corridas fallan (de 45). Toma varios minutos.
REM Uso (desde la raiz del repo, con settings64.bat cargado):
REM   sim\xsim\bug_sweep.bat

setlocal enabledelayedexpansion
if not exist sim\out mkdir sim\out
> sim\out\bug_sweep.txt echo bug     corridas_que_fallan_de_45
for %%B in (BUG_1 BUG_2 BUG_3 BUG_4 BUG_5 BUG_6 BUG_7 BUG_8) do (
  echo ==== %%B ====
  call sim\xsim\regress.bat %%B > nul
  set N=0
  for /f %%C in ('find /c "FAIL" ^< sim\out\xsim_regress\resumen.txt') do set N=%%C
  echo %%B : !N! de 45
  >> sim\out\bug_sweep.txt echo %%B   !N!
)
echo.
type sim\out\bug_sweep.txt
