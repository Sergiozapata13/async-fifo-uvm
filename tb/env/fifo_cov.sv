// fifo_cov.sv
// Modelo de cobertura funcional. Lleva su propio contador de ocupacion (la
// vista de un observador ideal) y muestrea en cada intento de escritura o
// lectura, en cada reset y al final del test.
//
//   cg_wr    : resultado de la escritura x ocupacion previa, patrones de dato
//   cg_rd    : resultado de la lectura x ocupacion previa, patrones de dato
//   cg_reset : estado del FIFO al llegar el reset x trafico reciente
//   cg_end   : relacion de relojes x (llego a lleno), wraparound de punteros
//
// Bins "pesimistas" (F7): escritura bloqueada con DEPTH-1 palabras y lectura
// bloqueada con 1 palabra; solo ocurren por la latencia de los flags.

class fifo_cov extends uvm_component;
  `uvm_component_utils(fifo_cov)

  uvm_analysis_imp_wr #(wr_item, fifo_cov) wr_imp;
  uvm_analysis_imp_rd #(rd_item, fifo_cov) rd_imp;
  virtual fifo_wr_if #(DATA_W) wr_vif;

  // Variables muestreadas
  int unsigned     occ;            // ocupacion antes de la operacion
  bit              acc;            // operacion aceptada
  bit [DATA_W-1:0] d;
  int unsigned     rst_occ;
  bit              rst_traffic;
  int unsigned     ratio_x100;     // rclk_ps * 100 / wclk_ps (>100: escritura mas rapida)
  bit              reached_full, reached_empty, wrap_w, wrap_r;

  int unsigned n_wr_acc, n_rd_acc;
  realtime     last_attempt = -1.0e12;
  int          wclk_ps = 10000, rclk_ps = 13000;

  covergroup cg_wr;
    option.per_instance = 1;
    cp_acc: coverpoint acc { bins blocked = {0}; bins accepted = {1}; }
    cp_occ: coverpoint occ {
      bins empty       = {0};
      bins one         = {1};
      bins mid         = {[2:DEPTH-2]};
      bins almost_full = {DEPTH-1};
      bins full        = {DEPTH};
    }
    cp_data: coverpoint d iff (acc) {
      bins zeros = {'0};
      bins ones  = {{DATA_W{1'b1}}};
      bins other = {[1:{DATA_W{1'b1}} - 1]};
    }
    x_acc_occ: cross cp_acc, cp_occ {
      ignore_bins blk_low  = binsof(cp_acc.blocked)  && binsof(cp_occ) intersect {[0:DEPTH-2]};
      ignore_bins acc_full = binsof(cp_acc.accepted) && binsof(cp_occ.full);  // seria overflow
    }
  endgroup

  covergroup cg_rd;
    option.per_instance = 1;
    cp_acc: coverpoint acc { bins blocked = {0}; bins accepted = {1}; }
    cp_occ: coverpoint occ {
      bins empty       = {0};
      bins one         = {1};
      bins mid         = {[2:DEPTH-2]};
      bins almost_full = {DEPTH-1};
      bins full        = {DEPTH};
    }
    cp_data: coverpoint d iff (acc) {
      bins zeros = {'0};
      bins ones  = {{DATA_W{1'b1}}};
      bins other = {[1:{DATA_W{1'b1}} - 1]};
    }
    x_acc_occ: cross cp_acc, cp_occ {
      ignore_bins acc_empty = binsof(cp_acc.accepted) && binsof(cp_occ.empty);  // seria underflow
      ignore_bins blk_high  = binsof(cp_acc.blocked)  && binsof(cp_occ) intersect {[2:DEPTH]};
    }
  endgroup

  covergroup cg_reset;
    option.per_instance = 1;
    cp_state: coverpoint rst_occ {
      bins empty   = {0};
      bins partial = {[1:DEPTH-1]};
      bins full    = {DEPTH};
    }
    cp_traffic: coverpoint rst_traffic { bins idle = {0}; bins active = {1}; }
    x_state_traffic: cross cp_state, cp_traffic;
  endgroup

  covergroup cg_end;
    option.per_instance = 1;
    cp_ratio: coverpoint ratio_x100 {
      bins rd_much_faster = {[0:25]};
      bins rd_faster      = {[26:94]};
      bins equal          = {[95:105]};
      bins wr_faster      = {[106:399]};
      bins wr_much_faster = {[400:$]};
    }
    cp_full:  coverpoint reached_full  { bins yes = {1}; }
    cp_empty: coverpoint reached_empty { bins yes = {1}; }
    cp_wrap_w: coverpoint wrap_w { bins yes = {1}; }
    cp_wrap_r: coverpoint wrap_r { bins yes = {1}; }
    x_ratio_full: cross cp_ratio, cp_full;
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    wr_imp   = new("wr_imp", this);
    rd_imp   = new("rd_imp", this);
    cg_wr    = new();
    cg_rd    = new();
    cg_reset = new();
    cg_end   = new();
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual fifo_wr_if #(DATA_W))::get(this, "", "wr_vif", wr_vif))
      `uvm_fatal("COV", "no se encontro 'wr_vif' en config_db")
    if (!uvm_config_db#(int)::get(this, "", "wclk_ps", wclk_ps)) wclk_ps = 10000;
    if (!uvm_config_db#(int)::get(this, "", "rclk_ps", rclk_ps)) rclk_ps = 13000;
  endfunction

  function void write_wr(wr_item t);
    last_attempt = $realtime;
    acc = t.accepted;
    d   = t.data;
    cg_wr.sample();
    if (acc) begin
      occ++;
      n_wr_acc++;
      if (occ == DEPTH) reached_full = 1'b1;
    end
  endfunction

  function void write_rd(rd_item t);
    last_attempt = $realtime;
    acc = t.accepted;
    d   = t.data;
    cg_rd.sample();
    if (acc && occ > 0) begin
      occ--;
      n_rd_acc++;
      if (occ == 0) reached_empty = 1'b1;
    end
  endfunction

  // Reset: estado al llegar y trafico en los ultimos 20 ciclos del reloj lento
  task run_phase(uvm_phase phase);
    realtime window;
    window = (wclk_ps > rclk_ps ? wclk_ps : rclk_ps) * 20 * 1ps;
    forever begin
      @(negedge wr_vif.wrst_n);
      rst_occ     = occ;
      rst_traffic = (($realtime - last_attempt) < window);
      cg_reset.sample();
      occ = 0;
    end
  endtask

  function void extract_phase(uvm_phase phase);
    ratio_x100 = (rclk_ps * 100) / wclk_ps;
    wrap_w     = (n_wr_acc >= 2 * DEPTH);
    wrap_r     = (n_rd_acc >= 2 * DEPTH);
    cg_end.sample();
  endfunction

  function void report_phase(uvm_phase phase);
    `uvm_info("COV", $sformatf("cobertura de esta corrida: cg_wr=%0.1f%% cg_rd=%0.1f%% cg_reset=%0.1f%% cg_end=%0.1f%%",
              cg_wr.get_inst_coverage(), cg_rd.get_inst_coverage(),
              cg_reset.get_inst_coverage(), cg_end.get_inst_coverage()), UVM_LOW)
  endfunction
endclass
