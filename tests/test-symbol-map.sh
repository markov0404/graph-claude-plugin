#!/usr/bin/env bash
# Test de tools/symbol-map.sh: símbolos conocidos en fixtures reales + caso sin cobertura
# + caso adversarial + poda de directorios (paridad con `scan` de tools/oraculo-map.sh:
# por nombre y, solo si la raíz es un repo git, lo ignorado por git) + errores de
# recorrido (lo ilegible se declara en la salida; raíz ilegible → FAIL con rc≠0).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FIXDIR="${GRAPH_FIXTURES_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/graph-plugin/fixtures}"
TOOL="$ROOT/tools/symbol-map.sh"

"$ROOT/tests/make-fixtures.sh" > /dev/null

JS="$FIXDIR/fixture-js"
PY="$FIXDIR/fixture-py"

[ -x "$TOOL" ] || { echo "FAIL: no existe o no es ejecutable $TOOL"; exit 1; }

echo "— caso JS: 'total' asociado a src/cart.js"
out_js="$("$TOOL" "$JS")"
echo "$out_js" | grep -qE '^- `src/cart\.js`:.*\btotal\b' \
  || { echo "FAIL: no encontró 'total' asociado a src/cart.js"; exit 1; }

echo "— caso Python: 'slugify' asociado a app/slug.py"
out_py="$("$TOOL" "$PY")"
echo "$out_py" | grep -qE '^- `app/slug\.py`:.*\bslugify\b' \
  || { echo "FAIL: no encontró 'slugify' asociado a app/slug.py"; exit 1; }

echo "— caso lenguaje sin cobertura: .rb no inventa símbolos"
mkdir -p "$PY/app/legacy"
cat > "$PY/app/legacy/old.rb" <<'EOF'
def legacy_thing
  "cosa vieja"
end

class LegacyWidget
end
EOF
out_rb="$("$TOOL" "$PY")"

echo "$out_rb" | grep -qF '`app/legacy/old.rb`' \
  || { echo "FAIL: el archivo .rb no aparece en la salida"; exit 1; }

! echo "$out_rb" | grep -qE '`app/legacy/old\.rb`:' \
  || { echo "FAIL: el .rb aparece con símbolos (debe listarse sin cobertura, nunca inventar)"; exit 1; }

! echo "$out_rb" | grep -q "legacy_thing" \
  || { echo "FAIL: se inventó un símbolo ('legacy_thing') para un lenguaje sin cobertura"; exit 1; }

echo "$out_rb" | awk '/[Ss]in cobertura/{seen=1} seen && /old\.rb/{f=1} END{exit !f}' \
  || { echo "FAIL: el .rb no aparece bajo la nota de 'sin cobertura'"; exit 1; }

echo "— caso adversarial: símbolo falso dentro de template literal JS / docstring Python no se inventa"
mkdir -p "$JS/src"
cat > "$JS/src/weird.js" <<'EOF'
export function realThing() {
  return 'real';
}

const tpl = `
line one
export function fakeSymbol() {
  return 'fake';
}
line two
`;
EOF

mkdir -p "$PY/app"
cat > "$PY/app/weird.py" <<'EOF'
def real_fn():
    return 'real'


DOC = """
line one
def fake_fn():
    return 'fake'
line two
"""
EOF

out_weird_js="$("$TOOL" "$JS")"
out_weird_py="$("$TOOL" "$PY")"

echo "$out_weird_js" | grep -qE '^- `src/weird\.js`:.*\brealThing\b' \
  || { echo "FAIL: no encontró 'realThing' asociado a src/weird.js"; exit 1; }

! echo "$out_weird_js" | grep -q "fakeSymbol" \
  || { echo "FAIL: se inventó 'fakeSymbol' desde dentro de un template literal JS"; exit 1; }

echo "$out_weird_py" | grep -qE '^- `app/weird\.py`:.*\breal_fn\b' \
  || { echo "FAIL: no encontró 'real_fn' asociado a app/weird.py"; exit 1; }

! echo "$out_weird_py" | grep -q "fake_fn" \
  || { echo "FAIL: se inventó 'fake_fn' desde dentro de un docstring triple-quoted"; exit 1; }

# ---------------------------------------------------------------------------
# Poda de directorios y errores de recorrido. Corren en un temporal propio, NO
# en $FIXDIR: un directorio con chmod 000 que quedara ahí rompería el `rm -rf`
# de make-fixtures.sh. Cada aserción reporta su FAIL y el test sale 1 al final
# si alguna falló — así cada caso muestra su propio RED.
TMPT="$(mktemp -d)"
limpiar() { chmod -R u+rwx "$TMPT" 2>/dev/null || true; rm -rf "$TMPT"; }
trap limpiar EXIT
FALLOS=0
falla() { echo "FAIL: $*"; FALLOS=$((FALLOS + 1)); }
una_linea() { tr '\n' ' ' < "$1"; }
SOY_ROOT=false
if [ "$(id -u)" -eq 0 ]; then SOY_ROOT=true; fi

