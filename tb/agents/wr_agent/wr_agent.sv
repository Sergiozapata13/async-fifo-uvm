// wr_agent.sv
// Agente del dominio de escritura: sequencer + driver (si es activo) + monitor.

typedef uvm_sequencer #(wr_item) wr_sequencer;

class wr_agent extends uvm_agent;
  `uvm_component_utils(wr_agent)

  virtual fifo_wr_if #(DATA_W) vif;
  wr_sequencer seqr;
  wr_driver    drv;
  wr_monitor   mon;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual fifo_wr_if #(DATA_W))::get(this, "", "vif", vif))
      `uvm_fatal("WR_AGT", "no se encontro 'vif' en config_db")
    mon = wr_monitor::type_id::create("mon", this);
    if (get_is_active() == UVM_ACTIVE) begin
      seqr = wr_sequencer::type_id::create("seqr", this);
      drv  = wr_driver::type_id::create("drv", this);
    end
  endfunction

  function void connect_phase(uvm_phase phase);
    mon.vif = vif;
    if (get_is_active() == UVM_ACTIVE) begin
      drv.vif = vif;
      drv.seq_item_port.connect(seqr.seq_item_export);
    end
  endfunction
endclass
