// fifo_pkg.sv
// Paquete del ambiente UVM. Parametros por macro para la regresion de
// configuraciones: +define+FIFO_DATA_W=32 +define+FIFO_ADDR_W=6

`ifndef FIFO_DATA_W
  `define FIFO_DATA_W 8
`endif
`ifndef FIFO_ADDR_W
  `define FIFO_ADDR_W 4
`endif

`include "uvm_macros.svh"

package fifo_pkg;
  import uvm_pkg::*;

  localparam int DATA_W = `FIFO_DATA_W;
  localparam int ADDR_W = `FIFO_ADDR_W;
  localparam int DEPTH  = 1 << ADDR_W;

  // Agente de escritura
  `include "agents/wr_agent/wr_item.sv"
  `include "agents/wr_agent/wr_driver.sv"
  `include "agents/wr_agent/wr_monitor.sv"
  `include "agents/wr_agent/wr_agent.sv"

  // Agente de lectura
  `include "agents/rd_agent/rd_item.sv"
  `include "agents/rd_agent/rd_driver.sv"
  `include "agents/rd_agent/rd_monitor.sv"
  `include "agents/rd_agent/rd_agent.sv"

  // Scoreboard y cobertura
  `include "env/fifo_scoreboard.sv"
  `include "env/fifo_cov.sv"

  // Secuencias
  `include "seq/wr_seq_lib.sv"
  `include "seq/rd_seq_lib.sv"

  // Ambiente
  `include "env/fifo_env.sv"

  // Tests
  `include "tests/fifo_base_test.sv"
  `include "tests/wr_fill_test.sv"
  `include "tests/fifo_traffic_tests.sv"
  `include "tests/mid_reset_test.sv"
endpackage
