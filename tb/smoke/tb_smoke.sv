// tb_smoke.sv
// Testbench de humo, sin UVM, compatible con Icarus Verilog (-g2012).
// Objetivo: validar el RTL antes de construir el ambiente UVM.
//
// Plusargs:
//   +WCLK_PS=<ps>  periodo de wclk (default 10000)
//   +RCLK_PS=<ps>  periodo de rclk (default 13000)
//   +N=<n>         palabras a transferir (default 500)
//   +SEED=<s>      semilla
//   +WR_BUSY=<0-100> % de ciclos con intento de escritura (default 70)
//   +RD_BUSY=<0-100> % de ciclos con intento de lectura   (default 70)

`timescale 1ps/1ps

module tb_smoke;

  localparam int DATA_W = 8;
  localparam int ADDR_W = 4;
  localparam int DEPTH  = 1 << ADDR_W;
  localparam int MAXN   = 1 << 16;

  int wclk_ps = 10000, rclk_ps = 13000, n = 500, seed = 1;
  int wr_busy = 70, rd_busy = 70;

  logic wclk = 0, rclk = 0, wrst_n = 1, rrst_n = 1;
  logic winc = 0, rinc = 0;
  logic [DATA_W-1:0] wdata = '0;
  logic [DATA_W-1:0] rdata;
  logic wfull, rempty;

  async_fifo #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) dut (.*);

  // Modelo de referencia: arreglo circular grande
  logic [DATA_W-1:0] model [MAXN];
  int wr_cnt = 0, rd_cnt = 0, errors = 0;
  int ovf_attempts = 0, udf_attempts = 0;
  int max_occ = 0;

  // Relojes
  int unused;   // destino de las funciones del sistema (xsim no acepta void'(...))

  initial begin
    unused = $value$plusargs("WCLK_PS=%d", wclk_ps);
    unused = $value$plusargs("RCLK_PS=%d", rclk_ps);
    unused = $value$plusargs("N=%d", n);
    unused = $value$plusargs("SEED=%d", seed);
    unused = $value$plusargs("WR_BUSY=%d", wr_busy);
    unused = $value$plusargs("RD_BUSY=%d", rd_busy);
    $display("[SMOKE] wclk=%0d ps rclk=%0d ps N=%0d seed=%0d", wclk_ps, rclk_ps, n, seed);
    unused = $urandom(seed);   // fija la semilla del generador
  end

  initial forever #(wclk_ps/2) wclk = ~wclk;
  initial begin
    #(rclk_ps/3);                       // desfase inicial entre relojes
    forever #(rclk_ps/2) rclk = ~rclk;
  end

  // Reset de sistema: flanco de bajada real para disparar el reset asincrono
  initial begin
    #1 wrst_n = 0; rrst_n = 0;
    #(5*wclk_ps + 5*rclk_ps);
    @(negedge wclk) wrst_n = 1;
    @(negedge rclk) rrst_n = 1;
  end

  // Chequeo de estado tras reset
  initial begin
    @(posedge wrst_n);
    @(posedge rrst_n);
    #1;
    if (wfull !== 1'b0 || rempty !== 1'b1) begin
      $display("[ERR] estado tras reset: wfull=%b rempty=%b", wfull, rempty);
      errors++;
    end
  end

  // Escritor: maneja en negedge, evalua aceptacion en posedge
  always @(negedge wclk) begin
    if (wrst_n && wr_cnt < n) begin
      winc  <= (($urandom % 100) < wr_busy);
      wdata <= $urandom;
    end else begin
      winc <= 1'b0;
    end
  end

  always @(posedge wclk) begin
    if (wrst_n && winc) begin
      if (!wfull) begin
        model[wr_cnt % MAXN] = wdata;
        wr_cnt++;
        if (wr_cnt - rd_cnt > DEPTH) begin
          $display("[ERR] %0t ocupacion del modelo %0d > DEPTH (overflow aceptado)", $time, wr_cnt - rd_cnt);
          errors++;
        end
        if (wr_cnt - rd_cnt > max_occ) max_occ = wr_cnt - rd_cnt;
      end else begin
        ovf_attempts++;
      end
    end
  end

  // Lector
  always @(negedge rclk) begin
    if (rrst_n && rd_cnt < n) rinc <= (($urandom % 100) < rd_busy);
    else                      rinc <= 1'b0;
  end

  always @(posedge rclk) begin
    if (rrst_n && rinc) begin
      if (!rempty) begin
        if (rd_cnt >= wr_cnt) begin
          $display("[ERR] %0t lectura aceptada con el modelo vacio (underflow)", $time);
          errors++;
        end else if (rdata !== model[rd_cnt % MAXN]) begin
          if (errors < 10)
            $display("[ERR] %0t dato #%0d: esperado 0x%02h, obtenido 0x%02h",
                     $time, rd_cnt, model[rd_cnt % MAXN], rdata);
          errors++;
        end
        rd_cnt++;
      end else begin
        udf_attempts++;
      end
    end
  end

  // Punteros Gray: maximo un bit cambia por ciclo (adelanto de la SVA A3/A4)
  // (funcion propia: $onehot no es confiable en Icarus 12)
  function automatic bit onehot(input logic [ADDR_W:0] x);
    return (x != 0) && ((x & (x - 1'b1)) == 0);
  endfunction
  logic [ADDR_W:0] wptr_q, rptr_q;
  always @(posedge wclk) begin
    if (wrst_n && wptr_q !== dut.wptr && !onehot(wptr_q ^ dut.wptr)) begin
      if (errors < 10) $display("[ERR] %0t wptr Gray %b -> %b", $time, wptr_q, dut.wptr);
      errors++;
    end
    wptr_q <= dut.wptr;
  end
  always @(posedge rclk) begin
    if (rrst_n && rptr_q !== dut.rptr && !onehot(rptr_q ^ dut.rptr)) begin
      if (errors < 10) $display("[ERR] %0t rptr Gray %b -> %b", $time, rptr_q, dut.rptr);
      errors++;
    end
    rptr_q <= dut.rptr;
  end

  // Fin de prueba y watchdog
  initial begin
    wait (rd_cnt == n);
    #(10*wclk_ps);
    $display("[SMOKE] escrituras=%0d lecturas=%0d max_ocupacion=%0d intentos_overflow=%0d intentos_underflow=%0d",
             wr_cnt, rd_cnt, max_occ, ovf_attempts, udf_attempts);
    if (errors == 0) $display("[SMOKE] PASS");
    else             $display("[SMOKE] FAIL errores=%0d", errors);
    $finish;
  end

  initial begin
    #(longint'(n) * 200 * (wclk_ps + rclk_ps));
    $display("[SMOKE] FAIL timeout (escrituras=%0d lecturas=%0d)", wr_cnt, rd_cnt);
    $finish;
  end

endmodule
