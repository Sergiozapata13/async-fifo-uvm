// rptr_empty.sv
// Dominio de lectura: puntero binario, puntero Gray y flag rempty registrado.
//
// Bugs inyectables:
//   BUG_4 : el puntero avanza aunque rempty este activo.
//   BUG_5 : rempty se calcula con el puntero Gray actual en vez del siguiente.

module rptr_empty #(
  parameter int ADDR_W = 4
) (
  input  logic              rclk,
  input  logic              rrst_n,
  input  logic              rinc,
  input  logic [ADDR_W:0]   rq2_wptr,   // puntero Gray de escritura, sincronizado
  output logic              rempty,
  output logic [ADDR_W-1:0] raddr,
  output logic [ADDR_W:0]   rptr,       // puntero Gray (cruza al dominio de escritura)
  output logic [ADDR_W:0]   rbin        // puntero binario (visible para SVA)
);

  logic [ADDR_W:0] rbin_next, rgray_next;
  logic            rempty_next;

`ifdef BUG_4
  assign rbin_next  = rbin + {{ADDR_W{1'b0}}, rinc};
`else
  assign rbin_next  = rbin + {{ADDR_W{1'b0}}, (rinc & ~rempty)};
`endif

  assign rgray_next = (rbin_next >> 1) ^ rbin_next;

  // Vacio: el puntero Gray siguiente alcanza al de escritura sincronizado.
`ifdef BUG_5
  assign rempty_next = (rptr == rq2_wptr);
`else
  assign rempty_next = (rgray_next == rq2_wptr);
`endif

  always_ff @(posedge rclk or negedge rrst_n) begin
    if (!rrst_n) begin
      rbin   <= '0;
      rptr   <= '0;
      rempty <= 1'b1;
    end else begin
      rbin   <= rbin_next;
      rptr   <= rgray_next;
      rempty <= rempty_next;
    end
  end

  assign raddr = rbin[ADDR_W-1:0];

endmodule
