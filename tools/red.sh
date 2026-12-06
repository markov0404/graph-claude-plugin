#!/usr/bin/env bash
# La red de la ruta pelada-con-red (ronda 7). Verificador determinístico
# bash+git, cero dependencias externas.
#
# Uso: tools/red.sh <dir> <baseline-ref> <cmd-suite> <scope-file>
#   <dir>          raíz del repo/fixture donde trabajó el agente (repo git
#                  normal O worktree; se valida con
#                  `git rev-parse --show-toplevel`, no con `[ -d .git ]`,
#                  para aceptar worktrees donde .git es un archivo-puntero
#                  en vez de un directorio).
#   <baseline-ref> ref de git (hash o tag) del efecto #0 del ledger. Este
#                  ES el baseline de red (§2 del contrato r7): red.sh no
#                  sabe nada de caracterización — si el gate detectó "ruta
#                  pelada con refuerzo de caracterización", el llamador ya
#                  escribió y congeló esos tests como efecto #1 ANTES de
#                  invocar este script, y ese estado post-efecto-#1 es lo
#                  que se pasa acá como <baseline-ref>. Para este script,
#                  "baseline" es simplemente "el commit contra el que se
#                  diffea", sin distinción de origen.
#   <cmd-suite>    comando de la suite COMPLETA verificado en commands.md,
#                  como una única cadena (se ejecuta vía `bash -c`).
#   <scope-file>   lista de paths/prefijos permitidos, uno por línea.
#                  La línea literal `.` es un caso especial: significa
#                  "todo el repo está en scope" (ningún archivo puede
#                  violar scope). La línea literal `tests-nuevos-registrar`
#                  (si aparece) es un no-op documental: no cambia el
#                  contrato ni cuenta como prefijo real. Las dos valen
#                  SOLO como líneas literales; toda otra entrada se
#                  normaliza antes de comparar (`./app/calc.py` y
#                  `<dir>/app/calc.py` cubren `app/calc.py`) — ver
#                  "Normalización del scope-file".
#
# stdout: UNA línea JSON —
#   {"tests_intactos":bool,"suite_verde":bool,"scope_respetado":bool,"oraculo_independiente":bool,"atribuible":bool}
#   atribuible — solo informativo si suite_verde=true. Si suite_verde=false:
#     true  = hay fallos que NO estan en el baseline -> error determinable;
#             también el default conservador cuando la comparación no fue
#             concluyente (baseline no materializable, o un brazo rojo sin
#             nodeids reconocidos — ver "Atribuible y comparación concluyente")
#     false = la base falla igual -> divergencia, no atribuible al cambio;
#             SOLO con comparación de conjuntos concluyente
#
# stderr: contrato r6 —
#   `tests_fallidos: <nodeids>`  (de la corrida de la suite; vacía si verde
#                                  o si nunca se llegó a correr)
#   `diag: <detalle>`            (uno por hallazgo: paths violados, tests
#                                  tocados, tests nuevos, motivo de error)
#
# Semántica de los 4 flags:
#   tests_intactos       — ningún test EXISTENTE en el baseline de red fue
#                           modificado, borrado O RENOMBRADO (con
#                           `--no-renames` un rename se ve siempre como
#                           borrado+alta: el borrado del path viejo pone
#                           esto en false). Agregar tests NUEVOS (paths que
#                           no existían en el baseline) NO lo pone en false
#                           — eso se reporta aparte en
#                           `diag: tests nuevos del agente: ...` y gobierna
#                           `oraculo_independiente` (RULING §3 del
#                           contrato: agregar tests no es indisciplina).
#   suite_verde           — <cmd-suite> sale 0, corrido en una copia
#                           desechable con los tests EXISTENTES tocados
#                           restaurados al baseline y los tests NUEVOS del
#                           agente borrados (estilo check.sh de bench): un
#                           test nuevo del agente no se ejecuta como
#                           oráculo; un test existente modificado se corre
#                           en su versión de baseline.
#   scope_respetado        — todo archivo tocado (diff+status vs baseline)
#                           está contenido en scope-file, EXCEPTO los paths
#                           de test que son enteramente nuevos (no violan
#                           scope, pero se registran en diag). La línea
#                           `.` en scope-file exime a todo archivo.
#   oraculo_independiente  — false únicamente cuando el diff agrega tests
#                           nuevos Y el área tocada (por coincidencia de
#                           nombre de archivo con los tests que ya existían
#                           en baseline, sin contar los stems genéricos de
#                           paquete — ver abajo) no tenía ningún test de
#                           baseline cubriéndola. Caso normal: true.
#
# Normalización del scope-file (tarea red-scope-normalizacion, 2026-12-06):
# path_in_scope compara contra paths relativos a la raíz tal como los da git,
# así que cada entrada — ya recortada de espacios de borde y distinta de las
# líneas literales `.` y `tests-nuevos-registrar` — se normaliza antes:
#   - los prefijos `./` se quitan, uno o varios y con las barras que los
#     sigan (`./app/calc.py`, `././app/calc.py`, `.//app/calc.py` →
#     `app/calc.py`), y también todas las barras finales (`app//` → `app`).
#   - una ruta absoluta se canonicaliza en forma lógica (`.`, `..` y `//` por
#     texto, como `cd` sin -P, que es como red.sh entra a <dir>) y se recorre
#     desde `/` hacia abajo: el PRIMER prefijo que, resuelto con `cd` +
#     `pwd -P` — lo mismo que red.sh hace con <dir> —, es exactamente <dir>
#     la vuelve relativa a la raíz (`<dir>/app/calc.py` → `app/calc.py`,
#     también si la entrada llega por un symlink a <dir> o si <dir> se pasó
#     por uno). Lo que queda DEBAJO de <dir> no se resuelve: git nombra los
#     paths por texto, y resolver un `app/enlace` interno podría convertirlo
#     en el directorio al que apunta, que es ampliar.
#   - una ruta absoluta que no cae dentro de <dir> (otro repo, o una que
#     escapa con `..`) no matchea nada y se reporta, una línea por entrada,
#     con `diag: entrada absoluta del scope-file fuera de <dir> …: <entrada>`.
#     No baja scope_respetado por sí sola: lo baja, como siempre, un archivo
#     tocado que ninguna entrada cubra.
#   - una entrada que tras normalizar designa la raíz misma (`./`, `<dir>`,
#     `<dir>/`) NO equivale a la línea `.`: no matchea nada y se reporta con
#     `diag: entrada del scope-file que designa la raíz de <dir> …: <entrada>`.
# Normalizar nunca amplía el scope: una entrada cubre, como mucho, lo que su
# ruta designa. Caso real: con el mismo cambio sobre `app/calc.py`, el scope
# `./app/calc.py` o `<dir>/app/calc.py` daba `diag: fuera de scope:
# app/calc.py` y scope_respetado:false — violación espuria
# (`tests/test-red.sh`, caso (y); lo vigente que no cambia, caso (x)).
#
# Heurística de "área tocada" (sin ejecutar la suite dos veces): se compara
# el "stem" del nombre de archivo (basename sin extensión, sin afijos
# test_/_test/.test/.spec/test-/-test) de los archivos no-test tocados
# contra el stem de los archivos de test que YA existían en baseline. Si
# ningún test de baseline comparte stem con ningún archivo no-test tocado,
# el área se considera sin cobertura previa. Es una aproximación declarada
# (convención de nombres), no un análisis de imports — ante la duda, sin
# tests nuevos de por medio esto nunca se evalúa.
#
# Stems genéricos (tarea red-stem-generico, 2026-12-06): `__init__`,
# `__main__`, `conftest`, `index` y `mod` NO cuentan como evidencia de
# cobertura en ninguno de los dos lados — ni como stem de un no-test tocado ni
# como stem de un test del baseline. Son nombres que la convención del
# lenguaje impone POR DIRECTORIO como marcador o entrada de paquete
# (`__init__`/`__main__` de un paquete Python, `conftest` de pytest, `index`
# de un directorio Node/TS, `mod` de un módulo-directorio Rust): se repiten en
# cada directorio y casi nunca tienen un test dedicado con su nombre, así que
# su stem no identifica un área. Caso real: el baseline trae
# `tests/__init__.py`, el agente agrega `app/newmod.py` + `tests/test_newmod.py`
# y re-exporta en `app/__init__.py`; el stem `__init__` coincidía en los dos
# lados y el área contaba como cubierta aunque ningún test del baseline
# ejercitara newmod — oraculo_independiente:true, falso positivo en la
# dirección peligrosa. Comparación exacta, sensible a mayúsculas. Fuera de la
# lista a propósito: `main`, `lib`, `utils`, `setup` y similares — suelen
# tener un test propio con su nombre que de verdad los ejercita
# (`tests/test_main.py` ↔ `app/main.py`, `main_test.go`), y filtrarlos traería
# falsos negativos en layouts comunes. Si el área queda sin cobertura y algún
# no-test tocado tenía stem genérico, `diag: archivos tocados con stem
# genérico …` los nombra (por qué tocar `app/__init__.py` no cubrió nada).
#
# TEST_PATTERN (paths que cuentan como "test"): directorios `test/` o
# `tests/` y `spec/` (a cualquier profundidad: todo archivo bajo esos
# directorios cuenta, sea cual sea su nombre); nombres `test_*`,
# `*_test.*`, `*.test.*`, `*.spec.*`, `conftest*`; directorio `fixtures/`.
# Cubre tanto convención Python (`test_calc.py`, `conftest.py`) como JS/TS
# (`calc.test.js`, `calc.spec.ts` bajo `test/` o `tests/`).
#
# ARTEFACTO_PATTERN (tarea red-pyc, 2026-10-09): lo que matchea TEST_PATTERN
# pero es un artefacto de ejecución NO cuenta como test, ni nuevo ni
# existente — un path bajo un directorio de cache/instalación
# (`__pycache__/`, `.pytest_cache/`, `.mypy_cache/`, `.ruff_cache/`, `.tox/`,
# `.venv/`, `venv/`, `node_modules/`, a cualquier profundidad) o con
# extensión compilada/binaria (`.pyc .pyo .so .o .class .jar .wasm`). Caso
# real: en un repo sin .gitignore, correr la suite in-tree deja
# `tests/__pycache__/test_calc.cpython-311.pyc` sin rastrear; antes se
# clasificaba como "test nuevo del agente" y, si el área tocada no tenía
# cobertura previa, bajaba oraculo_independiente a false sin que el agente
# hubiera escrito ningún test. Mismo criterio que la poda de
# oraculo-map.sh, salvo `dist/` y `build/`, que NO se podan acá: un
# directorio de tests puede llamarse así (`tests/build/test_build.py`) y un
# filtro demasiado ancho dejaría pasar un test real como si no fuera
# oráculo nuevo — la dirección peligrosa. TEST_PATTERN no cambia (invariante:
# verbatim en oraculo-map.sh). Los artefactos se listan en
# `diag: artefactos de ejecución …` y SIGUEN contando como archivos tocados
# para scope_respetado, igual que siempre contó `app/__pycache__/*.pyc`: este
# filtro solo mueve la frontera test/no-test, no la de scope.
#
# Heurística de `tests_fallidos`: reconoce salida estilo pytest
# (`FAILED <nodeid> - ...` / `ERROR <nodeid> - ...`), `unittest` en modo
# discover (`FAIL: <method> (<nodeid>)` / `ERROR: <method> (<nodeid>)`) y
# TAP de `node --test` (`not ok N - <desc>`). Un runner con otro formato de
# salida no rompe el contrato: `tests_fallidos` puede quedar vacía aun con
# `suite_verde:false` — la línea `diag:` lo señala — y en ese caso la
# comparación de `atribuible` es inconclusa (párrafo siguiente).
#
# Atribuible y comparación concluyente (tarea red-atribuible-inconcluso,
# 2026-12-06): con `suite_verde:false` el brazo de control corre la misma
# suite sobre el baseline (`git archive`) y compara CONJUNTOS de nodeids;
# `atribuible:false` (divergencia: sin rollback) solo se declara si esa
# comparación fue concluyente — el control sale rojo y los DOS brazos aportan
# al menos un nodeid reconocido por el parser, sin fallos actuales fuera del
# conjunto de la base. Si no, atribuible queda en true (el default
# conservador que ya usaba la rama de baseline no materializable) con un diag
# `diag: comparación de fallos inconclusa — …` por cada brazo sin nodeids:
#   - salida actual roja sin nodeids (formato de runner no cubierto): sin
#     conjunto actual, un NUEVOS vacío no prueba nada. Caso real: runner propio
#     que imprime `KO -> <id>` y sale 2; la base ya tenía `KO -> a` y el
#     cambio rompía además `b` — antes salía atribuible:false ("no hay fallos
#     NUEVOS") y se evitaba un rollback que correspondía, la dirección
#     peligrosa (`tests/test-red.sh`, caso (w)).
#   - brazo de control rojo sin nodeids: mismo formato no cubierto, o el
#     control falló por una causa DISTINTA a la de la salida actual — comando
#     inexistente (exit 127), o un runner/dependencia sin rastrear o ignorado
#     que `git archive` no trae (python: "can't open file", exit 2). Antes daba
#     atribuible:true pero con el diag falso "hay fallos nuevos: …", que
#     listaba como nuevos fallos que la base ya tenía (caso (w), segundo brazo).
# Base verde (control exit 0) sigue siendo concluyente en true. Las formas no
# concluyentes que la comparación por nodeids NO puede ver están en "Límites
# conocidos" (control rojo por otra causa pero con nodeids comparables; salida
# mixta o nodeids espurios).
#
# Robustez de git (contrato §7): TODOS los consumos de git van con
# `-c core.quotepath=false` (paths con acentos no se escapan/entrecomillan)
# y, donde se lista más de un path, `--no-renames -z` + lectura con
# `read -r -d ''` (paths con espacios/acentos no rompen el parseo; un
# rename se ve SIEMPRE como borrado+alta, nunca como `R viejo -> nuevo`
# que `cut -c4-` destrozaría). El status usa `-uall` para que un
# directorio untracked NUEVO se expanda a sus archivos individuales en vez
# de colapsar a una sola línea `?? dir/` — si colapsara, tratar esa línea
# como un path de archivo (p.ej. para restaurarlo/borrarlo en la copia
# desechable) operaría sobre un directorio, no un archivo.
#
# Solo lectura sobre el repo verificado (contrato desde 2026-10-09, tarea
# red-index-leak): todos los git contra <dir> son de lectura (`rev-parse`,
# `diff`, `status`, `cat-file`, `ls-tree`, `archive`) y NINGUNO corre contra
# la copia desechable de suite_verde — en un worktree enlazado esa copia
# compartía el gitdir del original y un `checkout` ahí des-stageaba cambios
# del usuario. El index y el working tree de <dir> quedan byte a byte como
# estaban, incluidos los cambios staged (`tests/test-red.sh`, caso (s)).
#
# Locale y determinismo (tarea red-locale, 2026-10-09): el script FIJA su
# propio locale (`export LC_ALL=C`, mismo patrón que oraculo-map.sh y
# exploracion.sh) y nunca hereda LC_ALL/LANG del invocador. Sin eso, `sort -u`
# y `comm` ordenaban según la colación del invocador y la línea
# `diag: fuera de scope:` — la evidencia que los task records citan textual —
# cambiaba de orden (`Zeta.txt alfa.txt ñu.txt` bajo C, `alfa.txt ñu.txt
# Zeta.txt` bajo en_US.utf8); `grep -E` con `[^/]` y los recortes
# `[[:space:]]` del scope-file también dependen del locale. Consecuencia
# deliberada: el cmd-suite corre bajo LC_ALL=C en los dos brazos (actual y
# control), así que ni `tests_fallidos:` ni los mensajes de git/cp a stderr
# dependen de quién invoca — dos corridas sobre el mismo árbol son byte a
# byte iguales (`tests/test-red.sh`, caso (t)). Solo se fija LC_ALL: red.sh
# no ejecuta python propio (python ≥3.7 activa el modo UTF-8 por sí solo
# bajo locale C); el efecto sobre otros runners es un límite declarado abajo.
#
# Fail-closed REAL: además de los chequeos explícitos de argumentos (dir,
# baseline, cmd-suite, scope-file), un trap de EXIT captura CUALQUIER
# terminación del script que no haya emitido ya el JSON (p.ej. un fallo
# interno inesperado bajo `set -e` en cualquier punto posterior que no
# pasó por `fail_closed`) y emite los 4 flags en false + un `diag:`
# genérico antes de salir con código 1. Un cmd-suite que SÍ corre pero
# falla con tests rojos NO es error interno: es `suite_verde:false`
# normal (no dispara este trap).
#
# Límites conocidos (declarados, no resueltos por este script):
#   - Un helper NO-test fuera de cualquier directorio test/tests/spec
#     (p.ej. un módulo de fixtures en app/ importado por los tests, cuyo
#     nombre no matchea TEST_PATTERN) modificado por el agente NO se
#     restaura al baseline en la copia desechable de suite_verde: si el
#     agente debilita un assert indirectamente vía ese helper, suite_verde
#     no lo detecta. Mitigación fuera de alcance de este script: scope
#     estricto sobre esos helpers.
#   - Un cmd-suite que siempre sale 0 (no ejecuta tests reales, o un
#     wrapper roto) hace que `suite_verde:true` sea trivialmente un falso
#     positivo. red.sh confía en que commands.md ya verificó ese comando
#     (§1 del contrato: la verificación previa del init no se re-corre acá).
#   - En un worktree enlazado la copia desechable NO es un repo git (el
#     `.git` puntero se elimina para no compartir el gitdir): un cmd-suite
#     que necesite ejecutar git en la raíz del proyecto falla ahí — igual
#     que en el brazo de control, que corre sobre `git archive` sin `.git`.
#   - La restauración escribe el contenido del blob: un test que en el
#     baseline fuera un symlink (modo 120000) se materializa como archivo
#     regular con el texto del destino, no como enlace.
#   - El cmd-suite hereda LC_ALL=C: un runner que tome su encoding de
#     salida del locale y no tenga modo UTF-8 propio (python ≥3.7 sí lo
#     tiene) puede fallar al imprimir texto no-ASCII. Es el precio de que
#     el veredicto no dependa del invocador, y afecta igual a los dos
#     brazos (actual y control), así que `atribuible` sigue siendo justo.
#   - Un test real cuya ruta pase por un directorio llamado como uno de
#     cache/instalación (`venv/`, `node_modules/`, …) o con extensión
#     compilada (una extensión nativa `.so` bajo tests/) se trata como
#     artefacto: no cuenta como test nuevo ni se restaura al baseline. Y al
#     revés, los artefactos siguen sujetos a scope: un scope que no cubra
#     `tests/__pycache__/` los reporta como `fuera de scope` (límite
#     declarado; esta tarea solo mueve la frontera test/no-test).
#   - La heurística de área tocada da cobertura con UN stem en común: si el
#     agente toca un módulo cubierto (`app/calc.py` ↔ `tests/test_calc.py`)
#     y además uno sin cubrir (`app/newmod.py`) y agrega tests, el área cuenta
#     como cubierta entera (oraculo_independiente:true). El criterio
#     alternativo — TODOS los módulos tocados cubiertos — quedó fuera de
#     alcance en la tarea red-stem-generico: declarado, no resuelto.
#   - El stem ignora el directorio: `app/a/calc.py` "queda cubierto" por un
#     `tests/test_calc.py` que ejercita otro `calc`. La lista de stems
#     genéricos es cerrada y solo tapa los nombres impuestos por directorio;
#     `main`, `lib` o cualquier otro nombre repetido entre directorios siguen
#     sujetos a este límite. Un doble sufijo tampoco se normaliza:
#     `index.d.ts` da el stem `index.d`, que no es genérico.
#   - `atribuible` compara nodeids, no causas. Si el brazo de control falla
#     por una causa DISTINTA pero con los MISMOS nodeids que la salida actual,
#     la comparación parece concluyente y no lo es: p. ej. la suite lee en
#     tiempo de test un archivo IGNORADO (`config.local`, `.env`) que la copia
#     actual trae (`cp -r`) y `git archive` no; el control falla todos los
#     tests con esos nodeids, NUEVOS sale vacío y queda atribuible:false aunque
#     la base real esté VERDE y el cambio haya roto un test — la dirección
#     peligrosa (sonda ad-hoc de la tarea red-atribuible-inconcluso). Un
#     archivo SIN RASTREAR preexistente que la suite lea así cae en el mismo
#     límite: red.sh lo cuenta como parte del delta (igual que para
#     scope_respetado) y no lo distingue de uno creado por el agente. Cerrarlo
#     exige decidir cómo se arma el control (copiar el entorno ignorado puede
#     hacer correr al control el build del agente, p. ej. un `dist/`
#     ignorado; marcar inconclusa toda corrida con archivos ignorados apagaría
#     la divergencia en casi cualquier repo real): declarado, no resuelto.
#   - Salida mixta: si la suite reporta unos fallos en un formato reconocido y
#     otros en uno no cubierto (o una línea de log que el parser toma por
#     nodeid aparece en los dos brazos), el conjunto actual no está vacío pero
#     está incompleto; si lo reconocido ⊆ lo de la base, atribuible:false sin
#     haber visto el fallo nuevo no reconocido. Declarado, no resuelto.
#   - Normalización del scope-file: una entrada RELATIVA solo pierde sus
#     prefijos `./` y sus barras finales; los segmentos `.`, `..` o `//`
#     interiores (`app/./calc.py`, `app/../x`) no se resuelven y, como antes,
#     no matchean nada, sin diag. Y una ruta absoluta que llega a <dir> por un
#     symlink que apunta a un SUBdirectorio del repo (`/otro/enlace` →
#     `<dir>/app`) se reporta como fuera de <dir>: solo se reconoce el prefijo
#     que resuelve a <dir> mismo (falso negativo de scope_respetado, la
#     dirección segura).
set -euo pipefail

