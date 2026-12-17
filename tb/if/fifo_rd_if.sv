// fifo_rd_if.sv
// Interfaz del dominio de lectura. El reset lo maneja tb_top.
// rdata es first-word-fall-through: el monitor la muestrea en el mismo flanco
// en que se acepta la lectura (rinc && !rempty).

interface fifo_rd_if #(parameter int DATA_W = 8) (input logic rclk);

  logic              rrst_n;
  logic              rinc;
  logic [DATA_W-1:0] rdata;
  logic              rempty;

  clocking drv_cb @(posedge rclk);
    default input #1step output #1;
    output rinc;
    input  rempty;
  endclocking

  clocking mon_cb @(posedge rclk);
    default input #1step;
    input rrst_n, rinc, rdata, rempty;
  endclocking

endinterface
