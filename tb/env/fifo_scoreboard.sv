// fifo_scoreboard.sv
// Scoreboard con modelo de referencia (cola de DEPTH entradas).
//   escritura aceptada -> se agrega al modelo
//   lectura aceptada   -> se compara contra la cabeza del modelo
// Ademas detecta overflow/underflow aceptados por el DUT.
// Es seguro mezclar los dos dominios: una palabra solo puede leerse varios
// ciclos despues de escrita (latencia de sincronizacion de rempty).

`uvm_analysis_imp_decl(_wr)
`uvm_analysis_imp_decl(_rd)

class fifo_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(fifo_scoreboard)

  uvm_analysis_imp_wr #(wr_item, fifo_scoreboard) wr_imp;
  uvm_analysis_imp_rd #(rd_item, fifo_scoreboard) rd_imp;

  virtual fifo_wr_if #(DATA_W) wr_vif;
  bit [DATA_W-1:0] model[$];

  int unsigned n_wr, n_rd, n_match, n_mismatch;
  int unsigned max_occ;
  int unsigned n_resets, n_discarded;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    wr_imp = new("wr_imp", this);
    rd_imp = new("rd_imp", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual fifo_wr_if #(DATA_W))::get(this, "", "wr_vif", wr_vif))
      `uvm_fatal("SB", "no se encontro 'wr_vif' en config_db")
  endfunction

  // Reset de sistema: el contenido del FIFO se descarta
  task run_phase(uvm_phase phase);
    forever begin
      @(negedge wr_vif.wrst_n);
      n_resets++;
      n_discarded += model.size();
      if (model.size() > 0)
        `uvm_info("SB", $sformatf("reset: se descartan %0d palabras", model.size()), UVM_MEDIUM)
      model.delete();
    end
  endtask

  function void write_wr(wr_item t);
    if (!t.accepted) return;
    n_wr++;
    model.push_back(t.data);
    if (model.size() > max_occ) max_occ = model.size();
    if (model.size() > DEPTH)
      `uvm_error("SB_OVF", $sformatf("el DUT acepto una escritura con el FIFO lleno (ocupacion %0d)",
                 model.size()))
  endfunction

  function void write_rd(rd_item t);
    bit [DATA_W-1:0] exp;
    if (!t.accepted) return;
    n_rd++;
    if (model.size() == 0) begin
      `uvm_error("SB_UDF", $sformatf("el DUT entrego 0x%0h con el FIFO vacio (underflow)", t.data))
      return;
    end
    exp = model.pop_front();
    if (t.data === exp) n_match++;
    else begin
      n_mismatch++;
      `uvm_error("SB_DATA", $sformatf("lectura #%0d: esperado 0x%0h, obtenido 0x%0h",
                 n_rd, exp, t.data))
    end
  endfunction

  function int unsigned residue();
    return model.size();
  endfunction

  function void report_phase(uvm_phase phase);
    `uvm_info("SB", $sformatf("escrituras=%0d lecturas=%0d coinciden=%0d errores=%0d ocupacion_max=%0d residuo=%0d resets=%0d descartadas=%0d",
              n_wr, n_rd, n_match, n_mismatch, max_occ, model.size(), n_resets, n_discarded), UVM_LOW)
  endfunction
endclass
