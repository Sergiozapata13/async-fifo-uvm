// rd_agent.sv
// Agente del dominio de lectura: sequencer + driver (si es activo) + monitor.

typedef uvm_sequencer #(rd_item) rd_sequencer;

class rd_agent extends uvm_agent;
  `uvm_component_utils(rd_agent)

  virtual fifo_rd_if #(DATA_W) vif;
  rd_sequencer seqr;
  rd_driver    drv;
  rd_monitor   mon;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual fifo_rd_if #(DATA_W))::get(this, "", "vif", vif))
      `uvm_fatal("RD_AGT", "no se encontro 'vif' en config_db")
    mon = rd_monitor::type_id::create("mon", this);
    if (get_is_active() == UVM_ACTIVE) begin
      seqr = rd_sequencer::type_id::create("seqr", this);
      drv  = rd_driver::type_id::create("drv", this);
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
