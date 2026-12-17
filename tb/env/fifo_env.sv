// fifo_env.sv
// Ambiente: por ahora solo el agente de escritura. El agente de lectura,
// el scoreboard y la cobertura se agregan en la siguiente etapa.

class fifo_env extends uvm_env;
  `uvm_component_utils(fifo_env)

  wr_agent wr_agt;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    wr_agt = wr_agent::type_id::create("wr_agt", this);
  endfunction
endclass
