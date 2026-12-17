// bind_async_fifo.sv
// Conecta async_fifo_sva a cada instancia de async_fifo, por nombre (.*).

bind async_fifo async_fifo_sva #(
  .DATA_W (DATA_W),
  .ADDR_W (ADDR_W)
) u_sva (.*);
