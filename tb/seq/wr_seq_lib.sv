// wr_seq_lib.sv
// Secuencias del dominio de escritura.

// N escrituras; con zero_idle = 1 van seguidas (rafaga).
class wr_burst_seq extends uvm_sequence #(wr_item);
  `uvm_object_utils(wr_burst_seq)

  rand int unsigned n;
  rand bit          zero_idle;

  constraint c_n { n inside {[1:256]}; }

  function new(string name = "wr_burst_seq");
    super.new(name);
  endfunction

  task body();
    bit zi;
    zi = zero_idle;
    repeat (n) begin
      req = wr_item::type_id::create("req");
      start_item(req);
      if (!req.randomize() with { (zi == 1'b1) -> (idle == 0); })
        `uvm_fatal("WR_SEQ", "fallo la aleatorizacion del item")
      finish_item(req);
    end
  endtask
endclass
