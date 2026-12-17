// async_fifo_sva.sv
// Aserciones y cover properties del FIFO asincrono. Se conecta al DUT con bind
// (ver bind_async_fifo.sv), sin tocar el RTL.
//
// IDs alineados con el plan de verificacion:
//   A1  sin avance de wbin con winc && wfull            (F4)
//   A2  sin avance de rbin con rinc && rempty           (F5)
//   A3  wptr Gray: maximo un bit por ciclo              (F6)
//   A4  rptr Gray: maximo un bit por ciclo              (F6)
//   A5  wfull == ocupacion vista desde escritura = DEPTH (F2)
//   A6  rempty == ocupacion vista desde lectura = 0      (F3)
//   A7  ocupacion vista desde escritura <= DEPTH        (F2)
//   A7R ocupacion vista desde lectura <= DEPTH          (F5)
//   A8W/A8R estado de reset en cada dominio              (F10)
//   A9  wfull y rempty sin X fuera de reset              (F11)
//   A10 rdata sin X en una lectura aceptada              (F11)
//   A11/A12 latencia del sincronizador = 2 ciclos        (estructural, B8)

// Reporte de errores: con +define+ASYNC_FIFO_UVM los fallos van al reporte de
// UVM (UVM_ERROR) y hacen fallar el test; sin el, usan $error (flujo de humo).
`ifdef ASYNC_FIFO_UVM
  `define SVA_ERR(ID, MSG) uvm_pkg::uvm_report_error({"SVA_", ID}, MSG, uvm_pkg::UVM_NONE, `__FILE__, `__LINE__)
`else
  `define SVA_ERR(ID, MSG) $error("[SVA %s] %s", ID, MSG)
