# Bitácora del proyecto

Registro de avances del FIFO asíncrono con verificación UVM. La entrada más reciente va primero.

## 2026-12-16 — RTL y testbench de humo

**Hecho**
- Especificación del DUT y plan de verificación cerrados (features F1–F12, tests T1–T13, aserciones A1–A10, modelo de cobertura, 8 bugs a inyectar).
- Decisiones: `rdata` first-word-fall-through; defaults `DATA_W = 8`, `DEPTH = 16`; Xcelium vía EDA Playground.
- RTL en 5 módulos con bugs inyectables (`+define+BUG_1..7`, `SYNC_STAGES = 1` para B8).
- Lint con Verilator `-Wall`: limpio.
- Testbench de humo en Icarus: 15/15 PASS en 5 relaciones de reloj × 3 semillas, ocupación máxima 16/16.

**Resultados del barrido de bugs (testbench de humo)**

| Bug | Corridas que fallan (de 15) |
| --- | --- |
| B1 | 15 |
| B2 | 15 |
| B3 | 12 |
| B4 | 15 |
| B5 | 5 |
| B6 | 15 |
| B7 | 14 |
| B8 | 0 (esperado) |

**Aprendido**
- `$onehot` devuelve resultados incorrectos en Icarus 12; se usa una función propia en el testbench de humo.
- B8 (sincronizador de 1 etapa) es invisible en simulación RTL, como se anticipó: la metaestabilidad no se modela.

**Siguiente**
- Módulo SVA con `bind` y "hello world" de UVM en Vivado xsim.
