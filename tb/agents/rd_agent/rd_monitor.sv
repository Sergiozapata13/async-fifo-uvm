// rd_monitor.sv
// Publica cada intento de lectura. rdata es first-word-fall-through, asi que el
// dato leido es el que hay en rdata justo antes del flanco que acepta la lectura.

class rd_monitor extends uvm_monitor;
  `uvm_component_utils(rd_monitor)

  virtual fifo_rd_if #(DATA_W) vif;
  uvm_analysis_port #(rd_item) ap;

  int unsigned n_accepted;
  int unsigned n_underflow;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  task run_phase(uvm_phase phase);
    rd_item tr;
    forever begin
      @(vif.mon_cb);
      if (vif.mon_cb.rrst_n === 1'b1 && vif.mon_cb.rinc === 1'b1) begin
        tr          = rd_item::type_id::create("tr");
        tr.accepted = (vif.mon_cb.rempty === 1'b0);
        tr.data     = vif.mon_cb.rdata;
        if (tr.accepted) n_accepted++;
        else             n_underflow++;
        `uvm_info("RD_MON", tr.convert2string(), UVM_HIGH)
        ap.write(tr);
      end
    end
  endtask

  function void report_phase(uvm_phase phase);
    `uvm_info("RD_MON", $sformatf("lecturas aceptadas=%0d, intentos con rempty=%0d",
              n_accepted, n_underflow), UVM_LOW)
  endfunction
endclass