`endif

module async_fifo_sva #(
  parameter int DATA_W = 8,
  parameter int ADDR_W = 4
) (
  input logic              wclk, wrst_n, winc, wfull,
  input logic              rclk, rrst_n, rinc, rempty,
  input logic [DATA_W-1:0] rdata,
  input logic [ADDR_W:0]   wptr, rptr, wbin, rbin, wq2_rptr, rq2_wptr
);

  localparam int DEPTH = 1 << ADDR_W;

  function automatic logic [ADDR_W:0] g2b(input logic [ADDR_W:0] g);
    logic [ADDR_W:0] b;
    b[ADDR_W] = g[ADDR_W];
    for (int i = ADDR_W - 1; i >= 0; i--) b[i] = b[i+1] ^ g[i];
    return b;
  endfunction

  function automatic bit onehot(input logic [ADDR_W:0] x);
    return (x != 0) && ((x & (x - 1'b1)) == 0);
  endfunction

  // Ocupacion vista desde cada dominio (modulo 2^(ADDR_W+1)).
  // Los flags registrados se calcularon con el valor sincronizado del ciclo
  // anterior, por eso A5/A6 usan wq2_rptr_d / rq2_wptr_d.
  function automatic logic [ADDR_W:0] occ(input logic [ADDR_W:0] head, input logic [ADDR_W:0] tail);
    return head - tail;
  endfunction

  // Valor sincronizado del ciclo anterior. Equivale a $past(), pero explicito:
  // xsim 2025.2 no infiere el reloj de $past dentro de una llamada a funcion.
  // Regla del proyecto: nunca usar $past dentro de una funcion ni de un $error.
  logic [ADDR_W:0] wq2_rptr_d, rq2_wptr_d, wptr_d, rptr_d;
  always_ff @(posedge wclk or negedge wrst_n)
    if (!wrst_n) begin wq2_rptr_d <= '0; wptr_d <= '0; end
    else         begin wq2_rptr_d <= wq2_rptr; wptr_d <= wptr; end
  always_ff @(posedge rclk or negedge rrst_n)
    if (!rrst_n) begin rq2_wptr_d <= '0; rptr_d <= '0; end
    else         begin rq2_wptr_d <= rq2_wptr; rptr_d <= rptr; end

  // ---------------- Dominio de escritura ----------------
  A1_NO_WR_FULL: assert property (@(posedge wclk) disable iff (!wrst_n)
    (winc && wfull) |=> (wbin == $past(wbin)))
    else `SVA_ERR("A1", "escritura con wfull avanzo el puntero");

  A3_WGRAY: assert property (@(posedge wclk) disable iff (!wrst_n)
    (wptr != wptr_d) |-> onehot(wptr ^ wptr_d))
    else `SVA_ERR("A3", $sformatf("wptr Gray cambio mas de un bit: %b -> %b", wptr_d, wptr));

  A5_WFULL: assert property (@(posedge wclk) disable iff (!wrst_n)
    $past(wrst_n) |-> (wfull == (occ(wbin, g2b(wq2_rptr_d)) == DEPTH)))
    else `SVA_ERR("A5", $sformatf("wfull=%b no coincide con la ocupacion", wfull));

  A7_OCC_W: assert property (@(posedge wclk) disable iff (!wrst_n)
    occ(wbin, g2b(wq2_rptr)) <= DEPTH)
    else `SVA_ERR("A7", $sformatf("ocupacion vista desde escritura %0d > DEPTH", occ(wbin, g2b(wq2_rptr))));

  A8W_RESET: assert property (@(posedge wclk)
    !wrst_n |-> (wbin == 0 && wptr == 0 && wq2_rptr == 0 && !wfull))
    else `SVA_ERR("A8W", "estado de reset incorrecto en el dominio de escritura");

  A9_WFULL_KNOWN: assert property (@(posedge wclk) disable iff (!wrst_n)
    !$isunknown(wfull))
    else `SVA_ERR("A9", "wfull es X");

  A11_SYNC_R2W: assert property (@(posedge wclk) disable iff (!wrst_n)
    $past(wrst_n, 2) |-> (wq2_rptr == $past(rptr, 2)))
    else `SVA_ERR("A11", "el sincronizador r2w no tiene latencia de 2 ciclos");

  // ---------------- Dominio de lectura ----------------
  A2_NO_RD_EMPTY: assert property (@(posedge rclk) disable iff (!rrst_n)
    (rinc && rempty) |=> (rbin == $past(rbin)))
    else `SVA_ERR("A2", "lectura con rempty avanzo el puntero");

  A4_RGRAY: assert property (@(posedge rclk) disable iff (!rrst_n)
    (rptr != rptr_d) |-> onehot(rptr ^ rptr_d))
    else `SVA_ERR("A4", $sformatf("rptr Gray cambio mas de un bit: %b -> %b", rptr_d, rptr));

  A6_REMPTY: assert property (@(posedge rclk) disable iff (!rrst_n)
    $past(rrst_n) |-> (rempty == (occ(g2b(rq2_wptr_d), rbin) == 0)))
    else `SVA_ERR("A6", $sformatf("rempty=%b no coincide con la ocupacion", rempty));

  A7R_OCC_R: assert property (@(posedge rclk) disable iff (!rrst_n)
    occ(g2b(rq2_wptr), rbin) <= DEPTH)
    else `SVA_ERR("A7R", "ocupacion vista desde lectura invalida (underflow)");

  A8R_RESET: assert property (@(posedge rclk)
    !rrst_n |-> (rbin == 0 && rptr == 0 && rq2_wptr == 0 && rempty))
    else `SVA_ERR("A8R", "estado de reset incorrecto en el dominio de lectura");

  A9_REMPTY_KNOWN: assert property (@(posedge rclk) disable iff (!rrst_n)
    !$isunknown(rempty))
    else `SVA_ERR("A9", "rempty es X");

  A10_RDATA_KNOWN: assert property (@(posedge rclk) disable iff (!rrst_n)
    (rinc && !rempty) |-> !$isunknown(rdata))
    else `SVA_ERR("A10", "rdata con X en una lectura aceptada");

  A12_SYNC_W2R: assert property (@(posedge rclk) disable iff (!rrst_n)
    $past(rrst_n, 2) |-> (rq2_wptr == $past(wptr, 2)))
    else `SVA_ERR("A12", "el sincronizador w2r no tiene latencia de 2 ciclos");

  // ---------------- Cover properties ----------------
  // No soportadas por Verilator 5.020 (## en secuencias) ni por xsim 2025.2
  // (cover property). Corren en Xcelium; en xsim las cubren los covergroups UVM.
`ifndef VERILATOR
`ifndef XILINX_SIMULATOR
  C1_WFULL_CYCLE:  cover property (@(posedge wclk) disable iff (!wrst_n) $rose(wfull) ##[1:$] $fell(wfull));
  C2_REMPTY_CYCLE: cover property (@(posedge rclk) disable iff (!rrst_n) $fell(rempty) ##[1:$] $rose(rempty));
  C3_WR_NEAR_FULL: cover property (@(posedge wclk) disable iff (!wrst_n)
                                   winc && !wfull && occ(wbin, g2b(wq2_rptr)) == DEPTH - 1);
  C4_WPTR_WRAP:    cover property (@(posedge wclk) disable iff (!wrst_n) $changed(wptr[ADDR_W]));
  C4_RPTR_WRAP:    cover property (@(posedge rclk) disable iff (!rrst_n) $changed(rptr[ADDR_W]));
  C5_RESET_FULL:   cover property (@(posedge wclk) wfull ##1 !wrst_n);
`endif
`endif

endmodule
