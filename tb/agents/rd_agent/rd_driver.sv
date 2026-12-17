// rd_driver.sv
// Maneja rinc. A proposito NO mira rempty: asi se puede probar underflow.
// Sin item disponible, deja rinc en 0.

class rd_driver extends uvm_driver #(rd_item);
  `uvm_component_utils(rd_driver)

  virtual fifo_rd_if #(DATA_W) vif;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    vif.rinc <= 1'b0;
    forever begin
      if (vif.rrst_n !== 1'b1) begin
        vif.drv_cb.rinc <= 1'b0;
        @(posedge vif.rrst_n);
      end
      seq_item_port.try_next_item(req);
      if (req == null) begin
        @(vif.drv_cb);
        vif.drv_cb.rinc <= 1'b0;
      end else begin
        repeat (req.idle) begin
          @(vif.drv_cb);
          vif.drv_cb.rinc <= 1'b0;
        end
        @(vif.drv_cb);
        vif.drv_cb.rinc <= 1'b1;
        seq_item_port.item_done();
      end
    end
  endtask
endclass
