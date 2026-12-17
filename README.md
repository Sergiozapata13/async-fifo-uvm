# async-fifo-uvm

FIFO asíncrono de doble reloj (punteros Gray + sincronizadores de 2 FF), diseñado desde cero y verificado con UVM 1.2, aserciones SVA y cobertura funcional y de código.

> Estado: **semana 1 — RTL listo y validado con testbench de humo.** El ambiente UVM está en construcción.

## DUT

| Parámetro | Default | Descripción |
| --- | --- | --- |
| `DATA_W` | 8 | Ancho de dato |
| `ADDR_W` | 4 | Profundidad = 2^ADDR_W (16) |
| `SYNC_STAGES` | 2 | Etapas del sincronizador (1 solo para inyección de bugs) |

- `rdata` es first-word-fall-through: muestra la cabeza del FIFO mientras `rempty = 0`.
- `wfull` y `rempty` son registrados y pesimistas (latencia de sincronización de 2-3 ciclos).
- Escritura con `wfull` y lectura con `rempty` se ignoran.

```
rtl/
├── async_fifo.sv   top
├── fifo_mem.sv     memoria de doble puerto
├── sync_2ff.sv     sincronizador multi-bit
├── wptr_full.sv    puntero de escritura y wfull
└── rptr_empty.sv   puntero de lectura y rempty
```

## Correr el humo

Requiere Icarus Verilog 12+ y Verilator 5+.

```bash
./sim/smoke.sh          # lint + 15 corridas (5 relaciones de reloj x 3 semillas)
./sim/smoke.sh BUG_6    # mismo flujo con un bug inyectado
```

## Resultados preliminares (testbench de humo, sin UVM)

| Configuración | Resultado |
| --- | --- |
| RTL limpio, 5 relaciones de reloj (1:1 a 8:1 y 1:8), 3 semillas | 15/15 PASS, ocupación máxima 16/16 |

| Bug inyectado | Corridas que fallan (de 15) |
| --- | --- |
| B1 conversión Gray errónea | 15 |
| B2 comparación de lleno sin invertir MSB | 15 |
| B3 escritura con lleno | 12 |
| B4 lectura con vacío | 15 |
| B5 rempty con puntero actual | 5 |
| B6 dirección de lectura + 1 | 15 |
| B7 reset incompleto del sincronizador | 14 |
| B8 sincronizador de 1 etapa | 0 (esperado: la simulación RTL no modela metaestabilidad) |

B5 y B7 son los objetivos de los tests dirigidos del ambiente UVM (`boundary_test`, `mid_reset_test`).

## Próximos pasos

- [ ] Módulo SVA (`sva/async_fifo_sva.sv`) conectado con `bind`
- [ ] Interfaces y agente de escritura UVM
- [ ] Agente de lectura, modelo de referencia y scoreboard
- [ ] Tests T1–T13, cobertura y regresión
- [ ] Corrida en Cadence Xcelium (EDA Playground)
