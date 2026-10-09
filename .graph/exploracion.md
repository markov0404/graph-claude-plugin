# Grafo de exploración · graph-plugin
> Esquema-exploracion: 1 · Sembrado: /graph:init 2026-09-08 · Última tarea: ninguna

## Resumen
_(sin nodos todavía)_

## Nodos
<!-- exploracion:nodos:start -->
### NODO hip-1
- tipo: hipótesis
- estado: vivo
- texto: Fase 6: mensaje 'inicial' en refresh, re-pregunta commit/gitignore ignorando decisions.md, y commit sin pathspec arrastra cambios staged del usuario — evidencia: skills/init/SKILL.md L349-351: 'Pregunta UNA vez … 'git add .graph && git commit -m "GRAPH: base de conocimiento inicial"''; L30-33 en no interactivo aplica default commit. .graph/decisions.md del propio plugin ya registra la decisión (fila 2026-08-31 ''.graph/' se commitea'). Probado en repo tempor · archivos: /home/dani/GRAPH/graph-plugin/skills/init/SKILL.md
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno init-05-fase6-git-refresh
- fecha: 2026-10-09
### NODO hip-2
- tipo: hipótesis
- estado: vivo
- texto: Sin test que cruce el número de esquema entre init, do, la plantilla y el '.graph/' propio; E1 sigue exigiendo 7 archivos (esquema ≤3) — evidencia: 'Esquema de '.graph/' vigente: 5' duplicado en skills/init/SKILL.md L17 y skills/do/SKILL.md L9, más la plantilla L107 ('Esquema: 5') y .graph/INDEX.md propio; 'grep 'Esquema de' tests/ tools/ hooks/' → vacío. tests/run-scenarios.sh L16 (E1) exige solo INDEX, map, conventions, commands, decisions, c · archivos: /home/dani/GRAPH/graph-plugin/tests/test-esquema.sh, /home/dani/GRAPH/graph-plugin/tests/run-scenarios.sh, /home/dani/GRAPH/graph-plugin/README.md
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno init-07-test-esquema-y-e1
- fecha: 2026-10-09
### NODO hip-3
- tipo: hipótesis
- estado: vivo
- texto: El '.graph/' del propio plugin registra como 'test:' clave una suite paga de 10-15 min que init, por sus propias reglas, no debería haber verificado — evidencia: .graph/INDEX.md: 'Comandos clave: test: 'tests/run-scenarios.sh''; .graph/commands.md fila run-scenarios: '~10-15 min, lanza sesiones claude anidadas y consume tokens | sí (2026-08-31)' — contradice init L67 (largo/riesgoso → no correr) y L68 (5 min por comando). commands.md no lista test-red.sh, te · archivos: /home/dani/GRAPH/graph-plugin/.graph/commands.md, /home/dani/GRAPH/graph-plugin/.graph/INDEX.md, /home/dani/GRAPH/graph-plugin/skills/init/SKILL.md
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno init-08-graph-propio-test-clave-pago
- fecha: 2026-10-09
### NODO hip-4
- tipo: hipótesis
- estado: vivo
- texto: red.sh muta el index REAL del worktree del usuario al restaurar tests en la copia desechable — evidencia: tools/red.sh:366 'cp -r ""/. ""/' y :371 'gitq -C "" checkout "" -- ""'. En un worktree enlazado '.git' es un ARCHIVO 'gitdir: main/.git/worktrees/wt'; la copia comparte ese gitdir y su index. Repro: 'git worktree add --detach wt BASE; cd wt; sed -i 's/,5)/,6)/' tests/t · archivos: /home/dani/GRAPH/graph-plugin/tools/red.sh, /home/dani/GRAPH/graph-plugin/tests/test-red.sh
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno red-worktree-index-leak
- fecha: 2026-10-09
### NODO hip-5
- tipo: hipótesis
- estado: vivo
- texto: red.sh declara 'divergencia, no atribuible' cuando el brazo de control no pudo correr o el formato del runner no se parsea — evidencia: tools/red.sh:419-441: si 'SUITE_RC≠0', materializa el baseline con 'git archive' (sin untracked ni ignorados) y compara CONJUNTOS de nodeids; con 'NUEVOS' vacío → 'ATRIBUIBLE=false'. Repro: runner propio 'run_tests.py' que imprime 'KO -> <id>' (formato no reconocido por extract_nodeids) y sale 2 si · archivos: /home/dani/GRAPH/graph-plugin/tools/red.sh, /home/dani/GRAPH/graph-plugin/tests/test-red.sh
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno red-atribuible-inconcluso
- fecha: 2026-10-09
### NODO hip-6
- tipo: hipótesis
- estado: vivo
- texto: red.sh cuenta tests/__pycache__/*.pyc como 'tests nuevos del agente' y baja oraculo_independiente sin motivo — evidencia: tools/red.sh:250 clasifica por TEST_PATTERN sin filtrar extensiones ni '__pycache__'; tools/oraculo-map.sh:436 poda '__pycache__' y :481 excluye '*.pyc|*.pyo|*.so|*.o|*.class|*.jar|*.wasm'. Repro: repo sin '.gitignore'; el agente crea 'app/newmod.py' SIN test y corre la suite localmente (queda 'test · archivos: /home/dani/GRAPH/graph-plugin/tools/red.sh, /home/dani/GRAPH/graph-plugin/tests/test-red.sh
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno red-pyc-como-test-nuevo
- fecha: 2026-10-09
### NODO hip-7
- tipo: hipótesis
- estado: vivo
- texto: red.sh no fija LC_ALL=C: el stderr (evidencia citada en el record) cambia según el locale del invocador — evidencia: 'grep -n LC_ALL tools/red.sh' → vacío, mientras tools/oraculo-map.sh:172 y tools/exploracion.sh:317 exportan 'LC_ALL=C'. red.sh:242 'sort -u' y los 'comm' heredan el locale. Repro: tres untracked fuera de scope 'Zeta.txt alfa.txt ñu.txt'; 'LC_ALL=C tools/red.sh ...' → 'diag: fuera de scope: Zeta.txt · archivos: /home/dani/GRAPH/graph-plugin/tools/red.sh
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno red-locale-determinismo
- fecha: 2026-10-09
### NODO hip-8
- tipo: hipótesis
- estado: vivo
- texto: La heurística de oraculo_independiente se anula con stems genéricos (__init__): tocar app/__init__.py 'cubre' cualquier módulo nuevo — evidencia: tools/red.sh:311-320 'file_stem' + comparación por 'comm -12' de stems tocados vs stems de tests de baseline. Repro: baseline con 'tests/__init__.py'; el agente agrega 'app/newmod.py' + 'tests/test_newmod.py' y hace el re-export típico 'echo 'from .newmod import mul' >> app/__init__.py'. TOUCHED_STE · archivos: /home/dani/GRAPH/graph-plugin/tools/red.sh
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno red-stem-generico
- fecha: 2026-10-09
### NODO hip-9
- tipo: hipótesis
- estado: vivo
- texto: Entradas de scope-file con './' o absolutas nunca matchean: violación de scope espuria — evidencia: tools/red.sh:206 guarda la línea tal cual ('SCOPE_ENTRIES+=("")', solo trim y barra final); 'path_in_scope' compara con paths relativos de git. Repro con el mismo cambio en 'app/calc.py': scope './app/calc.py' → 'diag: fuera de scope: app/calc.py', '"scope_respetado":false'; scope '/abs/ru · archivos: /home/dani/GRAPH/graph-plugin/tools/red.sh
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno red-scope-normalizacion
- fecha: 2026-10-09
### NODO hip-10
- tipo: hipótesis
- estado: vivo
- texto: exploracion.sh agregar reescribe bytes no-UTF8 de la prosa como U+FFFD, deja el archivo en modo 600, rompe symlinks y abandona un .lock junto al archivo — evidencia: tools/exploracion.sh:521 'raw.decode("utf-8", errors="replace")' y :724-728 'tempfile.mkstemp' (crea 0600) + 'os.replace(tmp, path)' sin restaurar modo; :377 'lockfile=".lock"' nunca se borra. Repro: archivo válido con 'caf\xe9' (latin-1) en '## Resumen', 'chmod 664'; 'exploracion.sh valid · archivos: /home/dani/GRAPH/graph-plugin/tools/exploracion.sh
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno exploracion-agregar-sin-perdida
- fecha: 2026-10-09
### NODO hip-11
- tipo: hipótesis
- estado: vivo
- texto: symbol-map.sh inventa símbolos de .venv/build/dist y aborta mudo (stdout vacío, sin FAIL) ante un directorio ilegible — evidencia: tools/symbol-map.sh:143 poda solo '.git node_modules .graph tests/build'; tools/oraculo-map.sh:436 poda además '__pycache__ .pytest_cache .tox .venv venv dist build .mypy_cache .ruff_cache' y desde d760fac también lo ignorado por git. Repro 1: 'repo/.venv/lib/python3.12/site-packages/pkg/__init__.py · archivos: /home/dani/GRAPH/graph-plugin/tools/symbol-map.sh, /home/dani/GRAPH/graph-plugin/tests/test-symbol-map.sh
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno symbol-map-prune-y-find
- fecha: 2026-10-09
### NODO hip-12
- tipo: hipótesis
- estado: refutado
- texto: Consolidar la contradiccion entre regla dura 8 (SKILL.md:46) y Fase 6 efecto #1 (SKILL.md:393-411 y references/exploracion.md:127) adoptando la politica 'pendiente + continuar' en modo no interactivo
- preregistro: lo sostendria: evidencia de que la Fase 6 es posterior a la regla dura 8, o un ruling explicito que la contradiga
- evidencia-refutacion: REFUTADA por 3 escepticos independientes: invierte el ruling deliberado de r10. El task record .graph/tasks/2026-09-06-exploracion-dirigida-r10.md, Diario iteracion 3 (la ultima) dice textual: 'Regla dura 8 corregida para que conocido = r9 + el registro (el caso ejemplo-que-ya-pasa CONSERVA el bloqueo: ahi la premisa del gate era falsa, seguir seria construir sobre un acuerdo vacio)'. La regla dura 8 es el ruling FINAL; el texto de la Fase 6 es el residuo de la iteracion 2 que no se propago. Ambos entraron en el mismo commit. El fix correcto es el ESPEJO: alinear Fase 6 y exploracion.md con la regla dura 8, no al reves.
- origen: auditoria autoaplicacion ciclo 1, lente skill-coherencia; refutada por 3/3 escepticos
- fecha: 2026-10-09
### NODO hip-13
- tipo: hipótesis
- estado: vivo
- texto: red.sh no distingue 'toque los tests para hacerlos pasar' de 'el entregable ES un test': cuando el pedido pide agregar cobertura, tests_intactos:false es el resultado ESPERADO y la red lo reporta como violacion igual. Misma forma que el problema que atribuible ya resolvio para suite_verde, en otro flag.
- preregistro: lo refutaria: que el gate ya pueda declarar el test como entregable y la red leerlo, o que distinguirlo abra una via para ablandar tests
- evidencia-refutacion: Observado en 3 de las 4 autoaplicaciones de 2026-09-13/14: runner-suite-real, descripciones-plugin-sin-capas e init-explicar-constitution entregaban un test nuevo y las tres cerraron con tests_intactos:false registrado como anomalia pendiente. La corrida de runner-suite-real lo documenta: 'el unico test tocado es run-scenarios.sh, que ES el entregable aprobado; el flag no distingue eso de tocar tests para hacer pasar la suite'. Ademas oraculo_independiente:false es redundante cuando el eje B del router ya marco rojo por falta de cobertura.
- origen: GRAPH aplicandose a si mismo (no lo propuso ningun auditor de los 32 candidatos)
- fecha: 2026-10-09
<!-- exploracion:nodos:end -->

## Aristas
<!-- exploracion:aristas:start -->
<!-- exploracion:aristas:end -->

## Huecos
_(ninguno todavía)_
