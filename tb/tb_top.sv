// tb_top.sv
// Top del ambiente UVM: relojes, reset, DUT, interfaces y run_test().
//
// Plusargs: +WCLK_PS=<ps> +RCLK_PS=<ps>  (default 10000 y 13000)

`include "uvm_macros.svh"

module tb_top;
  import uvm_pkg::*;
  import fifo_pkg::*;

  logic wclk = 1'b0;
  logic rclk = 1'b0;
  int   wclk_ps = 10000;
  int   rclk_ps = 13000;
  int   unused;

  fifo_wr_if #(DATA_W) wr_if (wclk);
  fifo_rd_if #(DATA_W) rd_if (rclk);

  // BUG_8: sincronizador de 1 etapa (se inyecta por parametro, no por macro de RTL)
`ifdef BUG_8
  localparam int SYNC_STAGES = 1;
`else
  localparam int SYNC_STAGES = 2;
`endif

  async_fifo #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .SYNC_STAGES(SYNC_STAGES)) dut (
    .wclk   (wclk),          .wrst_n (wr_if.wrst_n),
    .winc   (wr_if.winc),    .wdata  (wr_if.wdata),   .wfull  (wr_if.wfull),
    .rclk   (rclk),          .rrst_n (rd_if.rrst_n),
    .rinc   (rd_if.rinc),    .rdata  (rd_if.rdata),   .rempty (rd_if.rempty)
  );

  // Plusargs, config_db, relojes y run_test en un solo bloque (sin carreras de orden)
  initial begin
    unused = $value$plusargs("WCLK_PS=%d", wclk_ps);
    unused = $value$plusargs("RCLK_PS=%d", rclk_ps);
    `uvm_info("TB_TOP", $sformatf("wclk=%0d ps, rclk=%0d ps, DATA_W=%0d, DEPTH=%0d",
              wclk_ps, rclk_ps, DATA_W, DEPTH), UVM_LOW)
    uvm_config_db#(virtual fifo_wr_if #(DATA_W))::set(null, "uvm_test_top", "wr_vif", wr_if);
    uvm_config_db#(virtual fifo_rd_if #(DATA_W))::set(null, "uvm_test_top", "rd_vif", rd_if);
    uvm_config_db#(int)::set(null, "*", "wclk_ps", wclk_ps);
    uvm_config_db#(int)::set(null, "*", "rclk_ps", rclk_ps);
    fork
      forever #(wclk_ps * 1ps / 2) wclk = ~wclk;
      begin
        #(rclk_ps * 1ps / 3);               // desfase inicial entre relojes
        forever #(rclk_ps * 1ps / 2) rclk = ~rclk;
      end
    join_none
    run_test();
  end

  // Reset de sistema con flanco real; se libera sincronizado a cada reloj
  initial begin
    wr_if.wrst_n = 1'b1;
    rd_if.rrst_n = 1'b1;
    #1ps;
    wr_if.wrst_n = 1'b0;
    rd_if.rrst_n = 1'b0;
    repeat (5) @(posedge wclk);
    repeat (5) @(posedge rclk);
    @(negedge wclk) wr_if.wrst_n = 1'b1;
    @(negedge rclk) rd_if.rrst_n = 1'b1;
  end


endmodule
