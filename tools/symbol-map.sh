#!/usr/bin/env bash
# Mapa de símbolos de nivel superior por archivo (JS/TS, Python, bash). Bash+awk puro, cero dependencias externas.
# Uso: tools/symbol-map.sh <raíz-de-repo>   (salida markdown por stdout)
# Limitación conocida: extract_sh no rastrea heredocs (marcador variable por heredoc) — un `nombre()` a columna 0 dentro de un heredoc bash podría inventarse; no cubierto en v1.
#
# Poda de directorios — paridad con `scan` de tools/oraculo-map.sh:
#   - Por nombre, a cualquier profundidad DEBAJO de la raíz (la raíz misma nunca se
#     poda: una raíz llamada build/ se mapea): .git node_modules .graph __pycache__
#     .pytest_cache .tox .venv venv dist build .mypy_cache .ruff_cache. La poda
#     histórica de `tests/build` queda subsumida por `build`. Límite declarado: un
#     directorio de código PROPIO con uno de esos nombres también se poda.
#   - Lo ignorado por git (no rastreado + ignorado, el mismo conjunto que
#     oraculo-map: `git ls-files --others --ignored --exclude-standard`), SOLO si la
#     raíz es el toplevel de un work tree git. Fuera de git —o si la raíz es un
#     subdirectorio de un repo— solo la poda por nombres: así una raíz que git ignora
#     entera nunca da un mapa vacío en silencio. Lo rastreado nunca es "ignorado"
#     (un `git add -f` bajo un patrón de .gitignore sigue en el mapa).
#
# Errores de recorrido — nunca salida vacía silenciosa (C5):
#   - Raíz ilegible → `FAIL symbol-map: …` por stderr, rc=1.
#   - Directorio sin permiso de lectura/ejecución debajo de la raíz, o archivo
#     ilegible de un lenguaje cubierto → se mapea lo legible y la salida DECLARA lo
#     omitido en una sección propia (+ una línea `AVISO symbol-map:` por stderr), rc=0.
#   - Cualquier otro error de find (no explicado por directorios ilegibles) → FAIL,
#     rc=1: nunca un mapa parcial sin declarar.
set -euo pipefail

fail() { echo "FAIL symbol-map: $*" >&2; exit 1; }

ROOT="${1:-}"
[ -n "$ROOT" ] || fail "falta la raíz del repo como argumento"
[ -d "$ROOT" ] || fail "'$ROOT' no es un directorio"
# Antes del `cd`: bajo `set -e` un `cd` fallido abortaba sin mensaje propio.
{ [ -r "$ROOT" ] && [ -x "$ROOT" ]; } \
  || fail "la raíz '$ROOT' no es legible (falta permiso de lectura o de ejecución): no hay nada que mapear"
# Path físico (`-P`, como `scan` de oraculo-map): find no sigue un punto de
# partida que sea symlink, así que una raíz-symlink daba un mapa vacío en silencio.
ROOT="$(cd "$ROOT" && pwd -P)"

TMPD="$(mktemp -d)"
trap 'rm -rf "$TMPD"' EXIT

JS_EXT=(js mjs cjs jsx ts tsx)
PY_EXT=(py)
SH_EXT=(sh bash)
# Lenguajes de código reconocidos pero sin cobertura de símbolos en v1.
# Ante la duda se omite: nunca se inventan símbolos para estos archivos.
UNCOVERED_EXT=(rb go rs java h c cpp cc hpp hh php kt kts swift cs scala ex exs clj lua pl pm dart hs ml mli groovy m mm)

in_list() {
  local needle="$1" w
  shift
  for w in "$@"; do
    [ "$w" = "$needle" ] && return 0
  done
  return 1
}

# Une por líneas de stdin en "a, b, c" (una sola línea, sin dependencias externas).
join_comma() {
  local out="" line
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    if [ -z "$out" ]; then out="$line"; else out="$out, $line"; fi
  done
  printf '%s' "$out"
}

