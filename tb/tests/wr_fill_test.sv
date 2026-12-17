// wr_fill_test.sv
// Sin lecturas: escribe 2*DEPTH + 8 veces seguidas.
// Esperado: exactamente DEPTH escrituras aceptadas, el resto bloqueadas por wfull,
// y wfull en 1 al final. Cubre F2 y F4 desde el lado de escritura.

class wr_fill_test extends fifo_base_test;
  `uvm_component_utils(wr_fill_test)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    wr_burst_seq seq;
    phase.raise_objection(this);
    wait_reset_done();

    seq = wr_burst_seq::type_id::create("seq");
    if (!seq.randomize() with { n == 2*DEPTH + 8; zero_idle == 1'b1; })
      `uvm_fatal("TEST", "fallo la aleatorizacion de la secuencia")
    seq.start(env.wr_agt.seqr);

    repeat (5) @(posedge wr_vif.wclk);
    phase.drop_objection(this);
  endtask

  function void check_phase(uvm_phase phase);
    wr_monitor mon = env.wr_agt.mon;
    if (mon.n_accepted != DEPTH)
      `uvm_error("CHECK", $sformatf("aceptadas=%0d, esperado %0d", mon.n_accepted, DEPTH))
    if (mon.n_overflow != DEPTH + 8)
      `uvm_error("CHECK", $sformatf("bloqueadas por wfull=%0d, esperado %0d", mon.n_overflow, DEPTH + 8))
    if (wr_vif.wfull !== 1'b1)
      `uvm_error("CHECK", "wfull deberia estar en 1 al final")
    else
      `uvm_info("CHECK", $sformatf("FIFO lleno con %0d palabras; %0d intentos bloqueados",
                mon.n_accepted, mon.n_overflow), UVM_LOW)
  endfunction
endclass
