#!/usr/bin/env bash
# Test del cableado de tests/run-scenarios.sh y de la documentación que lo describe.
# Determinista y gratis: NUNCA ejecuta run-scenarios.sh, ningún tests/e*.sh ni claude.
# Solo `bash -n` y grep/awk/sed sobre los archivos. Cero dependencias externas.
# Corre TODAS las aserciones y reporta cada FAIL (no corta en la primera): una sola
# corrida muestra qué partes del cableado faltan; sale 1 si alguna falló.
set -euo pipefail
export LC_ALL=C
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RS="$ROOT/tests/run-scenarios.sh"
CMDS="$ROOT/.graph/commands.md"
INDEX="$ROOT/.graph/INDEX.md"
README="$ROOT/README.md"
INIT="$ROOT/skills/init/SKILL.md"
# Línea del bucle que corre los tests deterministas; el patrón del glob va en el grupo 1.
LOOP_RE='^for t in "\$ROOT"/tests/([^ ;]+); do$'
# Invocación de un test determinista POR NOMBRE (fuera de comentarios).
NOMBRE_RE='tests/test-[A-Za-z0-9_.-]+\.sh'

FALLOS=0
fail() { echo "FAIL $1: $2"; FALLOS=$((FALLOS + 1)); }

# Primera línea con ${CC[@]} (la primera sesión claude), línea del bucle por glob y su
# `done`. Vacías si no existen: cada aserción decide qué hacer con eso.
primera_cc() { grep -n -F '${CC[@]}' "$RS" | head -1 | cut -d: -f1 || true; }
linea_bucle() { grep -n -E "$LOOP_RE" "$RS" | head -1 | cut -d: -f1 || true; }
linea_done() { # <línea del bucle>
  [ -n "$1" ] || return 0
  awk -v d="$1" 'NR > d && /^done$/ { print NR; exit }' "$RS"
}

a1() {
  echo "— A1: tests/run-scenarios.sh es sintácticamente válido (sin ejecutarlo)"
  bash -n "$RS" 2>/dev/null || fail A1 "bash -n tests/run-scenarios.sh falló"
}

