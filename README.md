# async-fifo-uvm

FIFO asíncrono de doble reloj (punteros Gray + sincronizadores de 2 FF), diseñado desde cero y verificado con UVM 1.2, aserciones SVA y cobertura funcional y de código.

> Estado: **semana 1 — RTL y aserciones SVA validados en Icarus, Verilator y Vivado xsim 2025.2.** Siguiente: agente de escritura UVM.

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

## Correr

| Script | Herramienta | Qué hace |
| --- | --- | --- |
| `./sim/smoke.sh [BUG_n]` | Verilator (lint) + Icarus | Lint y 15 corridas de humo |
| `./sim/sva_check.sh [BUG_n\|SYNC1]` | Verilator `--assert` | Humo con las aserciones SVA ligadas por `bind` |
| `sim\xsim\hello.bat` / `run_xsim.sh hello` | Vivado xsim 2025.2 | Hello world de UVM 1.2 |
| `sim\xsim\smoke_sva.bat [BUG_n]` / `run_xsim.sh smoke` | Vivado xsim 2025.2 | Humo + SVA |
| `sim\xsim\uvm.bat [TEST] [SEED] [BUG_n]` / `run_xsim.sh uvm` | Vivado xsim 2025.2 | Un test UVM |
| `sim\xsim\regress.bat [BUG_n]` | Vivado xsim 2025.2 | Regresión UVM: 45 corridas, resumen y cobertura funcional combinada (HTML) |
| `sim\xsim\bug_sweep.bat` | Vivado xsim 2025.2 | Regresión con cada bug B1–B8: matriz de detección |

## Aserciones (`sva/`)

15 aserciones y 6 cover properties en `async_fifo_sva.sv`, conectadas con `bind` sin tocar el RTL. En el flujo UVM (`+define+ASYNC_FIFO_UVM`) cada fallo se reporta como `UVM_ERROR` y hace fallar el test. Cubren: protección de overflow y underflow, punteros Gray de un bit, flags contra ocupación, estado de reset, ausencia de X y latencia del sincronizador.

## Resultados

| Configuración | Resultado |
| --- | --- |
| RTL limpio, 5 relaciones de reloj (1:1 a 8:1 y 1:8), 3 semillas | 15/15 PASS, ocupación máxima 16/16 |

| Bug inyectado | Humo sin SVA (de 15) | Humo + SVA (de 15) | **Regresión UVM (de 27)** | Quién lo detecta |
| --- | --- | --- | --- | --- |
| B1 conversión Gray errónea | 15 | 15 | **27** | A3, A5, A7, A7R + scoreboard |
| B2 comparación de lleno sin invertir MSB | 15 | 15 | **27** | A5, A7, A7R + scoreboard |
| B3 escritura con lleno | 12 | 12 | **23** | A1, A7 + scoreboard (solo si el FIFO llega a llenarse) |
| B4 lectura con vacío | 15 | 15 | **24** | A2, A7R + scoreboard |
| B5 rempty con puntero actual | 5 | 15 | **24** | A6 |
| B6 dirección de lectura + 1 | 15 | 15 | **24** | solo el scoreboard (error de dato) |
| B7 reset incompleto del sincronizador | 14 | 0 | **27** | A8 (simulación de 4 estados: la etapa sin reset queda en X) |
| B8 sincronizador de 1 etapa | 0 | 15 | **27** | A11, A12 (latencia estructural) |

Las corridas que no fallan con B3–B6 son las de `wr_fill_test` (no lee) o tráfico donde el FIFO nunca se llena: son casos donde el bug no se ejercita. **Los 8 bugs se detectan automáticamente.**

## Próximos pasos

- [x] Módulo SVA (`sva/async_fifo_sva.sv`) conectado con `bind`
- [x] Hello world de UVM y humo con SVA en xsim (5/5 PASS)
- [x] Interfaces y agente de escritura UVM (`wr_fill_test` PASS en xsim; con BUG_3 falla por SVA)
- [x] Agente de lectura, modelo de referencia y scoreboard: regresión 27/27 PASS; BUG_6 detectado por el scoreboard en 24/27
- [ ] `mid_reset_test` (T10) y cobertura funcional — escritos, pendientes de correr
- [ ] Cierre de cobertura funcional al 100 % y cobertura de código
- [ ] Corrida en Cadence Xcelium (EDA Playground)
