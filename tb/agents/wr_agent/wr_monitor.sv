// wr_monitor.sv
// Publica cada intento de escritura con su resultado (aceptada u overflow).

class wr_monitor extends uvm_monitor;
  `uvm_component_utils(wr_monitor)

  virtual fifo_wr_if #(DATA_W) vif;
  uvm_analysis_port #(wr_item) ap;

  int unsigned n_accepted;
  int unsigned n_overflow;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  task run_phase(uvm_phase phase);
    wr_item tr;
    forever begin
      @(vif.mon_cb);
      if (vif.mon_cb.wrst_n === 1'b1 && vif.mon_cb.winc === 1'b1) begin
        tr          = wr_item::type_id::create("tr");
        tr.data     = vif.mon_cb.wdata;
        tr.accepted = (vif.mon_cb.wfull === 1'b0);
        if (tr.accepted) n_accepted++;
        else             n_overflow++;
        `uvm_info("WR_MON", tr.convert2string(), UVM_HIGH)
        ap.write(tr);
      end
    end
  endtask

  function void report_phase(uvm_phase phase);
    `uvm_info("WR_MON", $sformatf("escrituras aceptadas=%0d, intentos con wfull=%0d",
              n_accepted, n_overflow), UVM_LOW)
  endfunction
endclass