echo "— caso poda por nombres (fuera de git): .venv/, dist/ y build/ no aportan archivos ni símbolos"
R_E="$TMPT/sin-git"
mkdir -p "$R_E/src" "$R_E/.venv/lib/python3.12/site-packages/pkg" "$R_E/dist" "$R_E/build/lib" "$R_E/modulo/dist"
printf 'def propio_fn():\n    return 1\n' > "$R_E/src/propio.py"
printf 'def tercero_venv():\n    return 1\n' > "$R_E/.venv/lib/python3.12/site-packages/pkg/__init__.py"
printf 'export function terceroDist() {}\n' > "$R_E/dist/bundle.js"
printf 'def tercero_build():\n    return 1\n' > "$R_E/build/lib/gen.py"
printf 'export function terceroBuild() {}\n' > "$R_E/build/app.js"
printf 'export function terceroDistAnidado() {}\n' > "$R_E/modulo/dist/out.js"
rc_e=0
out_e="$("$TOOL" "$R_E")" || rc_e=$?
[ "$rc_e" -eq 0 ] || falla "(poda por nombres) rc=$rc_e sobre un árbol legible"
echo "$out_e" | grep -qE '^- `src/propio\.py`:.*\bpropio_fn\b' \
  || falla "(poda por nombres) no encontró 'propio_fn' asociado a src/propio.py"
podados_e="$(echo "$out_e" | grep -E '`(\.venv|dist|build|modulo/dist)/' || true)"
[ -z "$podados_e" ] \
  || falla "(poda por nombres) la salida lista archivos bajo .venv/, dist/ o build/: $(echo "$podados_e" | tr '\n' ' ')"
! echo "$out_e" | grep -q 'tercero' \
  || falla "(poda por nombres) se listaron símbolos de terceros (tercero*)"
# la poda por nombre aplica DEBAJO de la raíz: una raíz llamada build/ se mapea igual
rc_eb=0
out_eb="$("$TOOL" "$R_E/build")" || rc_eb=$?
{ [ "$rc_eb" -eq 0 ] && echo "$out_eb" | grep -qE '^- `lib/gen\.py`:.*\btercero_build\b'; } \
  || falla "(poda por nombres) una raíz llamada build/ no se mapeó (rc=$rc_eb): la poda por nombre aplica solo debajo de la raíz"

echo "— caso poda por .gitignore: aplica solo si la raíz es un repo git"
R_G="$TMPT/con-git"
mkdir -p "$R_G/src" "$R_G/generado"
printf 'def propio_fn():\n    return 1\n' > "$R_G/src/propio.py"
printf 'export function ignoradoArchivo() {}\n' > "$R_G/src/cache.tmp.js"
printf 'def ignorado_dir():\n    return 1\n' > "$R_G/generado/salida.py"
printf 'def forzado_fn():\n    return 1\n' > "$R_G/generado/forzado.py"
printf 'generado/\n*.tmp.js\n' > "$R_G/.gitignore"
git -C "$R_G" init -qb main
git -C "$R_G" add -A
git -C "$R_G" add -f generado/forzado.py
rc_g=0
out_g="$("$TOOL" "$R_G")" || rc_g=$?
[ "$rc_g" -eq 0 ] || falla "(gitignore) rc=$rc_g en un repo git legible"
echo "$out_g" | grep -qE '^- `src/propio\.py`:.*\bpropio_fn\b' \
  || falla "(gitignore) no encontró 'propio_fn' asociado a src/propio.py"
echo "$out_g" | grep -qE '^- `generado/forzado\.py`:.*\bforzado_fn\b' \
  || falla "(gitignore) desapareció un archivo RASTREADO (add -f) bajo un directorio ignorado: lo rastreado nunca es ignorado"
! echo "$out_g" | grep -qE 'ignorado_dir|ignoradoArchivo' \
  || falla "(gitignore) lo ignorado por git aparece en el mapa: $(echo "$out_g" | grep -E 'ignorado_dir|ignoradoArchivo' | tr '\n' ' ')"
