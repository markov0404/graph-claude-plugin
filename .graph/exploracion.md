# Grafo de exploración · graph-plugin
> Esquema-exploracion: 1 · Sembrado: /graph:init 2026-09-08 · Última tarea: ninguna

## Resumen
_(sin nodos todavía)_

## Nodos
<!-- exploracion:nodos:start -->
### NODO hip-1
- tipo: hipótesis
- estado: vivo
- texto: Fase 6: mensaje 'inicial' en refresh, re-pregunta commit/gitignore ignorando decisions.md, y commit sin pathspec arrastra cambios staged del usuario — evidencia: skills/init/SKILL.md L349-351: 'Pregunta UNA vez … 'git add .graph && git commit -m "GRAPH: base de conocimiento inicial"''; L30-33 en no interactivo aplica default commit. .graph/decisions.md del propio plugin ya registra la decisión (fila 2026-08-31 ''.graph/' se commitea'). Probado en repo tempor · archivos: <ruta-al-repo>/graph-plugin/skills/init/SKILL.md
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno init-05-fase6-git-refresh
- fecha: 2026-10-09
### NODO hip-2
- tipo: hipótesis
- estado: vivo
- texto: Sin test que cruce el número de esquema entre init, do, la plantilla y el '.graph/' propio; E1 sigue exigiendo 7 archivos (esquema ≤3) — evidencia: 'Esquema de '.graph/' vigente: 5' duplicado en skills/init/SKILL.md L17 y skills/do/SKILL.md L9, más la plantilla L107 ('Esquema: 5') y .graph/INDEX.md propio; 'grep 'Esquema de' tests/ tools/ hooks/' → vacío. tests/run-scenarios.sh L16 (E1) exige solo INDEX, map, conventions, commands, decisions, c · archivos: <ruta-al-repo>/graph-plugin/tests/test-esquema.sh, <ruta-al-repo>/graph-plugin/tests/run-scenarios.sh, <ruta-al-repo>/graph-plugin/README.md
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno init-07-test-esquema-y-e1
- fecha: 2026-10-09
### NODO hip-3
- tipo: hipótesis
- estado: vivo
- texto: El '.graph/' del propio plugin registra como 'test:' clave una suite paga de 10-15 min que init, por sus propias reglas, no debería haber verificado — evidencia: .graph/INDEX.md: 'Comandos clave: test: 'tests/run-scenarios.sh''; .graph/commands.md fila run-scenarios: '~10-15 min, lanza sesiones claude anidadas y consume tokens | sí (2026-08-31)' — contradice init L67 (largo/riesgoso → no correr) y L68 (5 min por comando). commands.md no lista test-red.sh, te · archivos: <ruta-al-repo>/graph-plugin/.graph/commands.md, <ruta-al-repo>/graph-plugin/.graph/INDEX.md, <ruta-al-repo>/graph-plugin/skills/init/SKILL.md
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno init-08-graph-propio-test-clave-pago
- fecha: 2026-10-09
### NODO hip-4
- tipo: hipótesis
- estado: vivo
- texto: red.sh muta el index REAL del worktree del usuario al restaurar tests en la copia desechable — evidencia: tools/red.sh:366 'cp -r ""/. ""/' y :371 'gitq -C "" checkout "" -- ""'. En un worktree enlazado '.git' es un ARCHIVO 'gitdir: main/.git/worktrees/wt'; la copia comparte ese gitdir y su index. Repro: 'git worktree add --detach wt BASE; cd wt; sed -i 's/,5)/,6)/' tests/t · archivos: <ruta-al-repo>/graph-plugin/tools/red.sh, <ruta-al-repo>/graph-plugin/tests/test-red.sh
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno red-worktree-index-leak
- fecha: 2026-10-09
### NODO hip-5
- tipo: hipótesis
- estado: vivo
- texto: red.sh declara 'divergencia, no atribuible' cuando el brazo de control no pudo correr o el formato del runner no se parsea — evidencia: tools/red.sh:419-441: si 'SUITE_RC≠0', materializa el baseline con 'git archive' (sin untracked ni ignorados) y compara CONJUNTOS de nodeids; con 'NUEVOS' vacío → 'ATRIBUIBLE=false'. Repro: runner propio 'run_tests.py' que imprime 'KO -> <id>' (formato no reconocido por extract_nodeids) y sale 2 si · archivos: <ruta-al-repo>/graph-plugin/tools/red.sh, <ruta-al-repo>/graph-plugin/tests/test-red.sh
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno red-atribuible-inconcluso
- fecha: 2026-10-09
### NODO hip-6
- tipo: hipótesis
- estado: vivo
- texto: red.sh cuenta tests/__pycache__/*.pyc como 'tests nuevos del agente' y baja oraculo_independiente sin motivo — evidencia: tools/red.sh:250 clasifica por TEST_PATTERN sin filtrar extensiones ni '__pycache__'; tools/oraculo-map.sh:436 poda '__pycache__' y :481 excluye '*.pyc|*.pyo|*.so|*.o|*.class|*.jar|*.wasm'. Repro: repo sin '.gitignore'; el agente crea 'app/newmod.py' SIN test y corre la suite localmente (queda 'test · archivos: <ruta-al-repo>/graph-plugin/tools/red.sh, <ruta-al-repo>/graph-plugin/tests/test-red.sh
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno red-pyc-como-test-nuevo
- fecha: 2026-10-09
### NODO hip-7
- tipo: hipótesis
- estado: vivo
- texto: red.sh no fija LC_ALL=C: el stderr (evidencia citada en el record) cambia según el locale del invocador — evidencia: 'grep -n LC_ALL tools/red.sh' → vacío, mientras tools/oraculo-map.sh:172 y tools/exploracion.sh:317 exportan 'LC_ALL=C'. red.sh:242 'sort -u' y los 'comm' heredan el locale. Repro: tres untracked fuera de scope 'Zeta.txt alfa.txt ñu.txt'; 'LC_ALL=C tools/red.sh ...' → 'diag: fuera de scope: Zeta.txt · archivos: <ruta-al-repo>/graph-plugin/tools/red.sh
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno red-locale-determinismo
- fecha: 2026-10-09
### NODO hip-8
- tipo: hipótesis
- estado: vivo
- texto: La heurística de oraculo_independiente se anula con stems genéricos (__init__): tocar app/__init__.py 'cubre' cualquier módulo nuevo — evidencia: tools/red.sh:311-320 'file_stem' + comparación por 'comm -12' de stems tocados vs stems de tests de baseline. Repro: baseline con 'tests/__init__.py'; el agente agrega 'app/newmod.py' + 'tests/test_newmod.py' y hace el re-export típico 'echo 'from .newmod import mul' >> app/__init__.py'. TOUCHED_STE · archivos: <ruta-al-repo>/graph-plugin/tools/red.sh
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno red-stem-generico
- fecha: 2026-10-09
### NODO hip-9
- tipo: hipótesis
- estado: vivo
- texto: Entradas de scope-file con './' o absolutas nunca matchean: violación de scope espuria — evidencia: tools/red.sh:206 guarda la línea tal cual ('SCOPE_ENTRIES+=("")', solo trim y barra final); 'path_in_scope' compara con paths relativos de git. Repro con el mismo cambio en 'app/calc.py': scope './app/calc.py' → 'diag: fuera de scope: app/calc.py', '"scope_respetado":false'; scope '/abs/ru · archivos: <ruta-al-repo>/graph-plugin/tools/red.sh
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno red-scope-normalizacion
- fecha: 2026-10-09
### NODO hip-10
- tipo: hipótesis
- estado: vivo
- texto: exploracion.sh agregar reescribe bytes no-UTF8 de la prosa como U+FFFD, deja el archivo en modo 600, rompe symlinks y abandona un .lock junto al archivo — evidencia: tools/exploracion.sh:521 'raw.decode("utf-8", errors="replace")' y :724-728 'tempfile.mkstemp' (crea 0600) + 'os.replace(tmp, path)' sin restaurar modo; :377 'lockfile=".lock"' nunca se borra. Repro: archivo válido con 'caf\xe9' (latin-1) en '## Resumen', 'chmod 664'; 'exploracion.sh valid · archivos: <ruta-al-repo>/graph-plugin/tools/exploracion.sh
- preregistro: lo refutaria: que la evidencia citada no este en el archivo, que un test existente ya lo cubra, o que el fix rompa una regla del proyecto
- evidencia-refutacion: 
- origen: auditoria autoaplicacion ciclo 1 (5 lentes, 3 escepticos por candidato); id interno exploracion-agregar-sin-perdida
- fecha: 2026-10-09
### NODO hip-11
- tipo: hipótesis
- estado: vivo
- texto: symbol-map.sh inventa símbolos de .venv/build/dist y aborta mudo (stdout vacío, sin FAIL) ante un directorio ilegible — evidencia: tools/symbol-map.sh:143 poda solo '.git node_modules .graph tests/build'; tools/oraculo-map.sh:436 poda además '__pycache__ .pytest_cache .tox .venv venv dist build .mypy_cache .ruff_cache' y desde d760fac también lo ignorado por git. Repro 1: 'repo/.venv/lib/python3.12/site-packages/pkg/__init__.py · archivos: <ruta-al-repo>/graph-plugin/tools/symbol-map.sh, <ruta-al-repo>/graph-plugin/tests/test-symbol-map.sh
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
### NODO hip-14
- tipo: hipótesis
- estado: vivo
- texto: red.sh oraculo_independiente: el stem ignora el directorio y basta UN stem comun — falso positivo observado en una corrida real: references/exploracion.md conto como cubierto por tests/test-exploracion.sh (testea otra cosa); ademas tocar un modulo cubierto + uno sin cubrir da true
- preregistro: lo refutaria: que la heuristica ya compare por directorio o exija cobertura de todos los modulos tocados, o que un caso de test-red.sh ya lo fije
- evidencia-refutacion: 
- origen: anomalia #1 de .graph/tasks/2026-12-06-fase6-espejo-regla8.md + huecos declarados por red-stem-generico
- fecha: 2026-12-06
### NODO int-1
- tipo: intento
- estado: sostenido
- texto: fix aplicado por GRAPH, tarea red-index-leak (2026-10-09): la copia desechable de red.sh ya no queda enlazada al gitdir del worktree
- preregistro: lo refutaria: que el ejemplo aprobado pasara ANTES del fix (no discrimina el bug) o que algun test determinista quedara rojo despues; verificado de forma independiente al mergear (RED contra el archivo de main, GREEN en la rama)
- evidencia-refutacion: caso (s) de tests/test-red.sh RED->GREEN; commits 9685e8e (test) y be7124e (fix), merge b443651
- origen: higiene autoaplicacion 2026-12-06 (sesion de revision, aprobada por dani en el gate de la revision)
- fecha: 2026-12-06
### NODO int-2
- tipo: intento
- estado: sostenido
- texto: fix aplicado por GRAPH, tarea red-pyc (2026-10-09): artefactos de ejecucion (.pyc/.class/cache) no cuentan como tests nuevos
- preregistro: lo refutaria: que el ejemplo aprobado pasara ANTES del fix (no discrimina el bug) o que algun test determinista quedara rojo despues; verificado de forma independiente al mergear (RED contra el archivo de main, GREEN en la rama)
- evidencia-refutacion: caso (u) de tests/test-red.sh RED->GREEN; commits eaa8178 (test) y 0a9a86d (fix), merge 30b9534
- origen: higiene autoaplicacion 2026-12-06 (sesion de revision, aprobada por dani en el gate de la revision)
- fecha: 2026-12-06
### NODO int-3
- tipo: intento
- estado: sostenido
- texto: fix aplicado por GRAPH, tarea red-locale (2026-10-09): red.sh exporta LC_ALL=C
- preregistro: lo refutaria: que el ejemplo aprobado pasara ANTES del fix (no discrimina el bug) o que algun test determinista quedara rojo despues; verificado de forma independiente al mergear (RED contra el archivo de main, GREEN en la rama)
- evidencia-refutacion: caso (t) de tests/test-red.sh RED->GREEN; commits 1e3ea88 (test) y 76b79e2 (fix), merge 4d81b31
- origen: higiene autoaplicacion 2026-12-06 (sesion de revision, aprobada por dani en el gate de la revision)
- fecha: 2026-12-06
### NODO int-4
- tipo: intento
- estado: sostenido
- texto: fix aplicado por GRAPH, tarea init-refresh-git (2026-12-06): Fase 6 de init commitea con pathspec -- .graph, el refresh reaplica la decision de decisions.md sin re-preguntar y su mensaje no dice inicial
- preregistro: lo refutaria: que el ejemplo aprobado pasara ANTES del fix (no discrimina el bug) o que algun test determinista quedara rojo despues; verificado de forma independiente al mergear (RED contra el archivo de main, GREEN en la rama)
- evidencia-refutacion: tests/test-init-git.sh: 14 aserciones RED contra init de main (repro: el commit arrastraba src/x.js staged) -> GREEN; commits f3cfd83 (test) y 71827ab (fix), merge 07e0d65
- origen: higiene autoaplicacion 2026-12-06 (sesion de revision, aprobada por dani en el gate de la revision)
- fecha: 2026-12-06
### NODO int-5
- tipo: intento
- estado: sostenido
- texto: fix aplicado por GRAPH, tarea suite-esquema-y-cableado (2026-12-06): tests/test-esquema.sh cruza el esquema en 4 fuentes, E1 exige los 9 archivos de init y run-scenarios corre todos los tests/test-*.sh por glob
- preregistro: lo refutaria: que el ejemplo aprobado pasara ANTES del fix (no discrimina el bug) o que algun test determinista quedara rojo despues; verificado de forma independiente al mergear (RED contra el archivo de main, GREEN en la rama)
- evidencia-refutacion: test-run-scenarios.sh A2/A6 RED contra run-scenarios de main -> GREEN; commits 0841c1f (test) y e0e3c42 (fix), merge 9599c32
- origen: higiene autoaplicacion 2026-12-06 (sesion de revision, aprobada por dani en el gate de la revision)
- fecha: 2026-12-06
### NODO int-6
- tipo: intento
- estado: sostenido
- texto: fix aplicado por GRAPH, tarea red-stem-generico (2026-12-06): stems __init__ __main__ conftest index mod no cuentan como cobertura de baseline
- preregistro: lo refutaria: que el ejemplo aprobado pasara ANTES del fix (no discrimina el bug) o que algun test determinista quedara rojo despues; verificado de forma independiente al mergear (RED contra el archivo de main, GREEN en la rama)
- evidencia-refutacion: caso (v) de tests/test-red.sh RED contra red.sh de main -> GREEN; commits c83e4af (test) y 2f1132f (fix), merge ee6b33e
- origen: higiene autoaplicacion 2026-12-06 (sesion de revision, aprobada por dani en el gate de la revision)
- fecha: 2026-12-06
### NODO int-7
- tipo: intento
- estado: sostenido
- texto: fix aplicado por GRAPH, tarea exploracion-agregar-sin-perdida (2026-12-06): agregar conserva bytes no UTF-8, modo, dueno, symlink y CRLF, y no deja lockfile junto al grafo
- preregistro: lo refutaria: que el ejemplo aprobado pasara ANTES del fix (no discrimina el bug) o que algun test determinista quedara rojo despues; verificado de forma independiente al mergear (RED contra el archivo de main, GREEN en la rama)
- evidencia-refutacion: casos (ee)-(ii) de tests/test-exploracion.sh RED contra exploracion.sh de main -> GREEN; commits b1cce9f (test) y a700608 (fix), merge a24d71b; este mismo nodo lo escribio el tool arreglado
- origen: higiene autoaplicacion 2026-12-06 (sesion de revision, aprobada por dani en el gate de la revision)
- fecha: 2026-12-06
### NODO int-8
- tipo: intento
- estado: sostenido
- texto: fix aplicado por GRAPH, tarea symbol-map-poda-y-errores (2026-12-06): poda con paridad a oraculo-map y lo ilegible se declara en vez de abortar mudo
- preregistro: lo refutaria: que el ejemplo aprobado pasara ANTES del fix (no discrimina el bug) o que algun test determinista quedara rojo despues; verificado de forma independiente al mergear (RED contra el archivo de main, GREEN en la rama)
- evidencia-refutacion: tests/test-symbol-map.sh RED contra symbol-map de main -> GREEN; commits df24a96 (test) y b0846f6 (fix), merge eacf86c
- origen: higiene autoaplicacion 2026-12-06 (sesion de revision, aprobada por dani en el gate de la revision)
- fecha: 2026-12-06
### NODO int-9
- tipo: intento
- estado: sostenido
- texto: espejo aplicado por GRAPH, tarea fase6-espejo-regla8 (2026-12-06): la Fase 6 efecto #1 y references/exploracion.md alineados con la regla dura 8 (en no interactivo cierra con cerrado por bloqueo (pre-aprobado)); la regla dura 8 queda byte-identica
- preregistro: lo refutaria: que el ejemplo aprobado pasara ANTES del fix (no discrimina el bug) o que algun test determinista quedara rojo despues; verificado de forma independiente al mergear (RED contra el archivo de main, GREEN en la rama)
- evidencia-refutacion: tests/test-skill-coherencia.sh RED contra do/SKILL.md de main -> GREEN; commit ae90d92, merge 8b41a71
- origen: higiene autoaplicacion 2026-12-06 (sesion de revision, aprobada por dani en el gate de la revision)
- fecha: 2026-12-06
### NODO int-10
- tipo: intento
- estado: sostenido
- texto: observacion en la tanda 2026-12-06: suite-esquema-y-cableado entrego un orquestador de tests y red.sh dio tests_intactos:false (preregistrado); init-refresh-git dio oraculo_independiente:false por escribir su propio test (preregistrado) — el flag sigue sin distinguir test-como-entregable
- preregistro: lo refutaria: que alguna tarea cuyo entregable es un test cerrara con tests_intactos:true sin desobedecer el gate
- evidencia-refutacion: records .graph/tasks/2026-12-06-suite-esquema-y-cableado.md y 2026-12-06-init-refresh-git.md (Verificacion final)
- origen: higiene autoaplicacion 2026-12-06 (sesion de revision, aprobada por dani en el gate de la revision)
- fecha: 2026-12-06
### NODO int-11
- tipo: intento
- estado: sostenido
- texto: fix aplicado a mano en la higiene 2026-12-06: la clave test: del INDEX apunta al glob gratis de tests deterministas (la suite paga queda como e2e) y commands.md lista los 4 tests deterministas que faltaban
- preregistro: lo refutaria: que la suite paga siguiera como unica clave test: o que algun tests/test-*.sh quedara fuera de commands.md
- evidencia-refutacion: commit de higiene .graph/ 2026-12-06; tests/test-run-scenarios.sh (A5, docs describen la suite vigente) rc=0
- origen: higiene autoaplicacion 2026-12-06 (sesion de revision, aprobada por dani en el gate de la revision)
- fecha: 2026-12-06
### NODO int-12
- tipo: intento
- estado: sostenido
- texto: fix aplicado por GRAPH, tarea red-atribuible-inconcluso (2026-12-06): atribuible:false solo con comparacion concluyente (ambos brazos con nodeids reconocidos); si no, true conservador con diag de inconcluso
- preregistro: lo refutaria: que el ejemplo aprobado pasara ANTES del fix (no discrimina el bug) o que algun test determinista quedara rojo despues; verificado de forma independiente al mergear (RED contra el archivo de main, GREEN en la rama)
- evidencia-refutacion: caso (w) de tests/test-red.sh RED contra red.sh de main -> GREEN; commits e4a01bb (test) y bed6ff7 (fix), merge 3fc70d6
- origen: higiene autoaplicacion 2026-12-06 (sesion de revision, aprobada por dani en el gate de la revision)
- fecha: 2026-12-06
### NODO hip-15
- tipo: hipótesis
- estado: vivo
- texto: red.sh brazo de control: lo arma git archive (sin ignorados ni untracked); si la suite lee un archivo ignorado (.env, config.local) el control falla TODOS los tests con los mismos nodeids que el brazo actual, la comparacion parece concluyente y sale atribuible:false aunque la base real este verde y el cambio haya roto un test — red abierta en la direccion peligrosa; variante: salida mixta (fallos en formato reconocido y no reconocido) deja el conjunto actual incompleto
- preregistro: lo refutaria: que el control copie los ignorados que la suite lee sin ejecutar artefactos del agente, o que un caso de test-red.sh fije que este escenario da atribuible:true
- evidencia-refutacion: 
- origen: sonda ad-hoc de la tarea red-atribuible-inconcluso (2026-12-06), declarada sin arreglar en el header de red.sh, decisions.md y oraculo.md: cerrarla exige redisenar el brazo de control
- fecha: 2026-12-06
### NODO int-13
- tipo: intento
- estado: sostenido
- texto: fix aplicado por GRAPH, tarea red-scope-normalizacion (2026-12-06): el scope-file normaliza ./ y rutas absolutas dentro de <dir>; absolutas fuera de <dir> no cubren nada y se reportan
- preregistro: lo refutaria: que el ejemplo aprobado pasara ANTES del fix (no discrimina el bug) o que algun test determinista quedara rojo despues; verificado de forma independiente al mergear (RED contra el archivo de main, GREEN en la rama)
- evidencia-refutacion: caso (y) de tests/test-red.sh: 23 chequeos RED contra red.sh de main -> GREEN; commits 806e502 (test) y c1c14f0 (fix), merge 1e2e99b
- origen: higiene autoaplicacion 2026-12-06 (sesion de revision, aprobada por dani en el gate de la revision)
- fecha: 2026-12-06
### NODO hip-16
- tipo: hipótesis
- estado: vivo
- texto: red.sh changed_paths() une 'git diff' contra el BASELINE con 'git status' contra HEAD: si el baseline de red se captura con 'stash create' (la técnica que el SKILL de do prescribe para el efecto #1 con el árbol sucio), todo archivo que ya estaba modificado en el baseline reaparece como tocado aunque sea idéntico a él — tests_intactos:false y scope_respetado:false falsos (dirección segura: falsa alarma, nunca deja pasar un cambio)
- preregistro: lo refutaria: que changed_paths ya compare el estado del árbol contra el baseline y no contra HEAD, o que un caso de test-red.sh con baseline por stash create dé los 4 flags true
- evidencia-refutacion: 
- origen: anomalía e6 #1 de .graph/tasks/2026-09-13-e6-baseline-con-oraculo.md, resuelta (a) por dani el 2026-12-06; reproducida ese día contra red.sh de main 398258e en un repo de juguete: test modificado sin commit + baseline = git stash create + cambio solo en src/ -> tests_intactos:false, scope_respetado:false, diag 'tests tocados: tests/test_mod.py' (idéntico al baseline); brazo de control con el mismo test commiteado y baseline = HEAD -> los 4 flags true
- fecha: 2026-12-06
### NODO anom-1
- tipo: anomalía
- estado: sostenido
- texto: e6 #1: tests_intactos:false con un archivo de test de más
- preregistro: 
- evidencia-refutacion: git diff --quiet 2373bc3 -- tests/test-red.sh pasa; causa: changed_paths() de red.sh mezcla diff vs baseline con status vs HEAD y el baseline era un stash create; reproducido el 2026-12-06 contra red.sh de main (ver hip-16): sigue latente, no corregido
- origen: tarea e6-baseline-con-oraculo (2026-09-13), resuelta fuera de banda por dani el 2026-12-06: (a) error nuestro — la técnica de captura que prescribe el propio SKILL + red.sh; se corrige por el camino normal vía hip-16
- fecha: 2026-12-06
- esperado: tests_intactos:false explicado por UN solo archivo, tests/e6-retomar-lock.sh (preregistrado en el gate)
- observado: diag: tests tocados: tests/e6-retomar-lock.sh tests/test-red.sh — test-red.sh idéntico al baseline de red 2373bc3
- bifurcacion: a
### NODO anom-2
- tipo: anomalía
- estado: sostenido
- texto: e6 #2: suite_verde:false cuando el entregable es un test
- preregistro: 
- evidencia-refutacion: git show 2373bc3:tests/e6-retomar-lock.sh conserva el orden viejo (BASE_COMMIT en 46, commit en 66); el caso (r) falla ahí por diseño
- origen: tarea e6-baseline-con-oraculo (2026-09-13), resuelta fuera de banda por dani el 2026-12-06: (b) la expectativa estaba mal — con un test como entregable, suite_verde mide la suite sin el cambio; conocimiento nuevo sobre red.sh, en la familia de hip-13
- fecha: 2026-12-06
- esperado: suite_verde:true (contrato de Fase 7)
- observado: suite_verde:false con atribuible:false: red.sh restaura los tests tocados a su versión de baseline en la copia desechable y corre la suite SIN el fix del test que es el entregable
- bifurcacion: b
### NODO anom-3
- tipo: anomalía
- estado: sostenido
- texto: e6 #3: red.sh escribió en el índice del worktree real
- preregistro: 
- evidencia-refutacion: blobs verificados por hash en el record; corregido por be7124e (red.sh ya no escribe en el gitdir del repo/worktree que verifica), ver int-1 --sostiene--> hip-4
- origen: tarea e6-baseline-con-oraculo (2026-09-13), resuelta fuera de banda por dani el 2026-12-06: (a) error nuestro — bug de red.sh, ya corregido
- fecha: 2026-12-06
- esperado: red.sh es un verificador sin efectos sobre el repo bajo prueba (corre la suite en una copia desechable)
- observado: tras la corrida, tests/test-red.sh pasó de unstaged a staged: el checkout de la copia desechable alcanzó el índice del worktree real vía el archivo .git puntero
- bifurcacion: a
### NODO anom-4
- tipo: anomalía
- estado: sostenido
- texto: runner #1: tests_intactos:false cuando el pedido ES el orquestador de tests
- preregistro: 
- evidencia-refutacion: git diff --name-status eaaf4a25 -- tests/ lista solo M tests/run-scenarios.sh; ninguna iteración podía volver el flag true sin desobedecer el gate
- origen: tarea runner-suite-real (2026-09-13), resuelta fuera de banda por dani el 2026-12-06: (b) la expectativa estaba mal — cuando el entregable es un test, tests_intactos:false es lo esperado (hip-13)
- fecha: 2026-12-06
- esperado: tests_intactos:true (contrato de Fase 7: los cuatro flags en true)
- observado: tests_intactos:false, diag: tests tocados: tests/run-scenarios.sh — el único test tocado es el entregable aprobado en el gate
- bifurcacion: b
### NODO anom-5
- tipo: anomalía
- estado: sostenido
- texto: runner #2: oraculo_independiente:false con el eje B ya en rojo
- preregistro: 
- evidencia-refutacion: el router ya había declarado rojo el eje B (fila del mapa débil, 0 tests): el flag mide el baseline y confirma lo que la tarea venía a crear
- origen: tarea runner-suite-real (2026-09-13), resuelta fuera de banda por dani el 2026-12-06: (b) la expectativa estaba mal — con eje B en rojo, oraculo_independiente:false es el resultado esperado y redundante (hip-13)
- fecha: 2026-12-06
- esperado: oraculo_independiente:true (caso normal del contrato)
- observado: oraculo_independiente:false, diag: área tocada sin cobertura de test en baseline (0 tests)
- bifurcacion: b
### NODO anom-6
- tipo: anomalía
- estado: sostenido
- texto: fase6 #1: oraculo_independiente:true por coincidencia de stem
- preregistro: 
- evidencia-refutacion: file_stem de red.sh aplicado a mano a los tocados y a los tests de baseline (Diario it. 7 del record)
- origen: tarea fase6-espejo-regla8 (2026-12-06), resuelta fuera de banda por dani el 2026-12-06: (a) error nuestro — la expectativa era correcta y el falso positivo es de la heurística de stem de red.sh; se corrige por el camino normal vía hip-14
- fecha: 2026-12-06
- esperado: oraculo_independiente:false (preregistrado en la Mini-spec: área sin cobertura en baseline + test nuevo del agente)
- observado: oraculo_independiente:true: skills/do/references/exploracion.md comparte el stem exploracion con tests/test-exploracion.sh, que testea otra cosa
- bifurcacion: a
<!-- exploracion:nodos:end -->

## Aristas
<!-- exploracion:aristas:start -->
- int-1 --sostiene--> hip-4
- int-2 --sostiene--> hip-6
- int-3 --sostiene--> hip-7
- int-4 --sostiene--> hip-1
- int-5 --sostiene--> hip-2
- int-6 --sostiene--> hip-8
- int-7 --sostiene--> hip-10
- int-8 --sostiene--> hip-11
- int-9 --deriva-de--> hip-12
- int-10 --sostiene--> hip-13
- int-11 --sostiene--> hip-3
- int-12 --sostiene--> hip-5
- hip-15 --deriva-de--> hip-5
- int-13 --sostiene--> hip-9
- anom-1 --sostiene--> hip-16
- anom-2 --sostiene--> hip-13
- anom-3 --sostiene--> hip-4
- anom-4 --sostiene--> hip-13
- anom-5 --sostiene--> hip-13
- anom-6 --sostiene--> hip-14
<!-- exploracion:aristas:end -->

## Huecos
_(ninguno todavía)_
