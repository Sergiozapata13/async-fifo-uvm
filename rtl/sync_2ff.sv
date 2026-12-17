// sync_2ff.sv
// Sincronizador multi-bit de STAGES flip-flops para punteros en codigo Gray.
// Solo es seguro porque el valor de entrada cambia un bit a la vez (Gray).
//
// Bug inyectable:
//   BUG_7 : el reset no limpia la ultima etapa del sincronizador.
//   BUG_8 : se obtiene con STAGES = 1 (parametro), no con macro.

module sync_2ff #(
  parameter int W      = 5,
  parameter int STAGES = 2
) (
  input  logic         clk,
  input  logic         rst_n,
  input  logic [W-1:0] d,
  output logic [W-1:0] q
);

  logic [STAGES-1:0][W-1:0] sr;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
`ifdef BUG_7
      for (int i = 0; i < STAGES - 1; i++) sr[i] <= '0;
`else
      sr <= '0;
`endif
    end else begin
      sr[0] <= d;
      for (int i = 1; i < STAGES; i++) sr[i] <= sr[i-1];
    end
  end

  assign q = sr[STAGES-1];

endmodule