# JS/TS: function y const-arrow EXPORTADAS de nivel superior, class con o sin export.
# Nivel superior = línea sin indentación (columna 0); dentro de bloques se omite a propósito.
# Endurecimiento adversarial: se rastrea paridad de backticks no escapados por archivo;
# si una línea ARRANCA dentro de un template literal multilínea, se omite su captura
# (solo se actualiza la paridad) para no inventar símbolos que en realidad son texto.
extract_js() {
  awk '
    BEGIN { intpl = 0 }
    {
      gsub(/\r$/, "")
      start_in_tpl = intpl
      tmp = $0
      gsub(/\\`/, "", tmp)
      n = gsub(/`/, "", tmp)
      if (n % 2 == 1) intpl = !intpl
      if (start_in_tpl) next
    }
    /^export[[:space:]]+(default[[:space:]]+)?function[[:space:]]+\*?[A-Za-z_$][A-Za-z0-9_$]*[[:space:]]*\(/ {
      t = $0
      sub(/^export[[:space:]]+/, "", t)
      sub(/^default[[:space:]]+/, "", t)
      sub(/^function[[:space:]]+/, "", t)
      sub(/^\*[[:space:]]*/, "", t)
      match(t, /^[A-Za-z_$][A-Za-z0-9_$]*/)
      if (RLENGTH > 0) print substr(t, RSTART, RLENGTH)
      next
    }
    /^export[[:space:]]+(default[[:space:]]+)?const[[:space:]]+[A-Za-z_$][A-Za-z0-9_$]*[[:space:]]*=[[:space:]]*(\([^()]*\)|[A-Za-z_$][A-Za-z0-9_$]*)[[:space:]]*=>/ {
      t = $0
      sub(/^export[[:space:]]+/, "", t)
      sub(/^default[[:space:]]+/, "", t)
      sub(/^const[[:space:]]+/, "", t)
      match(t, /^[A-Za-z_$][A-Za-z0-9_$]*/)
      if (RLENGTH > 0) print substr(t, RSTART, RLENGTH)
      next
    }
    /^(export[[:space:]]+(default[[:space:]]+)?)?class[[:space:]]+[A-Za-z_$][A-Za-z0-9_$]*/ {
      t = $0
      sub(/^export[[:space:]]+/, "", t)
      sub(/^default[[:space:]]+/, "", t)
      sub(/^class[[:space:]]+/, "", t)
      match(t, /^[A-Za-z_$][A-Za-z0-9_$]*/)
      if (RLENGTH > 0) print substr(t, RSTART, RLENGTH)
      next
    }
  ' "$1"
}

# Python: def y class de nivel superior (columna 0; indentado = método/anidado, se omite).
# Endurecimiento adversarial: se rastrea paridad de """ y de ''' por separado; si una
# línea ARRANCA dentro de un docstring/triple-quoted string, se omite su captura
# (solo se actualiza la paridad) para no inventar símbolos que en realidad son texto.
extract_py() {
  awk -v triq="'''" '
    BEGIN { dq = 0; sq = 0 }
    {
      gsub(/\r$/, "")
      start_in_str = (dq || sq)
      tmp = $0
      ndq = gsub(/"""/, "", tmp)
      if (ndq % 2 == 1) dq = !dq
      tmp2 = $0
      nsq = gsub(triq, "", tmp2)
      if (nsq % 2 == 1) sq = !sq
      if (start_in_str) next
    }
    /^def[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]*\(/ {
      t = $0
      sub(/^def[[:space:]]+/, "", t)
      match(t, /^[A-Za-z_][A-Za-z0-9_]*/)
      if (RLENGTH > 0) print substr(t, RSTART, RLENGTH)
      next
    }
    /^class[[:space:]]+[A-Za-z_][A-Za-z0-9_]*/ {
      t = $0
      sub(/^class[[:space:]]+/, "", t)
      match(t, /^[A-Za-z_][A-Za-z0-9_]*/)
      if (RLENGTH > 0) print substr(t, RSTART, RLENGTH)
      next
    }
  ' "$1"
}

# Bash: funciones con `function nombre` o `nombre()`, de nivel superior (columna 0).
extract_sh() {
  awk '
    { gsub(/\r$/, "") }
    /^function[[:space:]]+[A-Za-z_][A-Za-z0-9_]*/ {
      t = $0
      sub(/^function[[:space:]]+/, "", t)
      match(t, /^[A-Za-z_][A-Za-z0-9_]*/)
      if (RLENGTH > 0) print substr(t, RSTART, RLENGTH)
      next
    }
    /^[A-Za-z_][A-Za-z0-9_]*[[:space:]]*\([[:space:]]*\)/ {
      match($0, /^[A-Za-z_][A-Za-z0-9_]*/)
      if (RLENGTH > 0) print substr($0, RSTART, RLENGTH)
      next
    }
  ' "$1"
}

# Escapa los metacaracteres de patrón de `find -path` (\ * ? [) para que un path se tome literal.
patron_literal() {
  local p="$1"
  p="${p//\\/\\\\}"
  p="${p//\*/\\*}"
  p="${p//\?/\\?}"
  p="${p//\[/\\[}"
  printf '%s' "$p"
}

# Poda por nombre: la MISMA lista que `scan` de tools/oraculo-map.sh.
PODA_NOMBRES=( -name .git -o -name node_modules -o -name .graph -o -name __pycache__ -o -name .pytest_cache -o -name .tox -o -name .venv -o -name venv -o -name dist -o -name build -o -name .mypy_cache -o -name .ruff_cache )
# `-o -path <patrón literal>` por cada directorio ignorado por git o ilegible.
PODA_EXTRA=()
# Archivos sueltos ignorados por git (paths absolutos, uno por línea).
: > "$TMPD/ignorados"

# Poda por lo ignorado de git: SOLO si la raíz es el toplevel de un work tree
# (`--show-cdup` vacío). Si git no está o la raíz no es un repo, rev-parse falla
# y queda solo la poda por nombres.
cdup="$(git -C "$ROOT" rev-parse --show-cdup 2>/dev/null)" || cdup="x"
if [ -z "$cdup" ] && [ "$(git -C "$ROOT" rev-parse --is-inside-work-tree 2>/dev/null || true)" = "true" ]; then
  rc_git=0
  git -C "$ROOT" ls-files -z --others --ignored --exclude-standard --directory \
    > "$TMPD/git-ign" 2> "$TMPD/git-err" || rc_git=$?
  [ "$rc_git" -eq 0 ] || fail "git ls-files falló en '$ROOT' (rc=$rc_git): $(tr '\n' ' ' < "$TMPD/git-err")"
  # `--directory`: un directorio ignorado entero llega como `dir/` y se poda en
  # find (no se recorre); los archivos ignorados sueltos se filtran por
  # coincidencia exacta. Las advertencias de git por directorios ilegibles se
  # descartan a propósito: esos directorios los declara el recorrido de abajo.
  while IFS= read -r -d '' e; do
    case "$e" in
      *$'\n'*) continue ;;  # un path con salto de línea no puede coincidir con la lista por líneas
      */) PODA_EXTRA+=( -o -path "$(patron_literal "$ROOT/${e%/}")" ) ;;
      *) printf '%s\n' "$ROOT/$e" >> "$TMPD/ignorados" ;;
    esac
  done < "$TMPD/git-ign"
fi

# Recorre con la poda vigente: lista de archivos en $TMPD/lista, errores en
# $TMPD/find-err. Éxito solo si find sale 0 Y sin nada en stderr.
recorrer() {
  local rc=0
  find "$ROOT" -mindepth 1 \( "${PODA_NOMBRES[@]}" ${PODA_EXTRA[@]+"${PODA_EXTRA[@]}"} \) -prune -o -type f -print \
    > "$TMPD/lista" 2> "$TMPD/find-err" || rc=$?
  [ "$rc" -eq 0 ] && [ ! -s "$TMPD/find-err" ]
}

# Rutas relativas omitidas por falta de permiso (directorios con `/` final).
OMITIDOS=()
if ! recorrer; then
  # ¿Lo explican directorios sin permiso? Se detectan SIN parsear los mensajes de
  # find (dependen del locale y de la implementación): se listan los directorios
  # con la misma poda y se prueba cada uno con los builtins -r/-x; después se
  # re-recorre podándolos, y el re-recorrido tiene que salir limpio.
  while IFS= read -r d; do
    [ -n "$d" ] || continue
    { [ -r "$d" ] && [ -x "$d" ]; } && continue
    OMITIDOS+=("${d#"$ROOT"/}/")
    PODA_EXTRA+=( -o -path "$(patron_literal "$d")" )
  done < <(find "$ROOT" -mindepth 1 \( "${PODA_NOMBRES[@]}" ${PODA_EXTRA[@]+"${PODA_EXTRA[@]}"} \) -prune -o -type d -print 2>/dev/null || true)
  [ "${#OMITIDOS[@]}" -gt 0 ] \
    || fail "find falló al recorrer '$ROOT' por un motivo que no es un directorio ilegible: $(tr '\n' ' ' < "$TMPD/find-err")"
  recorrer \
    || fail "find falló al recorrer '$ROOT' aun podando los directorios ilegibles (${OMITIDOS[*]}): $(tr '\n' ' ' < "$TMPD/find-err")"
fi

LC_ALL=C sort -o "$TMPD/lista" "$TMPD/lista"
LC_ALL=C sort -o "$TMPD/ignorados" "$TMPD/ignorados"
files="$(LC_ALL=C comm -23 "$TMPD/lista" "$TMPD/ignorados")"

covered=""
uncovered=""

while IFS= read -r f; do
  [ -z "$f" ] && continue
  rel="${f#"$ROOT"/}"
  base="$(basename "$f")"
  ext="${base##*.}"
  [ "$ext" = "$base" ] && ext=""
  [ -n "$ext" ] || continue

  if in_list "$ext" "${JS_EXT[@]}"; then
    extractor=extract_js
  elif in_list "$ext" "${PY_EXT[@]}"; then
    extractor=extract_py
  elif in_list "$ext" "${SH_EXT[@]}"; then
    extractor=extract_sh
  elif in_list "$ext" "${UNCOVERED_EXT[@]}"; then
    # sin cobertura: se lista sin leerlo, así que su legibilidad no importa
    uncovered="${uncovered}- \`$rel\`"$'\n'
    continue
  else
    continue
  fi
  # Archivo ilegible de un lenguaje cubierto: se declara, nunca se salta en silencio.
  if [ ! -r "$f" ]; then
    OMITIDOS+=("$rel")
    continue
  fi
  syms="$("$extractor" "$f" | join_comma)"
  [ -n "$syms" ] && covered="${covered}- \`$rel\`: $syms"$'\n'
done <<< "$files"

echo "## Símbolos por archivo"
echo "_(generado automáticamente por tools/symbol-map.sh — no editar a mano esta sección)_"
echo
if [ -n "$covered" ]; then
  printf '%s' "$covered"
elif [ "${#OMITIDOS[@]}" -gt 0 ]; then
  echo "_(sin símbolos detectados en lo legible — ver lo omitido más abajo)_"
else
  echo "_(sin símbolos detectados en los lenguajes cubiertos)_"
fi

if [ -n "$uncovered" ]; then
  echo
  echo "_Sin cobertura de símbolos (prosa en la sección curada):_"
  echo
  printf '%s' "$uncovered"
fi

if [ "${#OMITIDOS[@]}" -gt 0 ]; then
  echo
  echo "_Omitido por falta de permiso de lectura (sus símbolos NO están en este mapa):_"
  echo
  printf '%s\n' "${OMITIDOS[@]}" | LC_ALL=C sort | while IFS= read -r o; do
    printf -- '- `%s`\n' "$o"
  done
  echo "AVISO symbol-map: ${#OMITIDOS[@]} ruta(s) omitida(s) por falta de permiso de lectura — declaradas en la salida: ${OMITIDOS[*]}" >&2
fi
