// wr_item.sv
// Un intento de escritura: espera 'idle' ciclos y luego pulsa winc un ciclo.
// 'accepted' lo llena el monitor (winc && !wfull en el flanco).

class wr_item extends uvm_sequence_item;
  `uvm_object_utils(wr_item)

  rand bit [DATA_W-1:0] data;
  rand int unsigned     idle;
  bit                   accepted;   // solo monitor

  constraint c_data {
    data dist { '0 :/ 3, {DATA_W{1'b1}} :/ 3, [1:{DATA_W{1'b1}} - 1] :/ 94 };
  }

  constraint c_idle {
    idle dist { 0 := 60, [1:3] :/ 30, [4:10] :/ 10 };
  }

  function new(string name = "wr_item");
    super.new(name);
  endfunction

  function void do_copy(uvm_object rhs);
    wr_item t;
    super.do_copy(rhs);
    if (!$cast(t, rhs)) `uvm_fatal("COPY", "tipo incompatible")
    data     = t.data;
    idle     = t.idle;
    accepted = t.accepted;
  endfunction

  function string convert2string();
    return $sformatf("data=0x%0h idle=%0d accepted=%0b", data, idle, accepted);
  endfunction
endclass
