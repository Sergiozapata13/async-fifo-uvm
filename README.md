# async-fifo-uvm

A dual-clock asynchronous FIFO, designed from scratch and verified with UVM 1.2, SystemVerilog assertions (SVA), and functional and code coverage. The pointers cross between clock domains in Gray code, through 2-flip-flop synchronizers.

> **Status:** verification closed on Vivado xsim: 45/45 runs pass, and every code coverage gap has an explanation. A reduced regression also passes on Cadence Xcelium (15/15).

## Summary

This project covers the full path from RTL to verification closure for a small block with a real clock domain crossing problem. The numbers in this table come from Vivado xsim 2025.2 logs.

| Metric | Result |
| --- | --- |
| UVM regression | **45/45 PASS**: 5 tests, 15 test/clock combinations × 3 seeds, 6 clock ratios |
| Functional coverage | **100 %** in the 4 covergroups |
| RTL code coverage | Statement 100 %, branch 83.33 %, condition 85.71 %, toggle 90.15 % * |
| Injected bugs detected | **8/8** |

\* The missing branches and conditions are unreachable parameter checks. The missing toggle bits are on 4 pointer buses that change in simulation, but xsim reports them as 0. See [RTL code coverage](#rtl-code-coverage).

To run the full regression on Windows, open `cmd` in the root of the repository:

```bat
call <install path>\2025.2\Vivado\settings64.bat
sim\xsim\regress.bat
```

![FIFO architecture: two clock domains share a memory, and only the Gray pointers cross the boundary](doc/img/architecture.svg)

## Design under test

| Parameter | Default | Description |
| --- | --- | --- |
| `DATA_W` | 8 | Data width |
| `ADDR_W` | 4 | Depth = 2^ADDR_W (16 entries) |
| `SYNC_STAGES` | 2 | Synchronizer stages (1 is used only for bug injection) |

- `rdata` is first-word fall-through: it shows the head of the FIFO while `rempty = 0`.
- `wfull` and `rempty` are registered and pessimistic. They can take 2-3 cycles to clear, but they never report space or data that does not exist.
- A write while `wfull` is high and a read while `rempty` is high are ignored.

```
rtl/
├── async_fifo.sv   top level
├── fifo_mem.sv     dual-port memory
├── sync_2ff.sv     multi-bit synchronizer
├── wptr_full.sv    write pointer and wfull
└── rptr_empty.sv   read pointer and rempty
```

## Verification environment

![UVM environment: two agents drive and sample the FIFO through their interfaces, and both monitors feed the scoreboard and the coverage](doc/img/uvm_env.svg)

- **Two UVM agents**, one per clock domain. The drivers ignore `wfull` and `rempty` on purpose, so overflow and underflow are really attempted.
- **Scoreboard** with a queue as the reference model. It checks data and order, and it clears the model on each reset.
- **15 assertions and 6 cover properties** in `sva/async_fifo_sva.sv`, connected with `bind`, so the RTL is not modified. In the UVM flow, each assertion failure is reported as a `UVM_ERROR` and fails the test.
- **Functional coverage** with 4 covergroups: writes, reads, resets, and end-of-test conditions such as clock ratio × FIFO full.
- **5 tests:** `smoke_test`, `wr_fill_test`, `fill_drain_test`, `random_test` and `mid_reset_test`.

## Results

![Functional coverage by covergroup](doc/img/cov_func_groups.png)

### RTL code coverage

| Module | Statement | Branch | Condition | Toggle |
| --- | --- | --- | --- | --- |
| `async_fifo` | 100 % (4/4) | 50.00 % (2/4) | 50.00 % (2/4) | 53.49 % (46/86) |
| `fifo_mem` | 100 % (2/2) | 100 % (2/2) | n/a | 100 % (256/256) |
| `rptr_empty` | 100 % (7/7) | 100 % (2/2) | 100 % (4/4) | 100 % (22/22) |
| `sync_2ff` | 100 % (5/5) | 100 % (2/2) | 100 % (2/2) | 100 % (20/20) |
| `wptr_full` | 100 % (7/7) | 100 % (2/2) | 100 % (4/4) | 100 % (22/22) |
| **Total RTL** | **100 % (25/25)** | **83.33 % (10/12)** | **85.71 % (12/14)** | **90.15 % (366/406)** |

The total adds the covered and total counts of the 5 modules. It is not an average of percentages. No code coverage exclusions are used, and every gap has an explanation:

- **Branch and condition:** the missing items are the parameter checks in `async_fifo.sv` (lines 36-37). They call `$fatal`, so they are unreachable with legal parameters.
- **Toggle:** the 40 missing bits belong to `wptr`, `rptr`, `wq2_rptr` and `rq2_wptr`. In my tests, xsim reports 0 toggles for a net that goes from an output port to two or more input ports, even when the net changes. A small test case in `sim/xsim/repro_toggle` reproduces this without UVM.

xsim does not count module ports in toggle coverage, so signals such as `wfull` and `rdata` are not part of these numbers.

### Bug injection

Coverage shows that a scenario happened. Bug injection shows that the environment can see a failure in that scenario. Each bug is enabled with a compile-time macro.

| Injected bug | Smoke test (of 15) | Smoke test + SVA (of 15) | **UVM regression (of 45)** | Detected by |
| --- | --- | --- | --- | --- |
| B1: wrong binary-to-Gray conversion | 15 | 15 | **45** | A3, A5, A7, A7R + scoreboard |
| B2: full comparison without inverting the 2 MSBs | 15 | 15 | **45** | A5, A7, A7R + scoreboard |
| B3: write while full | 12 | 12 | **41** | A1, A7, A7R + scoreboard |
| B4: read while empty | 15 | 15 | **42** | A2, A7, A7R, A10 + scoreboard |
| B5: `rempty` uses the current pointer | 5 | 15 | **42** | A6 in all 42 runs, scoreboard in 24 |
| B6: read address + 1 | 15 | 15 | **42** | scoreboard in all 42 runs, A10 in 11 |
| B7: incomplete synchronizer reset | 14 | 0 | **45** | A8 (needs 4-state simulation) |
| B8: 1-stage synchronizer | 0 | 15 | **45** | A11, A12 (latency check) |

The numbers are failing runs, so higher is better. The runs that still pass do not exercise the bug:

- **B3:** in 3 `random_test` runs with a read clock 8 times faster, and in 1 `smoke_test` run, no write is attempted while the FIFO is full.
- **B4, B5 and B6:** the 3 `wr_fill_test` runs only write, they never read.

### Second simulator: Cadence Xcelium

The same environment also runs on Xcelium 25.03, through EDA Playground: **15/15 PASS**, with the 15 test/clock combinations and 1 seed. The 6 cover properties run only there, because xsim does not support them, and **all 6 are hit**. For example, a reset while the FIFO is full (C5) is hit only by `mid_reset_test`.

EDA Playground does not include IMC, the Cadence coverage viewer, so there are no Xcelium code coverage numbers here.

### What this does not cover

RTL simulation does not model metastability. Structural CDC analysis, formal verification and gate-level simulation are outside the scope of this project.

## How to run

Run the scripts from the root of the repository. For the Vivado scripts, load `settings64.bat` first.

| Script | Tool | What it does |
| --- | --- | --- |
| `sim\xsim\regress.bat [BUG_n]` | Vivado xsim 2025.2 | Full regression: 45 runs, summary, functional coverage and code coverage |
| `sim\xsim\uvm.bat [TEST] [SEED] [BUG_n]` / `run_xsim.sh uvm` | Vivado xsim 2025.2 | One UVM test |
| `sim\xsim\bug_sweep.bat` | Vivado xsim 2025.2 | Full regression with each bug, B1 to B8 |
| `sim\xsim\repro_toggle\run.bat` | Vivado xsim 2025.2 | Test case for the toggle coverage limitation |
| `sim\xsim\smoke_sva.bat [BUG_n]` / `run_xsim.sh smoke` | Vivado xsim 2025.2 | Smoke test + SVA |
| `sim\xsim\hello.bat` / `run_xsim.sh hello` | Vivado xsim 2025.2 | UVM 1.2 hello world, to check the installation |
| `sim\xcelium\make_playground.ps1` + `run.bash` | Cadence Xcelium 25.03 (EDA Playground) | Builds the files to paste in EDA Playground, and runs 15 UVM runs there |
| `./sim/smoke.sh [BUG_n]` | Verilator (lint) + Icarus | Lint and 15 smoke runs |
| `./sim/sva_check.sh [BUG_n\|SYNC1]` | Verilator `--assert` | Smoke test with the assertions |

## Roadmap

- [x] RTL, assertions and smoke test
- [x] UVM environment with two agents, scoreboard and 5 tests
- [x] Functional coverage closed at 100 %
- [x] RTL code coverage, with every gap explained
- [x] Reduced regression on Cadence Xcelium (EDA Playground), with the 6 cover properties hit
- [ ] Compare toggle coverage on Xcelium (needs IMC)

The project log, in Spanish, is in [doc/bitacora.md](doc/bitacora.md).
