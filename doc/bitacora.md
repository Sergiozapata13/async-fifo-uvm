# Bitácora del proyecto

Registro de avances del FIFO asíncrono con verificación UVM. La entrada más reciente va primero.

## 2026-12-16 (noche, 3) — Reset a mitad de operación y cobertura funcional

**Hecho**
- `apply_reset()` en el test base: aserta ambos dominios a la vez, los libera sincronizados y verifica `wfull=0`, `rempty=1`.
- Scoreboard: vacía el modelo en cada reset y cuenta palabras descartadas. `rd_drain_seq` ahora drena según el residuo del modelo, para no bloquearse cuando un reset descarta datos.
- `mid_reset_test` (T10): reset con el FIFO parcial y lleno, con y sin tráfico reciente; vacío con tráfico; reset con tráfico activo en ambos lados; y tráfico limpio final para comprobar la recuperación.
- `fifo_cov`: 4 covergroups (`cg_wr`, `cg_rd`, `cg_reset`, `cg_end`) con crosses y bins "pesimistas" de F7 (escritura bloqueada con DEPTH-1, lectura bloqueada con 1).
- Regresión ampliada a 45 corridas (nuevas relaciones de reloj para cerrar `ratio x full`) y reporte HTML de cobertura combinada con `xcrg`.

**Resultado en xsim 2025.2 (a la primera)**
- `mid_reset_test`: PASS. 7 resets, 64 palabras descartadas (8, 8, 16, 16, 0 y 16 según el estado), recuperación limpia con 82/82 lecturas comparadas y residuo 0; ninguna aserción disparada durante los resets asíncronos con tráfico.
- Regresión ampliada: **45/45 PASS** (6 tests, 3 semillas, 6 relaciones de reloj).
- **Cobertura funcional combinada: 100 %** en los 4 covergroups; `xcrg` combinó las 45 bases (`doc/img/cov_func_groups.png`). Se cerró a la primera gracias a que las relaciones de reloj de la regresión se eligieron para cubrir `ratio x full`.
- Nota: 100 % funcional significa que se ejercitó todo lo que el modelo describe; la matriz de bugs es la evidencia complementaria.

**Siguiente:** cobertura de código y corrida en Xcelium.

## 2026-12-16 (cierre del día) — Matriz de bugs con la regresión UVM

**Resultado (`bug_sweep.bat`, corridas que fallan de 27):** B1 27 · B2 27 · B3 23 · B4 24 · B5 24 · B6 24 · B7 27 · B8 27. **Los 8 bugs se detectan automáticamente.**

**Aprendido**
- B7 no aparecía en Verilator (2 estados: lo no inicializado vale 0) y sí en xsim (4 estados: la etapa del sincronizador sin reset queda en X y A8 falla durante el reset). La simulación de 4 estados es parte de la verificación de reset.
- Las corridas que no fallan con B3–B6 son las que no ejercitan el bug (`wr_fill_test` no lee; con lectura 8× más rápida el FIFO nunca se llena). La cobertura funcional debe demostrar que cada caso se ejercitó.

**Siguiente:** `mid_reset_test` (T10) y covergroups.

## 2026-12-16 (noche, 2) — Agente de lectura, scoreboard y tests con tráfico

**Hecho**
- Agente de lectura: `rd_item`, `rd_driver` (no mira `rempty`, para probar underflow), `rd_monitor` (muestrea `rdata` antes del flanco que acepta la lectura, por ser first-word-fall-through), `rd_agent`.
- `fifo_scoreboard` con modelo de cola: compara dato y orden, y marca como error un overflow o underflow aceptado por el DUT.
- Secuencias `rd_burst_seq` y `rd_drain_seq` (lee hasta vaciar todo lo escrito).
- Tests: `smoke_test` (T1), `fill_drain_test` (T2: 4 rondas de llenado con overflow y vaciado con underflow), `random_test` (T5).
- `sim\xsim\regress.bat`: 27 corridas (5 tests, 3 semillas, 5 relaciones de reloj) con resumen PASS/FAIL.

**Resultado en xsim 2025.2 (a la primera)**
- Regresión limpia: **27/27 PASS**. En `smoke_test`, 20/20 palabras comparadas, residuo 0.
- Regresión con BUG_6: **24/27 FAIL**. Lo detecta el scoreboard en todos los tests que leen; las 3 corridas que pasan son `wr_fill_test`, que no lee. Ninguna aserción ve este bug: las capas se complementan (SVA para control, scoreboard para datos).
- Agregados `BUG_8` como macro en `tb_top` (sincronizador de 1 etapa) y `bug_sweep.bat` para la matriz completa.

## 2026-12-16 (noche) — Agente de escritura UVM

