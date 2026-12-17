// mid_reset_test.sv
// T10: reset de sistema a mitad de operacion. Recorre los estados del FIFO al
// llegar el reset (vacio, parcial, lleno) con y sin trafico reciente, y uno con
// trafico activo en ambos lados. Tras cada reset verifica wfull=0, rempty=1
// (apply_reset) y al final que el ambiente se recupera: trafico limpio y residuo 0.
// Cubre F10 y F11.

class mid_reset_test extends fifo_drain_base_test;
  `uvm_component_utils(mid_reset_test)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task write_n(int unsigned cnt);
    wr_burst_seq wseq;
    wseq = wr_burst_seq::type_id::create("wseq");
    if (!wseq.randomize() with { n == cnt; zero_idle == 1'b1; })
      `uvm_fatal("TEST", "fallo la aleatorizacion")
    wseq.start(env.wr_agt.seqr);
  endtask

  task traffic_n(int unsigned cnt);
    wr_burst_seq wseq;
    wseq = wr_burst_seq::type_id::create("wseq");
    if (!wseq.randomize() with { n == cnt; })
      `uvm_fatal("TEST", "fallo la aleatorizacion")
    run_traffic(wseq, 1'b0);
  endtask

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    wait_reset_done();

    // 1. Parcial, sin trafico reciente
    write_n(DEPTH / 2);
    wait_idle();
    apply_reset();

    // 2. Parcial, con trafico reciente
    write_n(DEPTH / 2);
    repeat (3) @(posedge wr_vif.wclk);
    apply_reset();

    // 3. Lleno, sin trafico reciente (con intentos de overflow antes)
    write_n(DEPTH + 4);
    wait_idle();
    apply_reset();

    // 4. Lleno, con trafico reciente
    write_n(DEPTH + 4);
    repeat (3) @(posedge wr_vif.wclk);
    apply_reset();

    // 5. Vacio, con trafico reciente: escribir, vaciar y resetear de inmediato
    traffic_n(4);
    apply_reset();

    // 6. Reset con trafico activo en ambos lados
    fork
      traffic_n(200);
      begin
        repeat (60) @(posedge wr_vif.wclk);
        apply_reset(3);
      end
    join

    // 7. Recuperacion: trafico limpio despues de todos los resets
    traffic_n(40);
    repeat (5) @(posedge rd_vif.rclk);
    phase.drop_objection(this);
  endtask

  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (env.sb.n_resets < 7)   // reset inicial + 6 a mitad de operacion
      `uvm_error("CHECK", $sformatf("se esperaban 7 resets, hubo %0d", env.sb.n_resets))
    if (env.sb.n_discarded == 0)
      `uvm_error("CHECK", "ningun reset descarto datos: el test no ejercito el caso")
  endfunction
endclass
