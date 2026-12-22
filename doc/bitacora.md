# Bitácora del proyecto

Registro de avances del FIFO asíncrono con verificación UVM. La entrada más reciente va primero.

## 2026-12-22 — Corrida en Cadence Xcelium 25.03 (EDA Playground)

**Hecho**
- `sim/xcelium/make_playground.ps1` arma `design.sv` y `testbench.sv` a partir del código del repo; `sim/xcelium/run.bash` corre las 15 combinaciones de test y reloj con 1 semilla. RTL, aserciones y modelo de cobertura sin cambios.

**Resultados**
- Regresión reducida: 15/15 PASS (semilla 1), en 22 s.
- Las 6 cover properties se cumplen. Es la primera vez que corren, porque xsim no las soporta:

| Cover property | Corridas que la cumplen (de 15) |
| --- | --- |
| C1: FIFO se llena y se libera | 12 |
| C2: FIFO deja de estar vacío y se vacía | 14 |
| C3: escritura con un solo lugar libre | 13 |
| C4: vuelta del puntero de escritura | 15 |
| C4: vuelta del puntero de lectura | 14 |
| C5: reset con el FIFO lleno | 3 (solo `mid_reset_test`) |

- C1 y C3 no se cumplen en `random_test` 40000/5000: con la lectura 8 veces más rápida el FIFO no se llena. Coincide con las corridas en que B3 no se detecta.

