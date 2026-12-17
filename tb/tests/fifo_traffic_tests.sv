// fifo_traffic_tests.sv
// Tests con trafico en ambos dominios. Todos terminan con el FIFO vaciado
// y exigen residuo 0 en el scoreboard.

// Base para tests que vacian el FIFO al final
class fifo_drain_base_test extends fifo_base_test;
  `uvm_component_utils(fifo_drain_base_test)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  // Escribe con 'wseq' y lee en paralelo hasta vaciar todo lo escrito
  task run_traffic(wr_burst_seq wseq, bit rd_zero_idle);
    rd_drain_seq rseq;
    rseq           = rd_drain_seq::type_id::create("rseq");
    rseq.wr_mon    = env.wr_agt.mon;
    rseq.rd_mon    = env.rd_agt.mon;
    rseq.zero_idle = rd_zero_idle;
    fork
      begin
        wseq.start(env.wr_agt.seqr);
        repeat (4) @(posedge wr_vif.wclk);   // deja asentar la ultima escritura
        rseq.wr_done = 1'b1;
      end
      rseq.start(env.rd_agt.seqr);
    join
  endtask

  function void check_phase(uvm_phase phase);
    fifo_scoreboard sb = env.sb;
    if (sb.n_rd == 0)
      `uvm_error("CHECK", "el test no hizo ninguna lectura comparada")
    if (sb.residue() != 0)
      `uvm_error("CHECK", $sformatf("quedaron %0d palabras sin leer", sb.residue()))
  endfunction
endclass

// T1: pocas palabras, prueba de vida del ambiente completo
class smoke_test extends fifo_drain_base_test;
  `uvm_component_utils(smoke_test)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    wr_burst_seq wseq;
    phase.raise_objection(this);
    wait_reset_done();
    wseq = wr_burst_seq::type_id::create("wseq");
    if (!wseq.randomize() with { n == 20; })
      `uvm_fatal("TEST", "fallo la aleatorizacion")
    run_traffic(wseq, 1'b0);
    repeat (5) @(posedge rd_vif.rclk);
    phase.drop_objection(this);
  endtask
endclass

// T2: llenar hasta wfull (con intentos de overflow) y vaciar hasta rempty
// (con intentos de underflow), varias rondas.
class fill_drain_test extends fifo_drain_base_test;
  `uvm_component_utils(fill_drain_test)

  int unsigned rounds = 4;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    wr_burst_seq wseq;
    rd_burst_seq rseq;
    int unsigned target;
    phase.raise_objection(this);
    wait_reset_done();
    repeat (rounds) begin
      // Llenar: DEPTH + 6 escrituras seguidas, sin lecturas
      wseq = wr_burst_seq::type_id::create("wseq");
      if (!wseq.randomize() with { n == DEPTH + 6; zero_idle == 1'b1; })
        `uvm_fatal("TEST", "fallo la aleatorizacion")
      wseq.start(env.wr_agt.seqr);
      repeat (4) @(posedge wr_vif.wclk);
      if (wr_vif.wfull !== 1'b1)
        `uvm_error("CHECK", "wfull no se activo tras llenar el FIFO")

      // Vaciar: leer hasta recuperar todo lo aceptado, luego 6 intentos con rempty
      target = env.wr_agt.mon.n_accepted;
      while (env.rd_agt.mon.n_accepted < target) begin
        rseq = rd_burst_seq::type_id::create("rseq");
        if (!rseq.randomize() with { n == 1; zero_idle == 1'b1; })
          `uvm_fatal("TEST", "fallo la aleatorizacion")
        rseq.start(env.rd_agt.seqr);
      end
      rseq = rd_burst_seq::type_id::create("rseq");
      if (!rseq.randomize() with { n == 6; zero_idle == 1'b1; })
        `uvm_fatal("TEST", "fallo la aleatorizacion")
      rseq.start(env.rd_agt.seqr);
      repeat (4) @(posedge rd_vif.rclk);
      if (rd_vif.rempty !== 1'b1)
        `uvm_error("CHECK", "rempty no se activo tras vaciar el FIFO")
    end
    phase.drop_objection(this);
  endtask

  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (env.wr_agt.mon.n_overflow == 0)
      `uvm_error("CHECK", "no hubo intentos de overflow")
    if (env.rd_agt.mon.n_underflow == 0)
      `uvm_error("CHECK", "no hubo intentos de underflow")
  endfunction
endclass

// T5: trafico aleatorio en ambos lados (relaciones de reloj por plusarg)
class random_test extends fifo_drain_base_test;
  `uvm_component_utils(random_test)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    wr_burst_seq wseq;
    phase.raise_objection(this);
    wait_reset_done();
    repeat (4) begin
      wseq = wr_burst_seq::type_id::create("wseq");
      if (!wseq.randomize() with { n inside {[50:150]}; })
        `uvm_fatal("TEST", "fallo la aleatorizacion")
      run_traffic(wseq, 1'b0);
    end
    repeat (5) @(posedge rd_vif.rclk);
    phase.drop_objection(this);
  endtask
endclass