# el MISMO árbol sin .git: fuera de git solo se poda por nombres
R_GC="$TMPT/con-git-copia-sin-git"
cp -R "$R_G" "$R_GC"
rm -rf "$R_GC/.git"
rc_gc=0
out_gc="$("$TOOL" "$R_GC")" || rc_gc=$?
{ [ "$rc_gc" -eq 0 ] \
  && echo "$out_gc" | grep -qE '^- `generado/salida\.py`:.*\bignorado_dir\b' \
  && echo "$out_gc" | grep -qE '^- `src/cache\.tmp\.js`:.*\bignoradoArchivo\b'; } \
  || falla "(gitignore) fuera de git lo listado en .gitignore debe seguir en el mapa — solo poda por nombres (rc=$rc_gc)"
# raíz = subdirectorio del repo (no su toplevel): no es "un repo git" → solo nombres;
# si no, una raíz que git ignora entera daría un mapa vacío en silencio
rc_gs=0
out_gs="$("$TOOL" "$R_G/generado")" || rc_gs=$?
{ [ "$rc_gs" -eq 0 ] && echo "$out_gs" | grep -qE '^- `salida\.py`:.*\bignorado_dir\b'; } \
  || falla "(gitignore) una raíz que es subdirectorio ignorado de un repo quedó sin su archivo (rc=$rc_gs): la poda de git aplica solo si la raíz es el toplevel"

echo "— caso directorio ilegible: mapa de lo legible + declaración explícita de lo omitido (rc=0)"
R_I="$TMPT/ilegible"
mkdir -p "$R_I/src" "$R_I/secreto"
printf 'def propio_fn():\n    return 1\n' > "$R_I/src/propio.py"
printf 'def cerrado_fn():\n    return 1\n' > "$R_I/src/cerrado.py"
printf 'def oculto_fn():\n    return 1\n' > "$R_I/secreto/oculto.py"
chmod 000 "$R_I/secreto" "$R_I/src/cerrado.py"
if $SOY_ROOT || [ -r "$R_I/secreto" ]; then
  echo "— caso directorio ilegible: SALTADO — corre como root (uid $(id -u)) o el sistema de archivos ignora chmod 000; no hay cómo plantar un directorio ilegible"
else
  rc_i=0
  out_i="$("$TOOL" "$R_I" 2>"$TMPT/err-i")" || rc_i=$?
  [ "$rc_i" -eq 0 ] \
    || falla "(dir ilegible) rc=$rc_i, esperaba 0 con el mapa de lo legible; stderr: $(una_linea "$TMPT/err-i")"
  [ -n "$out_i" ] || falla "(dir ilegible) stdout vacío: salida vacía silenciosa"
  echo "$out_i" | grep -qE '^- `src/propio\.py`:.*\bpropio_fn\b' \
    || falla "(dir ilegible) no mapeó lo legible: falta 'propio_fn' de src/propio.py"
  echo "$out_i" | awk '/[Oo]mitid.*permiso de lectura/{s=1} s && /^- `secreto\/`$/{f=1} END{exit !f}' \
    || falla "(dir ilegible) 'secreto/' no aparece declarado bajo la nota de lo omitido por permiso de lectura"
  echo "$out_i" | awk '/[Oo]mitid.*permiso de lectura/{s=1} s && /^- `src\/cerrado\.py`$/{f=1} END{exit !f}' \
    || falla "(dir ilegible) el archivo ilegible 'src/cerrado.py' no aparece declarado como omitido"
fi

echo "— caso raíz ilegible: FAIL explícito con rc≠0"
R_R="$TMPT/raiz-ilegible"
mkdir -p "$R_R/src"
printf 'def propio_fn():\n    return 1\n' > "$R_R/src/propio.py"
chmod 000 "$R_R"
if $SOY_ROOT || [ -r "$R_R" ]; then
  echo "— caso raíz ilegible: SALTADO — corre como root (uid $(id -u)) o el sistema de archivos ignora chmod 000"
else
  rc_r=0
  "$TOOL" "$R_R" >"$TMPT/out-r" 2>"$TMPT/err-r" || rc_r=$?
  [ "$rc_r" -ne 0 ] || falla "(raíz ilegible) rc=0; stdout: $(una_linea "$TMPT/out-r")"
  grep -q '^FAIL symbol-map' "$TMPT/err-r" \
    || falla "(raíz ilegible) stderr sin línea 'FAIL symbol-map': $(una_linea "$TMPT/err-r")"
fi

[ "$FALLOS" -eq 0 ] || { echo "FAIL: $FALLOS aserción(es) de poda/errores de recorrido fallaron (detalle arriba)"; exit 1; }
echo "OK: symbol-map (JS, Python, caso sin cobertura, caso adversarial template/docstring, poda .venv/dist/build, poda por .gitignore solo en raíz git, directorio y archivo ilegibles declarados, raíz ilegible con FAIL)"
