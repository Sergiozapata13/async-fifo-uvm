// fifo_base_test.sv
// Test base: crea el ambiente, pasa las interfaces y fija politicas de reporte.

class fifo_base_test extends uvm_test;
  `uvm_component_utils(fifo_base_test)

  fifo_env env;
  virtual fifo_wr_if #(DATA_W) wr_vif;
  virtual fifo_rd_if #(DATA_W) rd_vif;
  int wclk_ps = 10000;
  int rclk_ps = 13000;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual fifo_wr_if #(DATA_W))::get(this, "", "wr_vif", wr_vif))
      `uvm_fatal("TEST", "no se encontro 'wr_vif' en config_db")
    if (!uvm_config_db#(virtual fifo_rd_if #(DATA_W))::get(this, "", "rd_vif", rd_vif))
      `uvm_fatal("TEST", "no se encontro 'rd_vif' en config_db")
    uvm_config_db#(virtual fifo_wr_if #(DATA_W))::set(this, "env.wr_agt", "vif", wr_vif);
    uvm_config_db#(virtual fifo_rd_if #(DATA_W))::set(this, "env.rd_agt", "vif", rd_vif);
    uvm_config_db#(virtual fifo_wr_if #(DATA_W))::set(this, "env.*", "wr_vif", wr_vif);
    if (!uvm_config_db#(int)::get(this, "", "wclk_ps", wclk_ps)) wclk_ps = 10000;
    if (!uvm_config_db#(int)::get(this, "", "rclk_ps", rclk_ps)) rclk_ps = 13000;
    env = fifo_env::type_id::create("env", this);
  endfunction

  function void end_of_elaboration_phase(uvm_phase phase);
    uvm_report_server srv;
    srv = uvm_report_server::get_server();
    srv.set_max_quit_count(20);   // corta la simulacion tras 20 errores
    uvm_top.print_topology();
  endfunction

  // Espera a que termine el reset de ambos dominios
  task wait_reset_done();
    wait (wr_vif.wrst_n === 1'b1 && rd_vif.rrst_n === 1'b1);
    repeat (2) @(posedge wr_vif.wclk);
  endtask

  // Reset de sistema a mitad de operacion: aserta ambos dominios a la vez,
  // los mantiene 'cycles' ciclos y libera cada uno sincronizado a su reloj.
  // Verifica el estado posterior (F10/F11).
  task apply_reset(int unsigned cycles = 4);
    @(negedge wr_vif.wclk);
    `uvm_info("RESET", "aplicando reset a mitad de operacion", UVM_LOW)
    wr_vif.wrst_n = 1'b0;
    rd_vif.rrst_n = 1'b0;
    repeat (cycles) @(posedge wr_vif.wclk);
    repeat (cycles) @(posedge rd_vif.rclk);
    @(negedge wr_vif.wclk) wr_vif.wrst_n = 1'b1;
    @(negedge rd_vif.rclk) rd_vif.rrst_n = 1'b1;
    @(posedge rd_vif.rclk);
    #1ps;
    if (wr_vif.wfull !== 1'b0 || rd_vif.rempty !== 1'b1)
      `uvm_error("RESET", $sformatf("estado tras reset incorrecto: wfull=%b rempty=%b",
                 wr_vif.wfull, rd_vif.rempty))
    repeat (2) @(posedge wr_vif.wclk);
  endtask

  // Espera sin trafico el equivalente a 30 ciclos del reloj mas lento
  task wait_idle();
    #((wclk_ps > rclk_ps ? wclk_ps : rclk_ps) * 30 * 1ps);
  endtask

  function void report_phase(uvm_phase phase);
    uvm_report_server srv;
    srv = uvm_report_server::get_server();
    if (srv.get_severity_count(UVM_ERROR) + srv.get_severity_count(UVM_FATAL) == 0)
      `uvm_info("RESULT", "*** TEST PASSED ***", UVM_NONE)
    else
      `uvm_info("RESULT", "*** TEST FAILED ***", UVM_NONE)
  endfunction
endclass
