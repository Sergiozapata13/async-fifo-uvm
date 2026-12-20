// repro_toggle.sv
// Reproductor minimo de una limitacion de la cobertura de toggle de xsim 2025.2:
// una red que sale de un puerto de salida y entra a dos o mas puertos de entrada
// se reporta con 0 toggles, aunque cambie de valor.
//
// En async_fifo esto afecta a wptr, rptr, wq2_rptr y rq2_wptr: cada una va de
// un submodulo a otro y, ademas, al modulo de SVA ligado con bind.
//
// Redes de dut_x (todas las maneja un contador Gray de 5 bits, src):
//   n_one       1 carga  (buf_ff)
//   n_two       2 cargas (buf_ff + buf_ff), sin bind
//   n_sync      2 cargas (sync_2ff real + buf_ff), sin bind
//   n_bind      1 carga  (buf_ff); con bind suma la carga del modulo ligado
//   n_bind_only sin cargas en dut_x; con bind, solo el modulo ligado
// El testbench cuenta las transiciones reales de cada bit.

module src (input logic clk, rst_n, output logic [4:0] g);
  logic [4:0] b, bn;
  assign bn = b + 5'd1;
  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) begin b <= '0; g <= '0; end
    else begin b <= bn; g <= (bn >> 1) ^ bn; end
endmodule

module buf_ff (input logic clk, rst_n, input logic [4:0] d, output logic [4:0] q);
  always_ff @(posedge clk or negedge rst_n) if (!rst_n) q <= '0; else q <= d;
endmodule

module dut_x (input logic clk, rst_n);
  logic [4:0] n_one, n_two, n_sync, n_bind, n_bind_only;
  logic [4:0] q_one, q_two_a, q_two_b, q_sync_a, q_sync_b, q_bind;

  src s_one  (.clk, .rst_n, .g(n_one));
  buf_ff b_one (.clk, .rst_n, .d(n_one), .q(q_one));

  src s_two  (.clk, .rst_n, .g(n_two));
  buf_ff b_two_a (.clk, .rst_n, .d(n_two), .q(q_two_a));
  buf_ff b_two_b (.clk, .rst_n, .d(n_two), .q(q_two_b));

  src s_sync (.clk, .rst_n, .g(n_sync));
  sync_2ff #(.W(5), .STAGES(2)) u_sync (.clk, .rst_n, .d(n_sync), .q(q_sync_a));
  buf_ff b_sync (.clk, .rst_n, .d(n_sync), .q(q_sync_b));

  src s_bind (.clk, .rst_n, .g(n_bind));
  buf_ff b_bind (.clk, .rst_n, .d(n_bind), .q(q_bind));

  src s_bind_only (.clk, .rst_n, .g(n_bind_only));
endmodule

module tb;
  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;
  dut_x dut (.clk, .rst_n);

  // Transiciones reales: bits con 0->1 y con 1->0, por red
  int up [5][5], dn [5][5];
  logic [4:0] prev [5];
  function automatic logic [4:0] net(int i);
    case (i)
      0: return dut.n_one;
      1: return dut.n_two;
      2: return dut.n_sync;
      3: return dut.n_bind;
      default: return dut.n_bind_only;
    endcase
  endfunction
  always @(negedge clk) if (rst_n)
    for (int i = 0; i < 5; i++) begin
      automatic logic [4:0] cur = net(i);
      for (int b = 0; b < 5; b++) begin
        if (!prev[i][b] &&  cur[b]) up[i][b]++;
        if ( prev[i][b] && !cur[b]) dn[i][b]++;
      end
      prev[i] = cur;
    end

  initial begin
    static string names [5] = '{"n_one", "n_two", "n_sync", "n_bind", "n_bind_only"};
    for (int i = 0; i < 5; i++) prev[i] = '0;
    #12 rst_n = 1'b1;
    repeat (80) @(posedge clk);
    for (int i = 0; i < 5; i++) begin
      automatic int ok = 0;
      for (int b = 0; b < 5; b++) if (up[i][b] > 0 && dn[i][b] > 0) ok++;
      $display("[REPRO] %s: bits con 0->1 y 1->0 en simulacion: %0d/5", names[i], ok);
    end
    $finish;
  end
endmodule
