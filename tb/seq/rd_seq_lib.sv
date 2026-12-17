// rd_seq_lib.sv
// Secuencias del dominio de lectura.

// N intentos de lectura; con zero_idle = 1 van seguidos.
class rd_burst_seq extends uvm_sequence #(rd_item);
  `uvm_object_utils(rd_burst_seq)

  rand int unsigned n;
  rand bit          zero_idle;

  constraint c_n { n inside {[1:256]}; }

  function new(string name = "rd_burst_seq");
    super.new(name);
  endfunction

  task body();
    bit zi;
    zi = zero_idle;
    repeat (n) begin
      req = rd_item::type_id::create("req");
      start_item(req);
      if (!req.randomize() with { (zi == 1'b1) -> (idle == 0); })
        `uvm_fatal("RD_SEQ", "fallo la aleatorizacion del item")
      finish_item(req);
    end
  endtask
endclass

// Lee hasta vaciar todo lo escrito: sigue mientras la escritura no haya
// terminado (wr_done = 0) o queden palabras aceptadas sin leer.
// Los intentos con rempty no cuentan como lecturas.
class rd_drain_seq extends uvm_sequence #(rd_item);
  `uvm_object_utils(rd_drain_seq)

  wr_monitor wr_mon;      // asignados por el test
  rd_monitor rd_mon;
  bit        wr_done;
  bit        zero_idle;

  function new(string name = "rd_drain_seq");
    super.new(name);
  endfunction

  task body();
    bit zi;
    zi = zero_idle;
    while (!wr_done || rd_mon.n_accepted < wr_mon.n_accepted) begin
      req = rd_item::type_id::create("req");
      start_item(req);
      if (!req.randomize() with { (zi == 1'b1) -> (idle == 0); })
        `uvm_fatal("RD_SEQ", "fallo la aleatorizacion del item")
      finish_item(req);
    end
  endtask
endclass
