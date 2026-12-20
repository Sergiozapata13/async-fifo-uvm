// checker_bind.sv
// Modulo ligado a dut_x con bind, como async_fifo_sva en el diseno real.
// Solo agrega cargas de entrada a n_bind y n_bind_only.

module checker_x (input logic clk, rst_n, input logic [4:0] n_bind, n_bind_only);
  A_GRAY: assert property (@(posedge clk) disable iff (!rst_n)
    $changed(n_bind) |-> $onehot(n_bind ^ $past(n_bind)));
  A_GRAY_ONLY: assert property (@(posedge clk) disable iff (!rst_n)
    $changed(n_bind_only) |-> $onehot(n_bind_only ^ $past(n_bind_only)));
endmodule

bind dut_x checker_x u_chk (.*);
