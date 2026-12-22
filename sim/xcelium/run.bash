#!/bin/bash
# Regresion reducida en Xcelium para EDA Playground: 15 combinaciones de
# test y reloj x 1 semilla (cada corrida del sitio tiene limite de tiempo).
# PASS = 0 UVM_ERROR y 0 UVM_FATAL, igual que sim\xsim\regress.bat.
#
# ESTADO: 15/15 PASS y 6/6 cover properties el 2026-12-22. Opciones de UVM: las del sitio con
# Xcelium 25.03 (UVM 1.2), copiadas de su log.
#
# Para otra semilla o para inyectar un bug, cambiar estas dos lineas:
SEED=1
BUG=""            # ejemplo: BUG="+define+BUG_6"

xrun -Q -elaborate -sysv -timescale 1ns/1ps -access +r \
  -uvmnocdnsextra -uvmhome "$UVM_HOME" +define+ASYNC_FIFO_UVM $BUG \
  -coverage all -covoverwrite \
  -top tb_top -snapshot fifo_snap -l elab.log \
  "$UVM_HOME/src/uvm_macros.svh" design.sv testbench.sv > /dev/null 2>&1
if [ $? -ne 0 ]; then
  echo "== FALLO de compilacion o elaboracion =="
  tail -60 elab.log
  exit 1
fi

# El sitio corta a los 60 s: pasado LIMIT no se lanzan mas corridas y se informa.
# Para completar, repetir con FIRST = numero de la primera corrida omitida.
LIMIT=40
FIRST=1
# Al terminar cada simulacion, resumen de aserciones y cover properties
cat > sim.tcl <<'TCL'
catch {assertion -summary -final} msg
puts "assertion -summary: $msg"
run
exit
TCL

pass=0; fail=0; idx=0; skipped=""
run() {   # test wclk_ps rclk_ps
  idx=$((idx+1))
  [ "$idx" -lt "$FIRST" ] && return
  if [ "$SECONDS" -ge "$LIMIT" ]; then skipped="$skipped $idx"; return; fi
  local name="$1_w$2_r$3_s$SEED"
  xrun -Q -r fifo_snap +UVM_TESTNAME="$1" +UVM_NO_RELNOTES \
    +WCLK_PS="$2" +RCLK_PS="$3" -svseed "$SEED" \
    -input sim.tcl -covoverwrite -covtest "$name" -l "$name.log" > /dev/null 2>&1
  if grep -Eq 'UVM_ERROR : +0 *$' "$name.log" && grep -Eq 'UVM_FATAL : +0 *$' "$name.log"; then
    pass=$((pass+1)); echo "$name : PASS"
  else
    fail=$((fail+1)); echo "$name : FAIL"
    grep -E 'UVM_ERROR|UVM_FATAL|\*E|\*F' "$name.log" | head -3
  fi
}

run smoke_test      10000 13000
run wr_fill_test    10000 13000
run fill_drain_test 10000 10000
run fill_drain_test 5000  40000
run fill_drain_test 40000 5000
run fill_drain_test 13000 10000
run random_test     10000 10000
run random_test     10000 13000
run random_test     13000 10000
run random_test     5000  40000
run random_test     40000 5000
run random_test     10000 10300
run mid_reset_test  10000 10000
run mid_reset_test  10000 13000
run mid_reset_test  5000  40000
echo "== PASS: $pass   FAIL: $fail   OMITIDAS por tiempo:${skipped:- ninguna}   (${SECONDS} s) =="

# Cover properties (C1 a C5): conteos del resumen de aserciones de cada corrida.
# EDA Playground no tiene IMC, asi que ahi no se puede leer la cobertura de codigo.
echo "==== Cover properties por corrida"
for f in *_s"$SEED".log; do
  echo "-- $f"
  grep -E 'C[1-5]_[A-Z_]+' "$f" || echo "(sin lineas de cover properties)"
done
echo "==== Final de un log, para revisar el formato"
tail -50 "random_test_w10000_r13000_s$SEED.log"
exit $((fail > 0))
