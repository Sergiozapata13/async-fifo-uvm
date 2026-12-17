// wptr_full.sv
// Dominio de escritura: puntero binario, puntero Gray y flag wfull registrado.
//
// Bugs inyectables:
//   BUG_1 : conversion binario->Gray erronea (desplaza a la izquierda).
//   BUG_2 : wfull compara todos los bits iguales (sin invertir los 2 MSB).
//   BUG_3 : el puntero avanza aunque wfull este activo.

module wptr_full #(
  parameter int ADDR_W = 4
) (
  input  logic              wclk,
  input  logic              wrst_n,
  input  logic              winc,
  input  logic [ADDR_W:0]   wq2_rptr,   // puntero Gray de lectura, sincronizado
  output logic              wfull,
  output logic [ADDR_W-1:0] waddr,
  output logic [ADDR_W:0]   wptr,       // puntero Gray (cruza al dominio de lectura)
  output logic [ADDR_W:0]   wbin        // puntero binario (visible para SVA)
);

  logic [ADDR_W:0] wbin_next, wgray_next;
  logic            wfull_next;

`ifdef BUG_3
  assign wbin_next  = wbin + {{ADDR_W{1'b0}}, winc};
`else
  assign wbin_next  = wbin + {{ADDR_W{1'b0}}, (winc & ~wfull)};
`endif

`ifdef BUG_1
  assign wgray_next = (wbin_next << 1) ^ wbin_next;
`else
  assign wgray_next = (wbin_next >> 1) ^ wbin_next;
`endif

  // Lleno: el puntero Gray siguiente es igual al de lectura con los 2 MSB invertidos.
`ifdef BUG_2
  assign wfull_next = (wgray_next == wq2_rptr);
`else
  assign wfull_next = (wgray_next == {~wq2_rptr[ADDR_W:ADDR_W-1], wq2_rptr[ADDR_W-2:0]});
`endif

  always_ff @(posedge wclk or negedge wrst_n) begin
    if (!wrst_n) begin
      wbin  <= '0;
      wptr  <= '0;
      wfull <= 1'b0;
    end else begin
      wbin  <= wbin_next;
      wptr  <= wgray_next;
      wfull <= wfull_next;
    end
  end

  assign waddr = wbin[ADDR_W-1:0];

endmodule