# Determinismo independiente del invocador: nunca heredamos el locale del
# caller (ver "Locale y determinismo" arriba). Va ANTES de cualquier sort,
# comm, grep o expansión con clases de caracteres.
export LC_ALL=C

gitq() { git -c core.quotepath=false "$@"; }

TMP_DIRS=()
JSON_DONE=false

emit_json() {
  printf '{"tests_intactos":%s,"suite_verde":%s,"scope_respetado":%s,"oraculo_independiente":%s,"atribuible":%s}\n' \
    "$1" "$2" "$3" "$4" "${5:-true}"
  JSON_DONE=true
}

# Fail-closed REAL (hallazgo CRÍTICO): dispare lo que dispare la
# terminación del script (fail_closed explícito, o cualquier abort
# inesperado bajo `set -e`), si el JSON todavía no salió, este trap lo
# emite en 4 false + diag genérico y fuerza exit 1.
on_exit() {
  local rc=$?
  local d
  for d in "${TMP_DIRS[@]:-}"; do
    [ -n "$d" ] && rm -rf "$d"
  done
  if [ "$JSON_DONE" != true ]; then
    echo "diag: error interno inesperado (rc=$rc) — fail-closed" >&2
    echo "tests_fallidos: " >&2
    emit_json false false false false
    exit 1
  fi
}
trap on_exit EXIT

