// rd_item.sv
// Un intento de lectura: espera 'idle' ciclos y luego pulsa rinc un ciclo.
// 'data' y 'accepted' los llena el monitor (rinc && !rempty en el flanco).

class rd_item extends uvm_sequence_item;
  `uvm_object_utils(rd_item)

  rand int unsigned     idle;
  bit [DATA_W-1:0]      data;       // solo monitor
  bit                   accepted;   // solo monitor

  constraint c_idle {
    idle dist { 0 := 60, [1:3] :/ 30, [4:10] :/ 10 };
  }

  function new(string name = "rd_item");
    super.new(name);
  endfunction

  function void do_copy(uvm_object rhs);
    rd_item t;
    super.do_copy(rhs);
    if (!$cast(t, rhs)) `uvm_fatal("COPY", "tipo incompatible")
    idle     = t.idle;
    data     = t.data;
    accepted = t.accepted;
  endfunction

  function string convert2string();
    return $sformatf("data=0x%0h idle=%0d accepted=%0b", data, idle, accepted);
  endfunction
endclass
