// wr_driver.sv
// Maneja winc/wdata. A proposito NO mira wfull: asi se puede probar overflow.
// Sin item disponible, deja winc en 0.

class wr_driver extends uvm_driver #(wr_item);
  `uvm_component_utils(wr_driver)

  virtual fifo_wr_if #(DATA_W) vif;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    vif.winc  <= 1'b0;
    vif.wdata <= '0;
    forever begin
      if (vif.wrst_n !== 1'b1) begin
        vif.drv_cb.winc <= 1'b0;
        @(posedge vif.wrst_n);
      end
      seq_item_port.try_next_item(req);
      if (req == null) begin
        @(vif.drv_cb);
        vif.drv_cb.winc <= 1'b0;
      end else begin
        repeat (req.idle) begin
          @(vif.drv_cb);
          vif.drv_cb.winc <= 1'b0;
        end
        @(vif.drv_cb);
        vif.drv_cb.winc  <= 1'b1;
        vif.drv_cb.wdata <= req.data;
        seq_item_port.item_done();
      end
    end
  endtask
endclass
