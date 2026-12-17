// fifo_wr_if.sv
// Interfaz del dominio de escritura. El reset lo maneja tb_top.

interface fifo_wr_if #(parameter int DATA_W = 8) (input logic wclk);

  logic              wrst_n;
  logic              winc;
  logic [DATA_W-1:0] wdata;
  logic              wfull;

  // Driver: maneja 1 ns despues del flanco, lee justo antes del flanco
  clocking drv_cb @(posedge wclk);
    default input #1step output #1;
    output winc, wdata;
    input  wfull;
  endclocking

  // Monitor: solo observa, con los valores que el DUT ve en el flanco
  clocking mon_cb @(posedge wclk);
    default input #1step;
    input wrst_n, winc, wdata, wfull;
  endclocking

endinterface