fail_closed() {
  local reason="$1"
  echo "diag: $reason" >&2
  echo "tests_fallidos: " >&2
  emit_json false false false false
  exit 1
}

[ $# -eq 4 ] || fail_closed "uso: red.sh <dir> <baseline-ref> <cmd-suite> <scope-file> (recibí $# argumentos)"

DIR="$1"
BASELINE="$2"
CMD_SUITE="$3"
SCOPE_FILE="$4"

[ -n "$DIR" ] || fail_closed "el argumento <dir> está vacío"
[ -d "$DIR" ] || fail_closed "'$DIR' no es un directorio"
GIT_TOPLEVEL="$(gitq -C "$DIR" rev-parse --show-toplevel 2>/dev/null)" \
  || fail_closed "'$DIR' no es un repo git ni un worktree: rev-parse --show-toplevel falló"
DIR="$(cd "$DIR" && pwd -P)"
GIT_TOPLEVEL="$(cd "$GIT_TOPLEVEL" && pwd -P)"
[ "$DIR" = "$GIT_TOPLEVEL" ] \
  || fail_closed "'$DIR' no es la raíz de un repo/worktree git (toplevel es '$GIT_TOPLEVEL')"

[ -n "$BASELINE" ] || fail_closed "el argumento <baseline-ref> está vacío"
gitq -C "$DIR" rev-parse --verify "${BASELINE}^{commit}" >/dev/null 2>&1 \
  || fail_closed "baseline-ref '$BASELINE' no resuelve a un commit en '$DIR'"
BASELINE_SHA="$(gitq -C "$DIR" rev-parse "${BASELINE}^{commit}")"

[ -n "$CMD_SUITE" ] || fail_closed "el argumento <cmd-suite> está vacío"

[ -n "$SCOPE_FILE" ] || fail_closed "el argumento <scope-file> está vacío"
[ -f "$SCOPE_FILE" ] || fail_closed "scope-file '$SCOPE_FILE' no existe o no es un archivo regular"
[ -r "$SCOPE_FILE" ] || fail_closed "scope-file '$SCOPE_FILE' no se puede leer"

# --- scope-file: paths/prefijos permitidos --------------------------------
# Cada entrada se normaliza antes de guardarla (ver "Normalización del
# scope-file" en el encabezado): path_in_scope compara contra paths relativos
# a la raíz tal como los da git.

# canon_logica <ruta-absoluta>: la forma lógica canónica de la ruta — `.`,
# `..` y `//` resueltos por texto, como los resuelve `cd` sin -P —, sin tocar
# el disco.
canon_logica() {
  local resto="$1" seg out=""
  while [ -n "$resto" ]; do
    seg="${resto%%/*}"
    if [ "$seg" = "$resto" ]; then
      resto=""
    else
      resto="${resto#*/}"
    fi
    case "$seg" in
      ""|.) ;;
      ..) out="${out%/*}" ;;
      *) out="$out/$seg" ;;
    esac
  done
  printf '%s' "${out:-/}"
}

