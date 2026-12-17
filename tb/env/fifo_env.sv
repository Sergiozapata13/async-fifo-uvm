// fifo_env.sv
// Ambiente: agente de escritura, agente de lectura y scoreboard.

class fifo_env extends uvm_env;
  `uvm_component_utils(fifo_env)

  wr_agent        wr_agt;
  rd_agent        rd_agt;
  fifo_scoreboard sb;
  fifo_cov        cov;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    wr_agt = wr_agent::type_id::create("wr_agt", this);
    rd_agt = rd_agent::type_id::create("rd_agt", this);
    sb     = fifo_scoreboard::type_id::create("sb", this);
    cov    = fifo_cov::type_id::create("cov", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    wr_agt.mon.ap.connect(sb.wr_imp);
    rd_agt.mon.ap.connect(sb.rd_imp);
    wr_agt.mon.ap.connect(cov.wr_imp);
    rd_agt.mon.ap.connect(cov.rd_imp);
  endfunction
endclass
