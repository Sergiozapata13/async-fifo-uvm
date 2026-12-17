#!/usr/bin/env bash
# Lint con Verilator y humo con Icarus en varias relaciones de reloj.
# Uso: ./smoke.sh            -> RTL limpio
#      ./smoke.sh BUG_6      -> compila con un bug inyectado
set -u
cd "$(dirname "$0")/.."

RTL="rtl/sync_2ff.sv rtl/fifo_mem.sv rtl/wptr_full.sv rtl/rptr_empty.sv rtl/async_fifo.sv"
DEF=""; [ $# -ge 1 ] && DEF="-D$1"
mkdir -p sim/out

echo "== Lint (Verilator) =="
verilator --lint-only -Wall --top-module async_fifo $DEF $RTL || exit 1
echo "lint OK"

echo "== Compilacion (Icarus) =="
iverilog -g2012 ${DEF:+-D${1}} -o sim/out/smoke.vvp $RTL tb/smoke/tb_smoke.sv || exit 1

# wclk_ps rclk_ps wr_busy rd_busy   (descripcion)
CASES=(
  "10000 10000 70 70"   # 1:1
  "10000 13000 70 70"   # wclk mas rapido, no entero
  "5000 40000 90 50"    # escritura 8x mas rapida (llena)
  "40000 5000 50 90"    # lectura 8x mas rapida (vacia)
  "10000 10300 95 95"   # casi iguales, barrido de fases
)
fails=0
for c in "${CASES[@]}"; do
  set -- $c
  for seed in 1 2 3; do
    out=$(vvp -n sim/out/smoke.vvp +WCLK_PS=$1 +RCLK_PS=$2 +WR_BUSY=$3 +RD_BUSY=$4 +SEED=$seed +N=600)
    res=$(echo "$out" | grep -E "PASS|FAIL" | tail -1)
    stats=$(echo "$out" | grep "escrituras=" | sed 's/\[SMOKE\] //')
    printf "w=%-6s r=%-6s seed=%s  %-28s %s\n" "$1" "$2" "$seed" "$res" "$stats"
    echo "$res" | grep -q PASS || fails=$((fails+1))
  done
done
echo "== Corridas con falla: $fails =="