**Aprendido**
- Xcelium no aplica `-timescale` a los `package`: `fifo_pkg` quedaba en 1ns/1ns y los literales `1ps` se redondeaban a 0. Eso anulaba la espera final de 30 ciclos y la ventana de `cg_reset`, y el test pasaba igual. Se vio por la advertencia `TSNSPK`, no por una falla. El generador ahora pone `` `timescale 1ns/1ps `` al inicio de los dos archivos.
- EDA Playground no tiene IMC, la herramienta que lee la cobertura de Xcelium. La comparación del toggle queda pendiente; la causa del hueco sigue apoyada en `sim/xsim/repro_toggle`.

**Siguiente:** comparar el toggle si hay acceso a IMC.

## 2026-12-21 — Matriz de bugs con 45 corridas y README en inglés

**Resultado (`bug_sweep.bat`, corridas que fallan de 45):** B1 45 · B2 45 · B3 41 · B4 42 · B5 42 · B6 42 · B7 45 · B8 45. Los 8 bugs se detectan. Regresión limpia posterior: **45/45 PASS**, cobertura funcional 100 % y cobertura de código sin cambios.

**Corridas que pasan con el bug puesto**
- B3: `random_test` con 40000/5000 ps (3 semillas) y `smoke_test` semilla 1. En el RTL limpio, esas 4 corridas tienen 0 intentos de escritura con `wfull`, así que el bug no se ejercita.
- B4, B5 y B6: `wr_fill_test` (3 semillas), que no lee.

**Correcciones a entradas anteriores**
- B6 no lo ve solo el scoreboard: el scoreboard lo detecta en las 42 corridas que fallan, pero A10 (`rdata` con X en una lectura aceptada) también se dispara en 11. Leer una posición que nunca se escribió devuelve X.
- B5: A6 lo detecta en las 42 corridas que fallan; el scoreboard, solo en 24.
- La regresión tiene 5 tests, no 6 (entrada del 2026-12-16, noche, 3).

**Hecho**
- README reescrito en inglés, con cobertura de código, matriz nueva y diagrama de arquitectura (`doc/img/architecture.svg`).

**Aprendido**
- xsim guarda el log anterior como `*.backup.log` cuando se repite una corrida. Al buscar errores en `sim\out\xsim_regress` hay que excluir esos archivos.

**Siguiente:** corrida en Cadence Xcelium y comparación del toggle.

## 2026-12-20 — Causa del hueco de toggle en `async_fifo`

**Causa confirmada:** xsim 2025.2 reporta 0 toggles en una red que sale de un puerto de salida y entra a dos o más puertos de entrada, aunque la red cambie de valor. No es un hueco del RTL ni falta una prueba.

| Red (`rtl/async_fifo.sv:41`) | Sale de | Entra a | Toggle reportado |
| --- | --- | --- | --- |
| `wptr` | `u_wptr_full` | `u_sync_w2r.d` y `u_sva` (bind) | 0 |
| `rptr` | `u_rptr_empty` | `u_sync_r2w.d` y `u_sva` | 0 |
| `wq2_rptr` | `u_sync_r2w.q` | `u_wptr_full` y `u_sva` | 0 |
| `rq2_wptr` | `u_sync_w2r.q` | `u_rptr_empty` y `u_sva` | 0 |
| `wbin`, `rbin` | `u_wptr_full`, `u_rptr_empty` | solo `u_sva` | cubierto |
| `waddr`, `wclken` | `u_wptr_full`, lógica local | solo `u_mem` | cubierto |

**Evidencia:** `sim\xsim\repro_toggle\run.bat`, un diseño mínimo sin UVM que cuenta las transiciones reales de cada red y las compara con `xcrg`. Todas las redes cambian 5/5 bits en ambas direcciones.

| Red del reproductor | Cargas | Sin bind | Con bind |
| --- | --- | --- | --- |
| `n_one` | 1 flop | cubierto | cubierto |
| `n_two` | 2 flops | 0 | 0 |
| `n_sync` | `sync_2ff` + 1 flop | 0 | 0 |
| `n_bind` | 1 flop (+ módulo ligado) | cubierto | 0 |
| `n_bind_only` | solo el módulo ligado | cubierto | cubierto |

**Aprendido**
- El factor es el número de cargas de entrada, no `sync_2ff`, `$past` ni las aserciones: el `bind` solo suma una carga. La hipótesis anterior (redes conectadas a `sync_2ff`) era una coincidencia del diseño.
- Las mismas transiciones sí quedan medidas en otros puntos: `wgray_next`/`rgray_next` en el origen y `sr` en `sync_2ff`, todos al 100 %.

**Decisión:** no cambiar el RTL para esquivar la herramienta ni excluir esas redes. El toggle de xsim queda en 90,15 % (366/406) con esta limitación documentada; se compara con Xcelium cuando se haga esa corrida.

## 2026-12-19 — Cobertura de código en la regresión

**Hecho**
- `regress.bat`: `xelab --cc_type sbct --cov_db_name fifo_cc` (statement, branch, condition y toggle) y un segundo `xcrg` que genera el reporte HTML completo de cobertura de código (`cov_code\`), sin filtrar.
- `cc_rtl_summary.ps1`: tabla solo con los módulos de `rtl\`, leída del reporte de `xcrg`. El total del RTL suma conteos cubiertos y totales; no promedia porcentajes.

**Aprendido (xsim 2025.2)**
- Las 45 corridas de `xsim` se acumulan en una sola base de cobertura de código, la que crea `xelab`. El `-cov_db_name` de `xsim` solo afecta a la cobertura funcional.
- xsim no permite limitar la instrumentación al RTL: compilar RTL y testbench en librerías separadas da el mismo reporte (incluye `tb_top`, `fifo_pkg`, interfaces, SVA y `uvm_pkg`). Se eligió filtrar solo el reporte, sin exclusiones.
- El toggle de xsim cuenta solo señales internas de cada módulo, no los puertos.

**Resultado en xsim 2025.2:** regresión **45/45 PASS**, cobertura funcional 100 %.

| Módulo | Statement | Branch | Condition | Toggle |
| --- | --- | --- | --- | --- |
| async_fifo | 100 % (4/4) | 50,00 % (2/4) | 50,00 % (2/4) | 53,49 % (46/86) |
| fifo_mem | 100 % (2/2) | 100 % (2/2) | n/a (0/0) | 100 % (256/256) |
| rptr_empty | 100 % (7/7) | 100 % (2/2) | 100 % (4/4) | 100 % (22/22) |
| sync_2ff | 100 % (5/5) | 100 % (2/2) | 100 % (2/2) | 100 % (20/20) |
| wptr_full | 100 % (7/7) | 100 % (2/2) | 100 % (4/4) | 100 % (22/22) |
| **Total RTL** | **100 % (25/25)** | **83,33 % (10/12)** | **85,71 % (12/14)** | **90,15 % (366/406)** |

**Huecos (sin pruebas ni exclusiones nuevas)**
- `rtl/async_fifo.sv:36-37` (2 branches, 2 conditions): ramas verdaderas de los chequeos de parámetros con `$fatal`. Inalcanzables con parámetros legales; cubrirlas abortaría la simulación.
- `rtl/async_fifo.sv:41` (toggle 0/40): `wptr`, `rptr`, `wq2_rptr` y `rq2_wptr` aparecen sin toggles, pero una simulación de prueba (`random_test`, semilla 1) muestra que todos sus bits cambian en ambas direcciones. Son las únicas redes conectadas a puertos de `sync_2ff`. Hipótesis: problema de medición de xsim. Pendiente de confirmar.

**Siguiente:** investigar el toggle de las redes conectadas a `sync_2ff`.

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

**B5 en xsim:** A6 se dispara en las 5 relaciones de reloj. En 2 de ellas (10:13 y 8:1) el testbench de humo reporta PASS porque los datos llegan bien: sin aserciones, el bug se habría escapado. En 1:8 el error se propaga (lecturas de posiciones vacías con X en `rdata`, A10; punteros cruzados, A7/A7R; 599 lecturas aceptadas con el FIFO vacío, de 600; corregido el 2026-12-21: no eran errores de dato).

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
