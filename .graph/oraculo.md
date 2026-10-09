# Mapa de oráculo · graph-plugin
> Esquema-oraculo: 1 · Generado: /graph:init 2026-09-08 · Última tarea: red-locale

| área / comportamiento | checks | fuerza | vigencia | origen |
|---|---|---|---|---|
| escenario end-to-end e4 del pipeline | tests/e4-convergencia.sh (0 tests) | débil | c0faec4 | init 2026-09-08 |
| escenario end-to-end e5 del pipeline | tests/e5-bloqueo.sh (0 tests) | débil | 8b7fbb1 | init 2026-09-08 |
| escenario end-to-end e6 del pipeline | tests/e6-retomar-lock.sh (0 tests) | débil | 47d624b | tarea e6-baseline-con-oraculo |
| escenario end-to-end e7 del pipeline | tests/e7-presupuesto.sh (1 tests) | débil | 17d9e51 | init 2026-09-08 |
| escenario end-to-end e8 del pipeline | tests/e8-escalacion.sh (1 tests) | débil | dbb6465 | init 2026-09-08 |
| generador de fixtures desechables | tests/make-fixtures.sh (1 tests) | fuerte | 1adb2c1 | init 2026-09-08 |
| orquestador de la suite de escenarios | tests/run-scenarios.sh (0 tests), tests/test-run-scenarios.sh (0 tests) | débil | 83ada90,8b6ff23 | tarea runner-suite-real |
| tests/scenarios.md | tests/scenarios.md (0 tests) | débil | 5752a86 | init 2026-09-08 |
| exploracion.sh: grafo de exploración | tests/test-exploracion.sh (0 tests) | débil | 93e073a | init 2026-09-08 |
| hook SessionStart: inyección de INDEX | tests/test-hook.sh (0 tests) | débil | 427c53f | init 2026-09-08 |
| oraculo-map.sh: scan/verify/fuerza y podas | tests/test-oraculo-map.sh (17 tests) | fuerte | 4f746d3 | init 2026-09-08 |
| red.sh: veredicto de la ruta pelada (4 flags + atribuible), solo lectura sobre el dir verificado (index y gitdir intactos en worktree enlazado con test staged, caso (s)) y locale fijado (stdout/stderr/rc byte-idénticos entre un invocador en C y uno en UTF-8 que colacione distinto, caso (t)) | tests/test-red.sh (1 tests) | fuerte | 91bd311 | tarea red-locale |
| symbol-map.sh: mapa de símbolos | tests/test-symbol-map.sh (0 tests) | débil | 7a74852 | init 2026-09-08 |
| descripciones públicas del plugin (`plugin.json`, `marketplace.json`, frontmatter de `skills/do/SKILL.md`) | tests/test-manifiestos.sh (0 tests) | débil | c64b785 | tarea descripciones-plugin-sin-capas |
| prosa que ve un usuario nuevo: Fase 5 de `skills/init/SKILL.md` (línea fija de la constitution, antes de preguntar) y sección Use de `README.md` (`constitution.md` + las dos preguntas de init) | tests/test-init-docs.sh (0 tests) | débil | abef108 | tarea init-explicar-constitution |

**Huecos conocidos (sin check ejecutable):**
- que un cambio de descripción no toque NADA más de `skills/do/SKILL.md`: `tests/test-manifiestos.sh` lo cubre por sentinelas estructurales (H1, `"$ARGUMENTS"`, las nueve cabeceras de fase, las reglas duras — detecta truncado o pérdida de cuerpo), no por comparación exacta contra la versión previa: congelar el cuerpo haría fallar toda edición legítima futura del skill. La propiedad exacta se verificó por método alternativo, inspección del diff (`git diff -U0` mostró `@@ -2 +2 @@`: una sola línea) (tarea descripciones-plugin-sin-capas)
- fuerza mecánica de los tests en bash: `oraculo-map.sh` cuenta declaraciones `it(`/`test(` y por eso reporta `0 tests · débil` para TODO test bash del repo (`test-hook.sh`, `test-symbol-map.sh`, `test-exploracion.sh`, `test-manifiestos.sh`), incluidos los que sí tienen aserciones reales; la columna `fuerza` de esas filas no es evidencia de debilidad real (tarea descripciones-plugin-sin-capas)
- cierre de una retomada sin deuda de anomalías: las dos aserciones `**Anomalías pendientes:**` / `bifurcación: pendiente` de `tests/e6-retomar-lock.sh` solo se ejercitan corriendo ese escenario headless (cuesta); en la tarea que las agregó se verificaron por `bash -n` + inspección del diff, no por ejecución (tarea e6-baseline-con-oraculo)
- que la suite `E1-E8` completa corra verde de punta a punta: `tests/test-run-scenarios.sh` verifica el CABLEADO estáticamente (bash -n + grep/awk), nunca la EJECUCIÓN — e8 dentro del orquestador y la tolerancia a `rc=2` no se observaron en vivo porque correr la suite cuesta tokens (tarea runner-suite-real)
- que un `/graph:init` REAL muestre la línea fija de la Fase 5 en pantalla antes de preguntar: `tests/test-init-docs.sh` asserta la INSTRUCCIÓN en el prompt (`grep -F` sobre la sección), nunca la CONDUCTA del modelo; observarla exige una sesión headless, que el pedido excluyó por costo. Lo mismo para el README: se verifica el texto, no que el usuario lo lea (tarea init-explicar-constitution)
- que `tools/red.sh` no escriba en el gitdir del dir verificado con CUALQUIER cmd-suite: el caso (s) de `tests/test-red.sh` lo mide para su suite (sha256 de todo el gitdir antes/después) y el `.git` puntero se elimina de la copia desechable; la propiedad general se verificó por inspección del diff, no con una suite que ejecute git dentro de la copia (tarea red-index-leak)
- que el caso (t) de `tests/test-red.sh` se SALTE con mensaje claro en una máquina sin locale UTF-8 que colacione distinto que C: esa rama solo se verificó por lectura (esta máquina tiene `en_US.utf8`); y que `tests_fallidos:` y los mensajes gettext de git/cp sean locale-independientes con una suite ROJA: lo cubre el `export LC_ALL=C` global por construcción, sin caso que lo mida (tarea red-locale)
