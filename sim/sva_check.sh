#!/usr/bin/env bash
# Corre el humo con las aserciones SVA (Verilator) en 5 relaciones de reloj.
# Uso: ./sim/sva_check.sh [BUG_n | SYNC1]
set -u
cd "$(dirname "$0")/.."
DEF=""; TBSRC=tb/smoke/tb_smoke.sv
if [ $# -ge 1 ]; then
  if [ "$1" = "SYNC1" ]; then
    mkdir -p sim/out
    sed 's/#(.DATA_W(DATA_W), .ADDR_W(ADDR_W))/#(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .SYNC_STAGES(1))/' tb/smoke/tb_smoke.sv > sim/out/tb_smoke_sync1.sv
    TBSRC=sim/out/tb_smoke_sync1.sv
  else
    DEF="-D$1"
  fi
fi
mkdir -p sim/out
OUT=sim/out/vl_${1:-clean}
rm -rf "$OUT"
verilator --binary --timing --assert -Wno-fatal -Wno-lint -Wno-style -Wno-TIMESCALEMOD $DEF \
  --top-module tb_smoke -Mdir "$OUT" -o tb \
  rtl/*.sv sva/async_fifo_sva.sv sva/bind_async_fifo.sv "$TBSRC" >/dev/null 2>&1 || { echo "build FAIL"; exit 1; }
CASES=("10000 10000 70 70" "10000 13000 70 70" "5000 40000 90 50" "40000 5000 50 90" "10000 10300 95 95")
fails=0
for c in "${CASES[@]}"; do
  set -- $c
  for seed in 1 2 3; do
    out=$("$OUT/tb" +WCLK_PS=$1 +RCLK_PS=$2 +WR_BUSY=$3 +RD_BUSY=$4 +SEED=$seed +N=600 +verilator+error+limit+1000 2>&1)
    sva=$(echo "$out" | grep -o "\[SVA [A-Z0-9]*\]" | sort -u | tr '\n' ' ')
    if echo "$out" | grep -q "\[SMOKE\] PASS" && [ -z "$sva" ]; then r=PASS; else r=FAIL; fails=$((fails+1)); fi
    printf "w=%-6s r=%-6s seed=%s %s %s\n" "$1" "$2" "$seed" "$r" "$sva"
  done
done
echo "== Corridas con falla: $fails =="