**Hecho**
- Interfaces `fifo_wr_if` y `fifo_rd_if` con clocking blocks separados para driver y monitor.
- Agente de escritura: `wr_item`, `wr_driver` (no mira `wfull`, para poder probar overflow), `wr_monitor` (marca cada intento como aceptado u overflow), `wr_agent`.
- `wr_burst_seq`, `fifo_env`, `fifo_base_test` (corta tras 20 errores, imprime TEST PASSED/FAILED) y `wr_fill_test`.
- Aserciones conectadas al reporte de UVM con la macro `SVA_ERR`: con `+define+ASYNC_FIFO_UVM` cada fallo es un `UVM_ERROR`. Esto cierra el pendiente del veredicto.
- `sim\xsim\uvm.bat` para correr cualquier test con semilla y bug opcional.

**Resultado en xsim 2025.2 (a la primera)**
- `wr_fill_test`, RTL limpio: TEST PASSED, `UVM_ERROR : 0`; 16 escrituras aceptadas y 24 bloqueadas por `wfull`, como se esperaba.
- `wr_fill_test` con BUG_3: A1 detecta la primera escritura con `wfull` a los 295 ns; A7/A7R siguen la ocupación inválida hasta 29; la simulación se corta al llegar a 20 errores.
- Al cortar por límite de errores (max quit count), UVM no ejecuta `report_phase` y no imprime TEST FAILED: la regresión debe decidir por el conteo de `UVM_ERROR`/`UVM_FATAL`.

**Siguiente:** agente de lectura, modelo de referencia y scoreboard.

## 2026-12-16 (cierre) — Humo + SVA en Vivado xsim 2025.2

**Resultado:** 5/5 corridas `[SMOKE] PASS` en xsim local, sin disparos de aserciones. Ocupación máxima 16/16 en 4 de 5 relaciones de reloj, más de 4 000 intentos de overflow y de underflow bloqueados en los casos 8:1 y 1:8.

**B5 en xsim:** A6 se dispara en las 5 relaciones de reloj. En 2 de ellas (10:13 y 8:1) el testbench de humo reporta PASS porque los datos llegan bien: sin aserciones, el bug se habría escapado. En 1:8 el error se propaga (lecturas de posiciones vacías con X en `rdata`, A10; punteros cruzados, A7/A7R; 599 errores de dato).

**Pendiente detectado:** el veredicto del humo no cuenta los errores de las SVA. En UVM, los fallos de aserción deben llegar al reporte (`UVM_ERROR`) para que el test falle solo, y los mensajes repetidos deben limitarse.

**Estado de la semana 1:** RTL, aserciones y entorno local (xsim + UVM 1.2) validados en tres simuladores: Icarus, Verilator y xsim.

## 2026-12-16 (noche) — Primera corrida en Vivado xsim 2025.2

**Hecho**
- Hello world de UVM en xsim local: UVM 1.2, factory, config_db y fases funcionando; `UVM_ERROR : 0`.

**Aprendido (compatibilidad xsim 2025.2)**
- `$past()` dentro de una llamada a función o de un `$error` no compila: xsim no infiere el reloj. Se reemplazó en A3–A6 por registros explícitos del valor anterior (equivalentes). Regla del proyecto: `$past` solo directo en la propiedad.
- `void'($urandom(seed))` no está soportado y `void'($value$plusargs(...))` da advertencias: se usan asignaciones normales.
- En Windows, `cmd` parte los argumentos en `=` al llamar a `xsim.bat`: las plusargs van en un archivo con `-f`.
- `cover property` no está soportado en simulación; las covers quedan solo para Xcelium y sus objetivos pasan a los covergroups de UVM.

## 2026-12-16 (tarde) — Aserciones SVA

**Hecho**
- `sva/async_fifo_sva.sv`: 16 aserciones (A1–A12, con A5/A6 sobre ocupación y A11/A12 de latencia del sincronizador) y 6 cover properties, ligadas con `bind`.
- Validadas con Verilator `--assert`: RTL limpio 15/15 PASS sin disparos.
- Scripts para Vivado xsim 2025.2: hello world de UVM y humo con SVA (Windows `.bat` y Linux `.sh`).

**Resultados**
- B5 pasó de 5/15 a 15/15 detectado (A6).
- B8, invisible para el testbench funcional, ahora se detecta 15/15 con A11/A12 (latencia estructural de 2 ciclos).
- B6 no tiene aserción: es error de dato y le toca al scoreboard.

**Aprendido**
- A8R encontró un bug del testbench, no del RTL: el reset arrancaba en 0 sin flanco y el reset asíncrono nunca se disparaba. Corregido con un flanco real.
- Con ese arreglo, B7 deja de aparecer en el humo: necesita un reset a mitad de operación (T10).
- Verilator 5.020 no soporta `##` en secuencias; las cover properties quedan para xsim y Xcelium.
- Un comentario que empieza con la palabra "Verilator" se interpreta como directiva.

**Siguiente**
- Correr `hello.bat` y `smoke_sva.bat` en xsim local.
- Interfaces y agente de escritura UVM.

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
