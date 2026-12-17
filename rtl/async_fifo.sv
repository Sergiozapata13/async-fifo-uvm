// async_fifo.sv
// FIFO asincrono de doble reloj con punteros Gray y sincronizadores de 2 FF.
// Arquitectura de referencia: C. Cummings, "Simulation and Synthesis Techniques
// for Asynchronous FIFO Design", SNUG 2002. Implementacion propia.
//
// Profundidad = 2**ADDR_W (debe ser potencia de 2; ADDR_W >= 2).
// Flags registrados y pesimistas: wfull/rempty pueden tardar 2-3 ciclos en
// liberarse por la latencia de sincronizacion, pero nunca indican espacio o
// datos que no existen.
//
// Bugs inyectables (compilar con +define+BUG_n):
//   BUG_1..3 en wptr_full, BUG_4..5 en rptr_empty, BUG_6 aqui,
//   BUG_7 en sync_2ff, BUG_8 = parametro SYNC_STAGES = 1.

module async_fifo #(
  parameter int DATA_W      = 8,
  parameter int ADDR_W      = 4,
  parameter int SYNC_STAGES = 2
) (
  // Dominio de escritura
  input  logic              wclk,
  input  logic              wrst_n,
  input  logic              winc,
  input  logic [DATA_W-1:0] wdata,
  output logic              wfull,
  // Dominio de lectura
  input  logic              rclk,
  input  logic              rrst_n,
  input  logic              rinc,
  output logic [DATA_W-1:0] rdata,
  output logic              rempty
);

  // Chequeo de parametros en elaboracion
  initial begin
    if (ADDR_W < 2)      $fatal(1, "async_fifo: ADDR_W debe ser >= 2");
    if (SYNC_STAGES < 1) $fatal(1, "async_fifo: SYNC_STAGES debe ser >= 1");
  end

  logic [ADDR_W-1:0] waddr, raddr, raddr_mem;
  logic [ADDR_W:0]   wptr, rptr, wq2_rptr, rq2_wptr;
  /* verilator lint_off UNUSEDSIGNAL */
  logic [ADDR_W:0]   wbin, rbin;      // solo para las aserciones (bind)
  /* verilator lint_on UNUSEDSIGNAL */
  logic              wclken;

`ifdef BUG_3
  assign wclken = winc;            // escribe aunque el FIFO este lleno
`else
  assign wclken = winc & ~wfull;
`endif

`ifdef BUG_6
  assign raddr_mem = raddr + 1'b1; // lee la direccion equivocada
`else
  assign raddr_mem = raddr;
`endif

  // Puntero de lectura hacia el dominio de escritura
  sync_2ff #(.W(ADDR_W+1), .STAGES(SYNC_STAGES)) u_sync_r2w (
    .clk (wclk), .rst_n (wrst_n), .d (rptr), .q (wq2_rptr)
  );

  // Puntero de escritura hacia el dominio de lectura
  sync_2ff #(.W(ADDR_W+1), .STAGES(SYNC_STAGES)) u_sync_w2r (
    .clk (rclk), .rst_n (rrst_n), .d (wptr), .q (rq2_wptr)
  );

  fifo_mem #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_mem (
    .wclk (wclk), .wclken (wclken), .waddr (waddr), .wdata (wdata),
    .raddr (raddr_mem), .rdata (rdata)
  );

  wptr_full #(.ADDR_W(ADDR_W)) u_wptr_full (
    .wclk (wclk), .wrst_n (wrst_n), .winc (winc), .wq2_rptr (wq2_rptr),
    .wfull (wfull), .waddr (waddr), .wptr (wptr), .wbin (wbin)
  );

  rptr_empty #(.ADDR_W(ADDR_W)) u_rptr_empty (
    .rclk (rclk), .rrst_n (rrst_n), .rinc (rinc), .rq2_wptr (rq2_wptr),
    .rempty (rempty), .raddr (raddr), .rptr (rptr), .rbin (rbin)
  );

endmodule
