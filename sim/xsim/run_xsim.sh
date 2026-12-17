#!/usr/bin/env bash
# Version Linux de hello.bat y smoke_sva.bat.
# Uso: source <instalacion>/Vivado/2025.2/settings64.sh
#      ./sim/xsim/run_xsim.sh hello
#      ./sim/xsim/run_xsim.sh smoke [BUG_n]
set -eu
cd "$(dirname "$0")/../.."
ROOT=$(pwd)

case "${1:-}" in
  hello)
    mkdir -p sim/out/xsim_hello && cd sim/out/xsim_hello
    xvlog -sv -L uvm "$ROOT/tb/hello/hello_uvm.sv"
    xelab hello_top -L uvm -s hello_snap --timescale 1ns/1ps
    xsim hello_snap -R
    ;;
  smoke)
    DEF=""; [ $# -ge 2 ] && DEF="-d $2"
    mkdir -p sim/out/xsim_smoke && cd sim/out/xsim_smoke
    xvlog -sv $DEF "$ROOT"/rtl/{sync_2ff,fifo_mem,wptr_full,rptr_empty,async_fifo}.sv \
      "$ROOT"/sva/async_fifo_sva.sv "$ROOT"/sva/bind_async_fifo.sv "$ROOT"/tb/smoke/tb_smoke.sv
    xelab tb_smoke -s smoke_snap --timescale 1ps/1ps
    for c in "10000 10000" "10000 13000" "5000 40000" "40000 5000" "10000 10300"; do
      set -- $c
      echo "---- wclk=$1 rclk=$2 ----"
      xsim smoke_snap -R -testplusarg WCLK_PS=$1 -testplusarg RCLK_PS=$2 -testplusarg N=600 \
        | grep -E "\[SMOKE\]|\[SVA" || true
    done
    ;;
  *) echo "uso: $0 hello | smoke [BUG_n]"; exit 1 ;;
esac