a2() {
  echo "— A2: los tests deterministas corren por glob (bucle sobre tests/test-*.sh) ANTES del primer \${CC[@]}"
  local cuerpo set_e set_mas_e
  [ -n "$CC_LINE" ] || { fail A2 "run-scenarios.sh no tiene ninguna línea que use \${CC[@]}"; return; }
  [ -n "$LOOP_N" ] \
    || { fail A2 "no hay bucle «for t in \"\$ROOT\"/tests/test-*.sh; do» en run-scenarios.sh: los tests deterministas no se cablean por glob"; return; }
  [ -n "$DONE_N" ] || { fail A2 "el bucle de la línea $LOOP_N no cierra con un «done» propio"; return; }
  [ "$DONE_N" -lt "$CC_LINE" ] \
    || { fail A2 "el bucle de tests (líneas $LOOP_N-$DONE_N) no termina antes de la primera línea con \${CC[@]} (línea $CC_LINE)"; return; }
  cuerpo=$(sed -n "$((LOOP_N + 1)),$((DONE_N - 1))p" "$RS" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' | grep -v '^$' || true)
  [ "$cuerpo" = '"$t"' ] \
    || { fail A2 "el cuerpo del bucle es «$cuerpo», se esperaba solo «\"\$t\"» (cada test se invoca y su fallo aborta la suite)"; return; }
  # Un test que falla debe abortar la suite: set -e activo desde antes del bucle y sin
  # ningún `set +e` hasta su `done`.
  set_e=$(grep -n -x -F 'set -euo pipefail' "$RS" | head -1 | cut -d: -f1 || true)
  [ -n "$set_e" ] && [ "$set_e" -lt "$LOOP_N" ] \
    || { fail A2 "falta «set -euo pipefail» antes del bucle de tests (línea $LOOP_N)"; return; }
  set_mas_e=$(grep -n -F 'set +e' "$RS" | head -1 | cut -d: -f1 || true)
  [ -z "$set_mas_e" ] || [ "$set_mas_e" -gt "$DONE_N" ] \
    || fail A2 "hay un «set +e» en la línea $set_mas_e, antes del fin del bucle de tests (línea $DONE_N): un test rojo no abortaría la suite"
}

a3() {
  echo "— A3: e8-escalacion.sh cableado tras e7 y tolerando rc=2 (INCONCLUSO)"
  local e8line guard e7_n e8_n next
  e8line='set +e; "$ROOT/tests/e8-escalacion.sh"; rc=$?; set -e'
  guard='[ $rc -ne 1 ] || exit 1'
  e7_n=$(grep -n -F '"$ROOT/tests/e7-presupuesto.sh"' "$RS" | head -1 | cut -d: -f1 || true)
  [ -n "$e7_n" ] || { fail A3 "falta la invocación de e7-presupuesto.sh en run-scenarios.sh"; return; }
  e8_n=$(grep -n -x -F "$e8line" "$RS" | head -1 | cut -d: -f1 || true)
  [ -n "$e8_n" ] || { fail A3 "falta la línea literal «$e8line»"; return; }
  [ "$e8_n" -gt "$e7_n" ] \
    || { fail A3 "la línea de e8 (línea $e8_n) no es posterior a la de e7-presupuesto.sh (línea $e7_n)"; return; }
  next=$(sed -n "$((e8_n + 1))p" "$RS")
  [ "$next" = "$guard" ] \
    || fail A3 "la línea siguiente a la de e8 es «$next», se esperaba «$guard» (rc=2 no debe abortar la suite)"
}

a4() {
  echo "— A4: el último echo del archivo anuncia E1-E8"
  local esperado last_echo msg
  esperado='OK: escenarios automatizados (E1-E8)'
  last_echo=$(awk '/^[[:space:]]*echo /{s=$0} END{print s}' "$RS")
  [ -n "$last_echo" ] || { fail A4 "run-scenarios.sh no tiene ninguna línea que empiece con echo"; return; }
  msg=${last_echo#*echo }
  msg=${msg#\"}; msg=${msg%\"}
  msg=${msg#\'}; msg=${msg%\'}
  [ "$msg" = "$esperado" ] || fail A4 "el último echo dice «$msg», se esperaba «$esperado»"
}

a5() {
  echo "— A5: la documentación describe la suite tal cual (sin E1-E3, con E1-E8)"
  local f rel n
  for f in "$CMDS" "$INDEX"; do
    rel="${f#"$ROOT"/}"
    [ -f "$f" ] || { fail A5 "no existe $rel"; continue; }
    n=$(grep -c 'E1-E3' "$f" || true)
    [ "$n" -eq 0 ] || fail A5 "$rel menciona E1-E3 $n vez/veces; la suite ya no termina en E3"
    grep -q 'E1-E8' "$f" || fail A5 "$rel no menciona E1-E8"
  done
}

a6() {
  echo "— A6: ningún tests/test-*.sh queda fuera (el glob los cubre todos, ninguno por nombre, todos ejecutables)"
  local pat esperado cubierto fuera nombrados t
  esperado=$(find "$ROOT/tests" -maxdepth 1 -type f -name 'test-*.sh' | sed 's|.*/||' | sort)
  [ -n "$esperado" ] || { fail A6 "no se halló ningún tests/test-*.sh en $ROOT/tests"; return; }
  nombrados=$(grep -n -E "$NOMBRE_RE" "$RS" | grep -v -E '^[0-9]+:[[:space:]]*#' | tr '\n' ' ' || true)
  [ -z "$nombrados" ] \
    || fail A6 "run-scenarios.sh invoca tests deterministas por nombre (el glob es la única vía: sin dobles corridas ni listas que se desactualizan): $nombrados"
  for t in $esperado; do
    [ -x "$ROOT/tests/$t" ] || fail A6 "tests/$t no es ejecutable: el bucle lo invoca directo («\"\$t\"») y la suite abortaría"
  done
  pat=$(grep -E "$LOOP_RE" "$RS" | head -1 | sed -E "s|$LOOP_RE|\\1|" || true)
  [ -n "$pat" ] || { fail A6 "sin bucle por glob no hay patrón que cubra tests/test-*.sh: quedan fuera $(echo $esperado)"; return; }
  cubierto=$(cd "$ROOT/tests" && shopt -s nullglob && for t in $pat; do if [ -f "$t" ]; then echo "$t"; fi; done | sort || true)
  if [ "$cubierto" != "$esperado" ]; then
    fuera=$(comm -13 <(printf '%s\n' "$cubierto") <(printf '%s\n' "$esperado") | tr '\n' ' ')
    fail A6 "el patrón «$pat» del bucle no cubre exactamente los tests/test-*.sh del directorio — fuera: $fuera"
  fi
}

a7() {
  echo "— A7: make-fixtures.sh corre DESPUÉS del último test determinista (alguno ensucia los fixtures) y ANTES del primer \${CC[@]}"
  local mf_n ultimo nombrado
  mf_n=$(grep -n -x -F '"$ROOT/tests/make-fixtures.sh"' "$RS" | head -1 | cut -d: -f1 || true)
  [ -n "$mf_n" ] || { fail A7 "falta la línea «\"\$ROOT/tests/make-fixtures.sh\"» en run-scenarios.sh"; return; }
  [ -n "$CC_LINE" ] && [ "$mf_n" -lt "$CC_LINE" ] \
    || { fail A7 "make-fixtures.sh (línea $mf_n) no corre antes de la primera línea con \${CC[@]} (línea ${CC_LINE:-ninguna})"; return; }
  # Último test determinista: el `done` del bucle por glob o la última invocación por nombre.
  ultimo=${DONE_N:-0}
  nombrado=$(grep -n -E "$NOMBRE_RE" "$RS" | grep -v -E '^[0-9]+:[[:space:]]*#' | tail -1 | cut -d: -f1 || true)
  [ -z "$nombrado" ] || [ "$nombrado" -le "$ultimo" ] || ultimo=$nombrado
  [ "$ultimo" -gt 0 ] || { fail A7 "run-scenarios.sh no corre ningún test determinista"; return; }
  [ "$mf_n" -gt "$ultimo" ] \
    || fail A7 "make-fixtures.sh (línea $mf_n) corre antes de un test determinista (línea $ultimo): E1-E8 heredarían los fixtures que ese test ensucia"
}

a8() {
  echo "— A8: E1 exige exactamente los archivos de .graph/ que skills/init/SKILL.md genera"
  local generados e1 e2 lista lista_ord
  generados=$(grep -o -E '`\.graph/[A-Za-z0-9_/-]+\.md`' "$INIT" | tr -d '`' | sed 's|^\.graph/||' | sort -u || true)
  [ -n "$generados" ] || { fail A8 "no se pudo derivar de skills/init/SKILL.md ningún archivo \`.graph/<x>.md\`"; return; }
  e1=$(grep -n -F 'echo "— E1:' "$RS" | head -1 | cut -d: -f1 || true)
  e2=$(grep -n -F 'echo "— E2:' "$RS" | head -1 | cut -d: -f1 || true)
  [ -n "$e1" ] && [ -n "$e2" ] || { fail A8 "no se ubican las secciones E1/E2 de run-scenarios.sh"; return; }
  lista=$(sed -n "${e1},${e2}p" "$RS" | sed -n -E 's/^for f in (.*); do$/\1/p' | head -1 || true)
  [ -n "$lista" ] || { fail A8 "la sección E1 no tiene un bucle «for f in …; do» con la lista de archivos exigidos"; return; }
  lista_ord=$(printf '%s\n' $lista | sort -u)
  [ "$lista_ord" = "$generados" ] \
    || fail A8 "E1 exige «$(echo $lista_ord)» pero init genera «$(echo $generados)» — faltan en E1: «$(comm -13 <(printf '%s\n' "$lista_ord") <(printf '%s\n' "$generados") | tr '\n' ' ')», sobran: «$(comm -23 <(printf '%s\n' "$lista_ord") <(printf '%s\n' "$generados") | tr '\n' ' ')»"
}

a9() {
  echo "— A9: la sección Tests de README.md y la fila de run-scenarios.sh en .graph/commands.md describen el glob tests/test-*.sh"
  local tests_sec fila
  tests_sec=$(awk '/^## /{ if (d) exit; d = ($0 == "## Tests"); next } d' "$README")
  if [ -z "$tests_sec" ]; then
    fail A9 "README.md no tiene una sección «## Tests» con contenido"
  else
    grep -qF 'tests/test-*.sh' <<<"$tests_sec" \
      || fail A9 "la sección Tests de README.md no menciona el glob «tests/test-*.sh» (describe una lista fija que se desactualiza)"
  fi
  fila=$(grep -F '| `tests/run-scenarios.sh` |' "$CMDS" | head -1 || true)
  [ -n "$fila" ] || { fail A9 "no existe la fila de \`tests/run-scenarios.sh\` en .graph/commands.md"; return; }
  grep -qF 'tests/test-*.sh' <<<"$fila" \
    || fail A9 "la fila de \`tests/run-scenarios.sh\` en .graph/commands.md no menciona el glob «tests/test-*.sh» (describe una lista fija)"
}

[ -f "$RS" ] || { echo "FAIL A1: no existe $RS"; exit 1; }
CC_LINE=$(primera_cc)
LOOP_N=$(linea_bucle)
DONE_N=$(linea_done "$LOOP_N")

a1; a2; a3; a4; a5; a6; a7; a8; a9

[ "$FALLOS" -eq 0 ] || { echo "FAIL: $FALLOS aserción(es) del cableado de run-scenarios fallaron"; exit 1; }
echo "OK: run-scenarios (cableado: todos los tests/test-*.sh por glob antes del primer claude y ninguno fuera, fixtures regenerados después, E1 exige los archivos que init genera, e8 tolerando rc=2, E1-E8, docs con el glob y sin E1-E3)"