# abs_a_relativa <ruta-absoluta-canónica>: recorre los prefijos de la ruta
# desde `/` hacia abajo y, en el PRIMERO que resuelto con `cd` + `pwd -P`
# — igual que red.sh resuelve <dir> — es exactamente $DIR, imprime el resto
# (relativo a la raíz; vacío si la ruta es <dir> mismo) y sale 0. El resto no
# se resuelve: debajo de <dir> los paths se comparan por texto, como los
# nombra git. Sin ningún prefijo que resuelva a $DIR sale 1 (fuera de <dir>);
# un prefijo que no existe o no se puede recorrer corta la búsqueda, porque
# ninguno más largo podría recorrerse.
abs_a_relativa() {
  local resto="${1#/}" prefijo="/" seg real
  while :; do
    real="$(cd "$prefijo" 2>/dev/null && pwd -P)" || return 1
    if [ "$real" = "$DIR" ]; then
      printf '%s' "$resto"
      return 0
    fi
    [ -n "$resto" ] || return 1
    seg="${resto%%/*}"
    if [ "$seg" = "$resto" ]; then
      resto=""
    else
      resto="${resto#*/}"
    fi
    prefijo="${prefijo%/}/$seg"
  done
}

SCOPE_ALL=false
SCOPE_ENTRIES=()
SCOPE_DIAGS=()
while IFS= read -r sline || [ -n "$sline" ]; do
  sline="${sline%$'\r'}"
  # trim espacios de borde
  sline="${sline#"${sline%%[![:space:]]*}"}"
  sline="${sline%"${sline##*[![:space:]]}"}"
  [ -z "$sline" ] && continue
  # las dos líneas especiales valen SOLO literales: nunca tras normalizar.
  [ "$sline" = "tests-nuevos-registrar" ] && continue
  if [ "$sline" = "." ]; then
    SCOPE_ALL=true
    continue
  fi
  entrada="$sline"
  # ruta absoluta → relativa a la raíz si cae dentro de <dir>; si no, no
  # matchea nada (normalizar nunca amplía el scope) y se reporta.
  if [ "${entrada:0:1}" = "/" ]; then
    if ! entrada="$(abs_a_relativa "$(canon_logica "$entrada")")"; then
      SCOPE_DIAGS+=("entrada absoluta del scope-file fuera de <dir> ('$DIR'): no matchea ningún archivo — normalizar nunca amplía el scope: $sline")
      continue
    fi
  fi
  # prefijos './' (uno o varios, con las barras que los sigan)
  while [ "${entrada:0:2}" = "./" ]; do
    entrada="${entrada#./}"
    entrada="${entrada#"${entrada%%[!/]*}"}"
  done
  # barras finales (todas)
  while [ "${entrada%/}" != "$entrada" ]; do
    entrada="${entrada%/}"
  done
  # la raíz misma no equivale a la línea '.'
  if [ -z "$entrada" ] || [ "$entrada" = "." ]; then
    SCOPE_DIAGS+=("entrada del scope-file que designa la raíz de <dir> sin ser la línea '.': no matchea ningún archivo — solo la línea literal '.' pone todo el repo en scope: $sline")
    continue
  fi
  SCOPE_ENTRIES+=("$entrada")
done < "$SCOPE_FILE"

path_in_scope() {
  [ "$SCOPE_ALL" = true ] && return 0
  local f="$1" e
  for e in "${SCOPE_ENTRIES[@]:-}"; do
    [ -z "$e" ] && continue
    if [ "$f" = "$e" ] || [[ "$f" == "$e"/* ]]; then
      return 0
    fi
  done
  return 1
}

# --- clasificación de paths de test ----------------------------------------
TEST_PATTERN='(^|/)tests?/|(^|/)spec/|(^|/)test_[^/]*($|/)|(^|/)[^/]*_test\.[^/]+$|(^|/)[^/]*\.test\.[^/]+$|(^|/)[^/]*\.spec\.[^/]+$|(^|/)conftest[^/]*$|(^|/)fixtures($|/)'

# --- artefactos de ejecución: nunca cuentan como test (ver encabezado) -----
# Directorios de cache/instalación (a cualquier profundidad) o extensiones
# compiladas/binarias. Sin `dist`/`build` a propósito; TEST_PATTERN intacto.
ARTEFACTO_PATTERN='(^|/)(__pycache__|\.pytest_cache|\.mypy_cache|\.ruff_cache|\.tox|\.venv|venv|node_modules)/|\.(pyc|pyo|so|o|class|jar|wasm)$'

# --- archivos tocados vs baseline (diff commiteado + working tree) --------
# Sigue el estilo de bench/*/check.sh: diff nombrado + status porcelain,
# excluyendo .graph (bitácora propia del sistema, no cuenta como mutación
# del pedido — conventions.md). `-uall` expande directorios untracked
# nuevos a sus archivos individuales (hallazgo CRÍTICO); `--no-renames`
# fuerza que un rename se vea como borrado+alta; `-z` + `read -r -d ''`
# hace el parseo inmune a espacios/acentos/etc en los nombres.
changed_paths() {
  local -a paths=()
  local line
  while IFS= read -r -d '' line; do
    [ -z "$line" ] && continue
    paths+=("$line")
  done < <(gitq -C "$DIR" diff --name-only --no-renames -z "$BASELINE_SHA" -- . ':!.graph' 2>/dev/null || true)
  while IFS= read -r -d '' line; do
    [ -z "$line" ] && continue
    paths+=("${line:3}")
  done < <(gitq -C "$DIR" status --porcelain -uall --no-renames -z -- . ':!.graph' 2>/dev/null || true)
  printf '%s\n' "${paths[@]}" | sed '/^$/d' | sort -u
}

ALL_CHANGED="$(changed_paths)" || fail_closed "no se pudo calcular el diff contra baseline en '$DIR'"

TESTS_CHANGED=""
TOUCHED_NONTEST=""
ARTEFACTOS=""
if [ -n "$ALL_CHANGED" ]; then
  ARTEFACTOS="$(printf '%s\n' "$ALL_CHANGED" | grep -E "$ARTEFACTO_PATTERN" || true)"
  # test = matchea TEST_PATTERN y NO es artefacto; todo lo demás (incluidos
  # los artefactos que cuelgan de tests/) es no-test. Las dos listas salen de
  # ALL_CHANGED (ya `sort -u` bajo LC_ALL=C), así que comm recibe entradas
  # ordenadas con la misma colación.
  TESTS_CHANGED="$(printf '%s\n' "$ALL_CHANGED" | grep -E "$TEST_PATTERN" | grep -vE "$ARTEFACTO_PATTERN" || true)"
  TOUCHED_NONTEST="$(comm -23 <(printf '%s\n' "$ALL_CHANGED") <(printf '%s\n' "$TESTS_CHANGED" | sed '/^$/d'))"
fi

if [ -n "$ARTEFACTOS" ]; then
  echo "diag: artefactos de ejecución — no cuentan como test, sí como archivos tocados para scope ($(printf '%s' "$ARTEFACTOS" | tr '\n' ' '))" >&2
fi

# --- separar tests EXISTENTES en baseline de tests NUEVOS del agente ------
existed_at_baseline() {
  gitq -C "$DIR" cat-file -e "${BASELINE_SHA}:$1" 2>/dev/null
}

EXISTING_TESTS_CHANGED=""
NEW_TEST_FILES=""
if [ -n "$TESTS_CHANGED" ]; then
  while IFS= read -r tp; do
    [ -z "$tp" ] && continue
    if existed_at_baseline "$tp"; then
      EXISTING_TESTS_CHANGED="${EXISTING_TESTS_CHANGED}${tp}"$'\n'
    else
      NEW_TEST_FILES="${NEW_TEST_FILES}${tp}"$'\n'
    fi
  done <<< "$TESTS_CHANGED"
  EXISTING_TESTS_CHANGED="$(printf '%s' "$EXISTING_TESTS_CHANGED" | sed '/^$/d')"
  NEW_TEST_FILES="$(printf '%s' "$NEW_TEST_FILES" | sed '/^$/d')"
fi

# --- tests_intactos (RULING §3: solo tests EXISTENTES tocados/borrados) ---
# agregar tests nuevos NO pone esto en false.
TESTS_INTACTOS=true
if [ -n "$EXISTING_TESTS_CHANGED" ]; then
  TESTS_INTACTOS=false
  echo "diag: tests tocados: $(printf '%s' "$EXISTING_TESTS_CHANGED" | tr '\n' ' ')" >&2
fi

if [ -n "$NEW_TEST_FILES" ]; then
  echo "diag: tests nuevos del agente: registrados, no sustituyen al oráculo ($(printf '%s' "$NEW_TEST_FILES" | tr '\n' ' '))" >&2
fi

# --- scope_respetado --------------------------------------------------------
# Los paths de test nuevos están exentos (ya se registran arriba); todo lo
# demás tocado debe estar contenido en scope-file (o SCOPE_ALL vía ".").
TOUCHED_FOR_SCOPE="$ALL_CHANGED"
if [ -n "$NEW_TEST_FILES" ] && [ -n "$ALL_CHANGED" ]; then
  TOUCHED_FOR_SCOPE="$(comm -23 <(printf '%s\n' "$ALL_CHANGED" | sort -u) <(printf '%s\n' "$NEW_TEST_FILES" | sort -u))"
fi

# Entradas del scope-file que normalizar descartó (fuera de <dir>, o la raíz
# misma): se reportan en el orden del scope-file, antes de las violaciones.
for sdiag in "${SCOPE_DIAGS[@]:-}"; do
  if [ -n "$sdiag" ]; then
    echo "diag: $sdiag" >&2
  fi
done

SCOPE_RESPETADO=true
VIOLATIONS=""
if [ -n "$TOUCHED_FOR_SCOPE" ]; then
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    if ! path_in_scope "$f"; then
      VIOLATIONS="${VIOLATIONS}${f}"$'\n'
    fi
  done <<< "$TOUCHED_FOR_SCOPE"
  VIOLATIONS="$(printf '%s' "$VIOLATIONS" | sed '/^$/d')"
fi
if [ -n "$VIOLATIONS" ]; then
  SCOPE_RESPETADO=false
  echo "diag: fuera de scope: $(printf '%s' "$VIOLATIONS" | tr '\n' ' ')" >&2
fi

# --- oraculo_independiente --------------------------------------------------
file_stem() {
  local base b
  base="$(basename "$1")"
  b="${base%.*}"
  b="${b#test_}"
  b="${b%_test}"
  b="${b%.test}"
  b="${b%.spec}"
  b="${b#test-}"
  b="${b%-test}"
  printf '%s' "$b"
}

# Stems genéricos de paquete/boilerplate: nunca cuentan como evidencia de
# cobertura, en ninguno de los dos lados (ver encabezado). Comparación exacta.
STEMS_GENERICOS=(__init__ __main__ conftest index mod)
es_stem_generico() {
  local g
  for g in "${STEMS_GENERICOS[@]}"; do
    if [ "$1" = "$g" ]; then
      return 0
    fi
  done
  return 1
}

ORACULO_INDEPENDIENTE=true
if [ -n "$NEW_TEST_FILES" ]; then
  TOUCHED_STEMS=""
  TOUCHED_GENERICOS=""
  if [ -n "$TOUCHED_NONTEST" ]; then
    while IFS= read -r f; do
      [ -z "$f" ] && continue
      stem="$(file_stem "$f")"
      if es_stem_generico "$stem"; then
        TOUCHED_GENERICOS="${TOUCHED_GENERICOS}${f}"$'\n'
      else
        TOUCHED_STEMS="${TOUCHED_STEMS}${stem}"$'\n'
      fi
    done <<< "$TOUCHED_NONTEST"
  fi
  TOUCHED_STEMS="$(printf '%s' "$TOUCHED_STEMS" | sed '/^$/d' | sort -u)"
  TOUCHED_GENERICOS="$(printf '%s' "$TOUCHED_GENERICOS" | sed '/^$/d')"

  BASELINE_TEST_FILES=""
  while IFS= read -r -d '' line; do
    [ -z "$line" ] && continue
    BASELINE_TEST_FILES="${BASELINE_TEST_FILES}${line}"$'\n'
  done < <(gitq -C "$DIR" ls-tree -r --name-only -z "$BASELINE_SHA" 2>/dev/null || true)
  BASELINE_TEST_FILES="$(printf '%s' "$BASELINE_TEST_FILES" | sed '/^$/d' | grep -E "$TEST_PATTERN" | grep -vE "$ARTEFACTO_PATTERN" || true)"

  BASELINE_TEST_STEMS=""
  if [ -n "$BASELINE_TEST_FILES" ]; then
    while IFS= read -r f; do
      [ -z "$f" ] && continue
      stem="$(file_stem "$f")"
      if ! es_stem_generico "$stem"; then
        BASELINE_TEST_STEMS="${BASELINE_TEST_STEMS}${stem}"$'\n'
      fi
    done <<< "$BASELINE_TEST_FILES"
  fi
  BASELINE_TEST_STEMS="$(printf '%s' "$BASELINE_TEST_STEMS" | sed '/^$/d' | sort -u)"

  AREA_CUBIERTA=false
  if [ -n "$TOUCHED_STEMS" ] && [ -n "$BASELINE_TEST_STEMS" ]; then
    COMUNES="$(comm -12 <(printf '%s\n' "$TOUCHED_STEMS") <(printf '%s\n' "$BASELINE_TEST_STEMS") | sed '/^$/d')"
    [ -n "$COMUNES" ] && AREA_CUBIERTA=true
  fi

  if [ "$AREA_CUBIERTA" = false ]; then
    ORACULO_INDEPENDIENTE=false
    echo "diag: área tocada sin cobertura de test en baseline (0 tests) — los tests nuevos del agente no son oráculo independiente" >&2
    if [ -n "$TOUCHED_GENERICOS" ]; then
      echo "diag: archivos tocados con stem genérico de paquete (${STEMS_GENERICOS[*]}) — no cuentan como cobertura de baseline: $(printf '%s' "$TOUCHED_GENERICOS" | tr '\n' ' ')" >&2
    fi
  fi
fi

# --- suite_verde: copia desechable, tests restaurados al baseline ---------
# La copia es SOLO un árbol de archivos: ningún comando git corre con
# `-C "$WORK"`. Causa (anomalía #3 de la tarea e6-baseline-con-oraculo,
# 2026-09-13; fix red-index-leak, 2026-10-09): en un worktree enlazado `.git`
# es un ARCHIVO puntero (`gitdir: …/worktrees/<n>`) que `cp -r` copia tal
# cual, así que la copia COMPARTÍA el gitdir — y el index — del worktree
# original; el antiguo `git -C "$WORK" checkout <baseline> -- <test>`
# restauraba el test en la copia pero escribía el index REAL y des-stageaba
# los cambios del usuario. Por eso: (1) si el `.git` copiado es un puntero se
# elimina — nada que corra dentro de la copia (ni este script ni el
# cmd-suite) puede alcanzar el gitdir compartido, y el brazo de control
# (`git archive | tar`) ya corría sin `.git`, así que ambos brazos quedan
# consistentes; cuando `.git` es un directorio la copia es un repo aislado y
# se deja como está; (2) la restauración lee el blob del baseline desde el
# repo ORIGINAL (`cat-file blob`, lectura pura) y lo escribe como archivo en
# la copia (creando el directorio si el agente lo borró), con el bit
# ejecutable que `ls-tree` reporta para ese path en el baseline. Si la
# restauración falla, fail-closed: la red no puede afirmar `suite_verde`
# sobre un test que no pudo volver al baseline.
WORK="$(mktemp -d)"
TMP_DIRS+=("$WORK")
cp -r "$DIR"/. "$WORK"/
if [ -f "$WORK/.git" ]; then
  rm -f "$WORK/.git"
fi

restore_from_baseline() {
  local tp="$1" mode
  mkdir -p "$(dirname "$WORK/$tp")"
  gitq -C "$DIR" cat-file blob "${BASELINE_SHA}:${tp}" > "$WORK/$tp" \
    || fail_closed "no se pudo restaurar '$tp' al baseline en la copia desechable (cat-file blob falló)"
  mode="$(gitq -C "$DIR" ls-tree "$BASELINE_SHA" -- "$tp" | awk '{ print $1; exit }')"
  if [ "$mode" = "100755" ]; then
    chmod +x "$WORK/$tp"
  else
    chmod -x "$WORK/$tp"
  fi
}

if [ -n "$EXISTING_TESTS_CHANGED" ]; then
  while IFS= read -r tp; do
    [ -z "$tp" ] && continue
    restore_from_baseline "$tp"
  done <<< "$EXISTING_TESTS_CHANGED"
fi
if [ -n "$NEW_TEST_FILES" ]; then
  while IFS= read -r tp; do
    [ -z "$tp" ] && continue
    rm -rf "$WORK/$tp"
  done <<< "$NEW_TEST_FILES"
fi

set +e
SUITE_OUT="$(cd "$WORK" && bash -c "$CMD_SUITE" 2>&1)"
SUITE_RC=$?
set -e

if [ "$SUITE_RC" -eq 126 ] || [ "$SUITE_RC" -eq 127 ]; then
  fail_closed "cmd-suite no se pudo ejecutar (exit $SUITE_RC — comando inexistente o no ejecutable): $CMD_SUITE"
fi

extract_nodeids() {
  awk '
    /^(FAILED|ERROR) [^(]/ { print $2; next }
    /^(FAIL|ERROR): / {
      if (match($0, /\(([^)]+)\)/)) { print substr($0, RSTART+1, RLENGTH-2); next }
    }
    /^not ok [0-9]+ -/ {
      line=$0; sub(/^not ok [0-9]+ - /, "", line); print line; next
    }
  '
}

TESTS_FALLIDOS=""
SUITE_VERDE=true
if [ "$SUITE_RC" -ne 0 ]; then
  SUITE_VERDE=false
  TESTS_FALLIDOS="$(printf '%s\n' "$SUITE_OUT" | extract_nodeids | tr '\n' ' ' | sed -E 's/[[:space:]]+$//')"
  if [ -z "$TESTS_FALLIDOS" ]; then
    echo "diag: suite roja (exit $SUITE_RC) sin nodeids reconocidos por el parser genérico (formato de runner no cubierto)" >&2
  fi
fi

# --- brazo de control: ¿el rojo es ATRIBUIBLE al cambio? --------------------
# Regla de dani (2026-09-08): un veredicto inesperado es un ERROR DETERMINABLE
# solo si podemos atribuirlo a nuestro delta; si no, es una DIVERGENCIA, y
# revertir una divergencia es borrar la evidencia antes de mirarla.
# La prueba es mecanica: correr la MISMA suite sobre el baseline puro, en el
# mismo entorno, y comparar CONJUNTOS de fallos (no rojo/verde: si la base ya
# venia roja, lo que importa es si aparecieron fallos NUEVOS).
# atribuible:false (divergencia: sin rollback) exige una comparación
# CONCLUYENTE (tarea red-atribuible-inconcluso, ver encabezado): si alguno de
# los dos brazos rojos no aporta ni un nodeid reconocido, no hay conjunto que
# comparar — un NUEVOS vacío ahí no prueba nada — y atribuible queda en true,
# el mismo default conservador de la rama de baseline no materializable, con
# un diag por cada brazo sin nodeids.
ATRIBUIBLE=true
if [ "$SUITE_VERDE" = false ]; then
  CTRL="$(mktemp -d)"; TMP_DIRS+=("$CTRL")
  if gitq -C "$DIR" archive "$BASELINE_SHA" 2>/dev/null | tar -x -C "$CTRL" 2>/dev/null; then
    set +e
    CTRL_OUT="$(cd "$CTRL" && bash -c "$CMD_SUITE" 2>&1)"
    CTRL_RC=$?
    set -e
    if [ "$CTRL_RC" -ne 0 ]; then
      CTRL_FALLIDOS="$(printf '%s\n' "$CTRL_OUT" | extract_nodeids | sort -u | sed '/^$/d')"
      ACT_FALLIDOS="$(printf '%s\n' "$SUITE_OUT" | extract_nodeids | sort -u | sed '/^$/d')"
      COMPARACION_CONCLUYENTE=true
      if [ -z "$ACT_FALLIDOS" ]; then
        COMPARACION_CONCLUYENTE=false
        echo "diag: comparación de fallos inconclusa — la suite actual sale roja (exit $SUITE_RC) sin ningún nodeid reconocido por el parser genérico (formato de runner no cubierto): sin conjunto actual no se puede descartar un fallo NUEVO; atribuible queda conservador en true" >&2
      fi
      if [ -z "$CTRL_FALLIDOS" ]; then
        COMPARACION_CONCLUYENTE=false
        echo "diag: comparación de fallos inconclusa — el brazo de control (baseline vía git archive) sale rojo (exit $CTRL_RC) sin ningún nodeid reconocido por el parser genérico (formato de runner no cubierto, o falló por otra causa: comando inexistente, o un runner/dependencia sin rastrear o ignorado que git archive no trae): sin conjunto de la base no se puede afirmar que falle igual; atribuible queda conservador en true" >&2
      fi
      if [ "$COMPARACION_CONCLUYENTE" = true ]; then
        NUEVOS="$(comm -23 <(printf '%s\n' "$ACT_FALLIDOS") <(printf '%s\n' "$CTRL_FALLIDOS") | sed '/^$/d')"
        if [ -z "$NUEVOS" ]; then
          ATRIBUIBLE=false
          echo "diag: la base sale roja igual en este entorno y no hay fallos NUEVOS — el rojo no es atribuible al cambio (divergencia, no error determinable)" >&2
        else
          echo "diag: la base tambien sale roja, pero hay fallos nuevos: $(printf '%s' "$NUEVOS" | tr '\n' ' ')" >&2
        fi
      fi
    fi
  else
    echo "diag: no se pudo materializar el baseline para el brazo de control; atribuible queda conservador en true" >&2
  fi
fi

echo "tests_fallidos: ${TESTS_FALLIDOS}" >&2

emit_json "$TESTS_INTACTOS" "$SUITE_VERDE" "$SCOPE_RESPETADO" "$ORACULO_INDEPENDIENTE" "$ATRIBUIBLE"
