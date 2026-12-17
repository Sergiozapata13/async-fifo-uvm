// hello_uvm.sv
// Prueba minima para confirmar que el simulador compila y corre UVM 1.2:
// factory, config_db, fases y objeciones.

`include "uvm_macros.svh"

package hello_pkg;
  import uvm_pkg::*;

  class hello_test extends uvm_test;
    `uvm_component_utils(hello_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      int unsigned depth;
      super.build_phase(phase);
      if (!uvm_config_db#(int unsigned)::get(this, "", "depth", depth))
        `uvm_fatal("HELLO", "config_db no entrego 'depth'")
      `uvm_info("HELLO", $sformatf("config_db OK, depth = %0d", depth), UVM_LOW)
    endfunction

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      `uvm_info("HELLO", $sformatf("UVM funcionando: %s", uvm_revision_string()), UVM_LOW)
      #100ns;
      phase.drop_objection(this);
    endtask
  endclass
endpackage

module hello_top;
  import uvm_pkg::*;
  import hello_pkg::*;

  initial begin
    uvm_config_db#(int unsigned)::set(null, "uvm_test_top", "depth", 16);
    run_test("hello_test");
  end
endmodule
