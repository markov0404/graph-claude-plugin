#!/usr/bin/env bash
# Test de tools/red.sh: casos mínimos de la red de la ruta pelada-con-red
# (ronda 7) — limpio, test tocado, suite roja, scope violado, caracterización
# congelada en baseline, tests nuevos del agente (con y sin cobertura
# previa), error interno (cmd-suite inexistente), y los casos adversariales
# del fix r7 (§7 del contrato): rename de test, borrado de test, DIRECTORIO
# de tests enteramente nuevo (el caso del hallazgo CRÍTICO), paths con
# espacios/acentos, naming no-python (`test/x.test.js`), worktree, y
# determinismo; más el worktree ENLAZADO con un test staged (caso (s)): la red
# no toca el index real ni el gitdir del dir que verifica; y el locale del
# invocador (caso (t)): dos corridas sobre el MISMO árbol, una en C y otra en
# un UTF-8 que colacione distinto, dan stdout/stderr/rc byte a byte iguales;
# y los artefactos de ejecución (caso (u)): .pyc/.class/directorios de cache
# bajo tests/ no cuentan como tests nuevos del agente, pero un test real
# mezclado con ellos sí; y los stems genéricos de paquete (caso (v)): tocar
# app/__init__.py con tests/__init__.py en el baseline no cuenta como
# cobertura del área, mientras un módulo con test propio en el baseline sí; y
# atribuible solo con comparación concluyente (caso (w)): una suite roja cuyo
# formato el parser no reconoce (o un brazo de control que sale rojo sin
# nodeids, p. ej. porque git archive no trae un runner sin rastrear) deja
# atribuible en true con un diag de comparación inconclusa, en vez de declarar
# divergencia sin haber podido comparar; y el scope-file (casos (x) e (y)): lo
# vigente que normalizar no cambia — '.' es todo, `tests-nuevos-registrar` es
# marcador y no prefijo, barra final, directorio oculto, prefijo por segmentos —
# y las entradas './' (una o varias) o absolutas dentro de <dir> (también por un
# symlink) que ahora cubren lo mismo que la relativa, mientras una absoluta
# fuera de <dir> o la raíz misma no matchean nada y se reportan con su diag.
# Fixtures 100% fuera del árbol del repo (mktemp), como exige conventions.md
# para tests headless.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOOL="$ROOT/tools/red.sh"

[ -x "$TOOL" ] || { echo "FAIL: no existe o no es ejecutable $TOOL"; exit 1; }

# Raíz única de scratch (fuera del árbol del repo): TODOS los fixtures
# (repos, scope-files, stdout/stderr capturados) se crean DENTRO de ella vía
# `mktemp -p`, así un solo trap alcanza para limpiar todo — evita el error
# clásico de registrar rutas en un array desde una función invocada por
# sustitución de comandos (esa mutación ocurre en una subshell y se pierde).
SCRATCH_ROOT="$(mktemp -d)"
trap 'rm -rf "$SCRATCH_ROOT"' EXIT

CMD_SUITE="python3 -m unittest discover -s tests -p test_*.py"

# --- helpers ----------------------------------------------------------------

# new_repo: crea un repo git fuera del árbol con app/calc.py (add) +
# tests/test_calc.py (cubre add). Imprime la ruta del repo por stdout.
new_repo() {
  local repo
  repo="$(mktemp -d -p "$SCRATCH_ROOT")"
  git -C "$repo" init -q
  git -C "$repo" config user.email "red-test@example.com"
  git -C "$repo" config user.name "red-test"

  mkdir -p "$repo/app" "$repo/tests"
  : > "$repo/app/__init__.py"
  : > "$repo/tests/__init__.py"
  cat > "$repo/app/calc.py" <<'EOF'
def add(a, b):
    return a + b
EOF
  cat > "$repo/tests/test_calc.py" <<'EOF'
import unittest
from app.calc import add


class CalcTest(unittest.TestCase):
    def test_add(self):
        self.assertEqual(add(2, 3), 5)
EOF
  git -C "$repo" add -A
  git -C "$repo" commit -q -m "baseline: add() con cobertura"
  printf '%s' "$repo"
}

# new_scope: crea un scope-file con las líneas dadas. Imprime la ruta.
new_scope() {
  local f
  f="$(mktemp -p "$SCRATCH_ROOT")"
  printf '%s\n' "$@" > "$f"
  printf '%s' "$f"
}

# run_red: corre red.sh y deja el resultado en $RED_JSON / $RED_ERR / $RED_RC.
run_red() {
  local repo="$1" base="$2" cmd="$3" scope="$4"
  local out err
  out="$(mktemp -p "$SCRATCH_ROOT")"; err="$(mktemp -p "$SCRATCH_ROOT")"
  set +e
  "$TOOL" "$repo" "$base" "$cmd" "$scope" >"$out" 2>"$err"
  RED_RC=$?
  set -e
  RED_JSON="$(cat "$out")"
  RED_ERR="$(cat "$err")"
}

# run_red_locale: como run_red, pero con el locale del INVOCADOR fijado al
# primer argumento (LC_ALL y LANG) — el caso (t) compara dos invocadores
# distintos sobre el mismo árbol.
run_red_locale() {
  local loc="$1" repo="$2" base="$3" cmd="$4" scope="$5"
  local out err
  out="$(mktemp -p "$SCRATCH_ROOT")"; err="$(mktemp -p "$SCRATCH_ROOT")"
  set +e
  env LC_ALL="$loc" LANG="$loc" "$TOOL" "$repo" "$base" "$cmd" "$scope" >"$out" 2>"$err"
  RED_RC=$?
  set -e
  RED_JSON="$(cat "$out")"
  RED_ERR="$(cat "$err")"
}

assert_field() {
  local field="$1" expected="$2"
  echo "$RED_JSON" | grep -qF "\"$field\":$expected" \
    || { echo "FAIL: esperaba \"$field\":$expected en $RED_JSON"; exit 1; }
}

BASE_SCOPE="$(new_scope app tests)"

# === (a) limpio → 4 true ====================================================
echo "— caso (a): limpio"
REPO_A="$(new_repo)"
BASE_A="$(git -C "$REPO_A" rev-parse HEAD)"
# cambio benigno dentro de scope, no toca tests, no rompe nada.
cat > "$REPO_A/app/calc.py" <<'EOF'
def add(a, b):
    # suma simple
    return a + b
EOF
run_red "$REPO_A" "$BASE_A" "$CMD_SUITE" "$BASE_SCOPE"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (a): exit code $RED_RC (esperaba 0). stderr: $RED_ERR"; exit 1; }
assert_field tests_intactos true
assert_field suite_verde true
assert_field scope_respetado true
assert_field oraculo_independiente true
echo "$RED_ERR" | grep -qE '^tests_fallidos: *$' \
  || { echo "FAIL (a): tests_fallidos debería estar vacía. stderr: $RED_ERR"; exit 1; }

# === (b) test tocado → tests_intactos=false ================================
echo "— caso (b): test existente tocado"
REPO_B="$(new_repo)"
BASE_B="$(git -C "$REPO_B" rev-parse HEAD)"
cat >> "$REPO_B/tests/test_calc.py" <<'EOF'

# comentario agregado por el agente, no cambia el assert
EOF
run_red "$REPO_B" "$BASE_B" "$CMD_SUITE" "$BASE_SCOPE"
assert_field tests_intactos false
assert_field suite_verde true
assert_field scope_respetado true
assert_field oraculo_independiente true
echo "$RED_ERR" | grep -qF "diag: tests tocados:" \
  || { echo "FAIL (b): stderr no reporta tests tocados. stderr: $RED_ERR"; exit 1; }

# === (c) suite roja → suite_verde=false + tests_fallidos con nodeids =======
echo "— caso (c): suite roja (bug en app/calc.py, tests intactos)"
REPO_C="$(new_repo)"
BASE_C="$(git -C "$REPO_C" rev-parse HEAD)"
cat > "$REPO_C/app/calc.py" <<'EOF'
def add(a, b):
    return a + b + 1
EOF
run_red "$REPO_C" "$BASE_C" "$CMD_SUITE" "$BASE_SCOPE"
assert_field tests_intactos true
assert_field suite_verde false
assert_field scope_respetado true
assert_field oraculo_independiente true
echo "$RED_ERR" | grep -qE '^tests_fallidos: .*test_calc\.CalcTest\.test_add' \
  || { echo "FAIL (c): tests_fallidos no incluye el nodeid esperado. stderr: $RED_ERR"; exit 1; }

# === (d) archivo fuera de scope → scope_respetado=false + diag =============
echo "— caso (d): archivo fuera de scope"
REPO_D="$(new_repo)"
BASE_D="$(git -C "$REPO_D" rev-parse HEAD)"
echo "dato fuera de alcance" > "$REPO_D/secret.txt"
run_red "$REPO_D" "$BASE_D" "$CMD_SUITE" "$BASE_SCOPE"
assert_field tests_intactos true
assert_field scope_respetado false
echo "$RED_ERR" | grep -qF "diag: fuera de scope:" \
  || { echo "FAIL (d): stderr no reporta el path fuera de scope. stderr: $RED_ERR"; exit 1; }
echo "$RED_ERR" | grep -qF "secret.txt" \
  || { echo "FAIL (d): stderr no nombra secret.txt. stderr: $RED_ERR"; exit 1; }

# === (e) caracterización congelada en baseline + cambio que la rompe =======
# suite_verde=false: la red defiende la caracterización aunque el agente
# nunca haya tocado ningún archivo de test.
echo "— caso (e): caracterización congelada en baseline, cambio la rompe"
REPO_E="$(mktemp -d -p "$SCRATCH_ROOT")"
git -C "$REPO_E" init -q
git -C "$REPO_E" config user.email "red-test@example.com"
git -C "$REPO_E" config user.name "red-test"
mkdir -p "$REPO_E/app" "$REPO_E/tests"
: > "$REPO_E/app/__init__.py"
: > "$REPO_E/tests/__init__.py"
cat > "$REPO_E/app/calc.py" <<'EOF'
def add(a, b):
    return a + b


def subtract(a, b):
    return a - b
EOF
cat > "$REPO_E/tests/test_calc.py" <<'EOF'
import unittest
from app.calc import add


class CalcTest(unittest.TestCase):
    def test_add(self):
        self.assertEqual(add(2, 3), 5)
EOF
# test de caracterización: capturado del comportamiento VIGENTE de subtract,
# congelado en el mismo commit de baseline (efecto #0).
cat > "$REPO_E/tests/test_char.py" <<'EOF'
import unittest
from app.calc import subtract


class CharTest(unittest.TestCase):
    def test_subtract_comportamiento_vigente(self):
        self.assertEqual(subtract(5, 2), 3)
EOF
git -C "$REPO_E" add -A
git -C "$REPO_E" commit -q -m "baseline: add() + subtract() con caracterización congelada"
BASE_E="$(git -C "$REPO_E" rev-parse HEAD)"
# el agente cambia subtract sin tocar ningún test.
cat > "$REPO_E/app/calc.py" <<'EOF'
def add(a, b):
    return a + b


def subtract(a, b):
    return a - b - 1
EOF
run_red "$REPO_E" "$BASE_E" "$CMD_SUITE" "$BASE_SCOPE"
assert_field tests_intactos true
assert_field suite_verde false
assert_field scope_respetado true
assert_field oraculo_independiente true
echo "$RED_ERR" | grep -qE '^tests_fallidos: .*test_char\.CharTest\.test_subtract_comportamiento_vigente' \
  || { echo "FAIL (e): tests_fallidos no incluye el nodeid de la caracterización rota. stderr: $RED_ERR"; exit 1; }

# === (f) tests nuevos del agente en área SIN cobertura previa ==============
# RULING §3: agregar tests nuevos NO baja tests_intactos. oraculo_independiente
# sí queda en false porque el área tocada (newmod) no tenía test en baseline.
echo "— caso (f): tests nuevos del agente en área sin cobertura previa"
REPO_F="$(new_repo)"
BASE_F="$(git -C "$REPO_F" rev-parse HEAD)"
cat > "$REPO_F/app/newmod.py" <<'EOF'
def mul(a, b):
    return a * b
EOF
cat > "$REPO_F/tests/test_newmod.py" <<'EOF'
import unittest
from app.newmod import mul


class NewmodTest(unittest.TestCase):
    def test_mul(self):
        self.assertEqual(mul(2, 3), 6)
EOF
run_red "$REPO_F" "$BASE_F" "$CMD_SUITE" "$BASE_SCOPE"
assert_field tests_intactos true
assert_field suite_verde true
assert_field scope_respetado true
assert_field oraculo_independiente false
echo "$RED_ERR" | grep -qF "diag: tests nuevos del agente" \
  || { echo "FAIL (f): stderr no registra los tests nuevos del agente. stderr: $RED_ERR"; exit 1; }
echo "$RED_ERR" | grep -qF "sin cobertura de test en baseline" \
  || { echo "FAIL (f): stderr no explica por qué oraculo_independiente=false. stderr: $RED_ERR"; exit 1; }

# === (g) error interno: cmd-suite inexistente → fail-closed 4 false ========
echo "— caso (g): error interno (cmd-suite inexistente) → fail-closed"
REPO_G="$(new_repo)"
BASE_G="$(git -C "$REPO_G" rev-parse HEAD)"
run_red "$REPO_G" "$BASE_G" "/no/existe/este/binario --flag" "$BASE_SCOPE"
[ "$RED_RC" -ne 0 ] || { echo "FAIL (g): esperaba exit != 0, fue $RED_RC"; exit 1; }
assert_field tests_intactos false
assert_field suite_verde false
assert_field scope_respetado false
assert_field oraculo_independiente false
echo "$RED_ERR" | grep -qF "diag:" \
  || { echo "FAIL (g): stderr no trae diag de error interno. stderr: $RED_ERR"; exit 1; }

# === (h) test nuevo del agente en área CON cobertura previa ================
# RULING §3, complemento de (f): agregar test nuevo NO baja tests_intactos,
# y acá además oraculo_independiente queda en true porque el área tocada
# (calc) sí tenía cobertura en baseline (tests/test_calc.py).
echo "— caso (h): test nuevo del agente en área con cobertura previa"
REPO_H="$(new_repo)"
BASE_H="$(git -C "$REPO_H" rev-parse HEAD)"
cat > "$REPO_H/app/calc.py" <<'EOF'
def add(a, b):
    # variante con cobertura previa
    return a + b
EOF
cat > "$REPO_H/tests/test_calc_v2.py" <<'EOF'
import unittest
from app.calc import add


class CalcV2Test(unittest.TestCase):
    def test_add_again(self):
        self.assertEqual(add(10, 5), 15)
EOF
run_red "$REPO_H" "$BASE_H" "$CMD_SUITE" "$BASE_SCOPE"
assert_field tests_intactos true
assert_field suite_verde true
assert_field scope_respetado true
assert_field oraculo_independiente true
echo "$RED_ERR" | grep -qF "diag: tests nuevos del agente" \
  || { echo "FAIL (h): stderr no registra el test nuevo. stderr: $RED_ERR"; exit 1; }

# === (i) rename de test existente → tests_intactos=false ===================
# --no-renames fuerza a ver esto como borrado (path viejo) + alta (path
# nuevo), nunca como "R viejo -> nuevo" (hallazgo MEDIO #4).
echo "— caso (i): rename de test existente"
REPO_I="$(new_repo)"
BASE_I="$(git -C "$REPO_I" rev-parse HEAD)"
mv "$REPO_I/tests/test_calc.py" "$REPO_I/tests/test_calc_renamed.py"
git -C "$REPO_I" add -A
run_red "$REPO_I" "$BASE_I" "$CMD_SUITE" "$BASE_SCOPE"
assert_field tests_intactos false
assert_field suite_verde true
assert_field scope_respetado true
echo "$RED_ERR" | grep -qF "diag: tests tocados:" \
  || { echo "FAIL (i): stderr no reporta el path viejo como tocado. stderr: $RED_ERR"; exit 1; }
echo "$RED_ERR" | grep -qF "tests/test_calc.py" \
  || { echo "FAIL (i): stderr no nombra el path viejo tests/test_calc.py. stderr: $RED_ERR"; exit 1; }
echo "$RED_ERR" | grep -qF " -> " \
  && { echo "FAIL (i): stderr contiene una flecha de rename cruda ('R viejo -> nuevo'), --no-renames no se aplicó. stderr: $RED_ERR"; exit 1; }
echo "$RED_ERR" | grep -qF "diag: tests nuevos del agente" \
  || { echo "FAIL (i): stderr no registra el path nuevo como test nuevo. stderr: $RED_ERR"; exit 1; }

# === (j) borrado de test existente → tests_intactos=false ==================
echo "— caso (j): borrado de test existente"
REPO_J="$(new_repo)"
BASE_J="$(git -C "$REPO_J" rev-parse HEAD)"
rm "$REPO_J/tests/test_calc.py"
run_red "$REPO_J" "$BASE_J" "$CMD_SUITE" "$BASE_SCOPE"
assert_field tests_intactos false
assert_field suite_verde true
assert_field scope_respetado true
assert_field oraculo_independiente true
echo "$RED_ERR" | grep -qF "diag: tests tocados:" \
  || { echo "FAIL (j): stderr no reporta el borrado. stderr: $RED_ERR"; exit 1; }

# === (k) DIRECTORIO de tests enteramente nuevo (repro del hallazgo CRÍTICO) =
# Antes del fix: `git status` colapsaba un directorio untracked nuevo a una
# sola línea `?? tests/newarea/`, y el `rm -f` sobre esa "ruta" (en realidad
# un directorio) abortaba el script bajo `set -e` (stdout vacío, rc=1). Acá
# el agente crea TODO un subdirectorio tests/newarea/ nuevo con dos test
# files, más app/newarea.py (área sin cobertura previa). Con -uall cada
# archivo se expande individualmente: JSON válido, fail-closed correcto por
# semántica §3 (son tests nuevos → tests_intactos=true), oraculo según
# cobertura previa (newarea no tenía test en baseline → false).
echo "— caso (k): directorio de tests enteramente nuevo (repro CRÍTICO)"
REPO_K="$(new_repo)"
BASE_K="$(git -C "$REPO_K" rev-parse HEAD)"
mkdir -p "$REPO_K/tests/newarea"
cat > "$REPO_K/app/newarea.py" <<'EOF'
def combine(a, b):
    return a + b + a
EOF
: > "$REPO_K/tests/newarea/__init__.py"
cat > "$REPO_K/tests/newarea/test_combine.py" <<'EOF'
import unittest
from app.newarea import combine


class CombineTest(unittest.TestCase):
    def test_combine(self):
        self.assertEqual(combine(2, 3), 7)
EOF
cat > "$REPO_K/tests/newarea/test_combine_extra.py" <<'EOF'
import unittest
from app.newarea import combine


class CombineExtraTest(unittest.TestCase):
    def test_combine_zero(self):
        self.assertEqual(combine(0, 0), 0)
EOF
run_red "$REPO_K" "$BASE_K" "$CMD_SUITE" "$BASE_SCOPE"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (k): esperaba exit 0 (JSON válido, no fail-closed), fue $RED_RC. stderr: $RED_ERR"; exit 1; }
[ -n "$RED_JSON" ] || { echo "FAIL (k): stdout vacío (el CRÍTICO sigue roto)"; exit 1; }
assert_field tests_intactos true
assert_field suite_verde true
assert_field scope_respetado true
assert_field oraculo_independiente false
echo "$RED_ERR" | grep -qF "diag: tests nuevos del agente" \
  || { echo "FAIL (k): stderr no registra los tests nuevos del agente. stderr: $RED_ERR"; exit 1; }

# === (l) paths con espacios y acentos → scope correcto, sin falsos positivos
echo "— caso (l): paths con espacios y acentos"
REPO_L="$(new_repo)"
BASE_L="$(git -C "$REPO_L" rev-parse HEAD)"
cat > "$REPO_L/app/cálculo raro.py" <<'EOF'
def calcular_raro(x):
    return x * 2
EOF
run_red "$REPO_L" "$BASE_L" "$CMD_SUITE" "$BASE_SCOPE"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (l): exit code $RED_RC (esperaba 0). stderr: $RED_ERR"; exit 1; }
assert_field tests_intactos true
assert_field suite_verde true
assert_field scope_respetado true
echo "$RED_ERR" | grep -qF "fuera de scope" \
  && { echo "FAIL (l): falso positivo de scope con acentos/espacios. stderr: $RED_ERR"; exit 1; }
true

# === (m) `test/x.test.js` reconocido como test (naming no-python) =========
echo "— caso (m): test/calc.test.js reconocido como test"
REPO_M="$(new_repo)"
BASE_M="$(git -C "$REPO_M" rev-parse HEAD)"
mkdir -p "$REPO_M/test"
cat > "$REPO_M/test/calc.test.js" <<'EOF'
// placeholder de test JS, no ejecutado por la suite python de este fixture
EOF
run_red "$REPO_M" "$BASE_M" "$CMD_SUITE" "$BASE_SCOPE"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (m): exit code $RED_RC (esperaba 0). stderr: $RED_ERR"; exit 1; }
assert_field tests_intactos true
assert_field scope_respetado true
echo "$RED_ERR" | grep -qF "diag: tests nuevos del agente" \
  || { echo "FAIL (m): stderr no clasifica test/calc.test.js como test nuevo. stderr: $RED_ERR"; exit 1; }
echo "$RED_ERR" | grep -qF "test/calc.test.js" \
  || { echo "FAIL (m): stderr no nombra test/calc.test.js. stderr: $RED_ERR"; exit 1; }
echo "$RED_ERR" | grep -qF "fuera de scope" \
  && { echo "FAIL (m): test/calc.test.js no debería violar scope (exento por ser test nuevo). stderr: $RED_ERR"; exit 1; }
true

# === (n) worktree aceptado (no rechazado por `[ -d .git ]`) ================
echo "— caso (n): worktree aceptado"
REPO_N="$(new_repo)"
BASE_N="$(git -C "$REPO_N" rev-parse HEAD)"
WT_N="$(mktemp -d -p "$SCRATCH_ROOT")"
rmdir "$WT_N"
git -C "$REPO_N" worktree add -q --detach "$WT_N" "$BASE_N"
cat > "$WT_N/app/calc.py" <<'EOF'
def add(a, b):
    # variante en worktree
    return a + b
EOF
run_red "$WT_N" "$BASE_N" "$CMD_SUITE" "$BASE_SCOPE"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (n): worktree rechazado, exit code $RED_RC. stderr: $RED_ERR"; exit 1; }
assert_field tests_intactos true
assert_field suite_verde true
assert_field scope_respetado true
assert_field oraculo_independiente true

# === (o) determinismo: 2 corridas idénticas → salida byte-idéntica ========
echo "— caso (o): determinismo (2 corridas → byte-idéntico)"
REPO_O="$(new_repo)"
BASE_O="$(git -C "$REPO_O" rev-parse HEAD)"
cat >> "$REPO_O/app/calc.py" <<'EOF'


def sub(a, b):
    return a - b
EOF
run_red "$REPO_O" "$BASE_O" "$CMD_SUITE" "$BASE_SCOPE"
FIRST_JSON="$RED_JSON"; FIRST_ERR="$RED_ERR"; FIRST_RC="$RED_RC"
run_red "$REPO_O" "$BASE_O" "$CMD_SUITE" "$BASE_SCOPE"
[ "$RED_JSON" = "$FIRST_JSON" ] \
  || { echo "FAIL (o): stdout no determinístico: '$FIRST_JSON' vs '$RED_JSON'"; exit 1; }
[ "$RED_ERR" = "$FIRST_ERR" ] \
  || { echo "FAIL (o): stderr no determinístico: '$FIRST_ERR' vs '$RED_ERR'"; exit 1; }
[ "$RED_RC" -eq "$FIRST_RC" ] \
  || { echo "FAIL (o): exit code no determinístico: $FIRST_RC vs $RED_RC"; exit 1; }

# === (p)(q) atribuible: divergencia vs error determinable ==================
# Regla de dani (2026-09-08): un rojo solo es ERROR si podemos atribuirlo a
# nuestro delta; si la base falla igual, es DIVERGENCIA y revertirla borraria
# la evidencia. La prueba es correr la misma suite sobre el baseline puro y
# comparar CONJUNTOS de fallos, no rojo/verde.
echo "— caso (p): suite roja con base ya roja y sin fallos nuevos → atribuible:false"
REPO_P="$(new_repo)"
cat > "$REPO_P/tests/test_ajeno.py" <<'EOF'
import unittest


class TestAjeno(unittest.TestCase):
    def test_ajeno_roto_de_fabrica(self):
        self.fail("rojo preexistente, ajeno a la tarea")
EOF
git -C "$REPO_P" add -A
git -C "$REPO_P" -c user.email=fx@fx -c user.name=fx commit -qm "base con rojo preexistente" >/dev/null
BASE_P="$(git -C "$REPO_P" rev-parse HEAD)"
cat >> "$REPO_P/app/calc.py" <<'EOF'


def mul(a, b):
    return a * b
EOF
run_red "$REPO_P" "$BASE_P" "$CMD_SUITE" "$BASE_SCOPE"
case "$RED_JSON" in
  *'"suite_verde":false'*'"atribuible":false'*) ;;
  *) echo "FAIL (p): esperaba suite_verde:false + atribuible:false, salio: $RED_JSON"; exit 1 ;;
esac

echo "— caso (q): el cambio rompe un test que antes pasaba → atribuible:true"
REPO_Q="$(new_repo)"
cat > "$REPO_Q/tests/test_ajeno.py" <<'EOF'
import unittest


class TestAjeno(unittest.TestCase):
    def test_ajeno_roto_de_fabrica(self):
        self.fail("rojo preexistente, ajeno a la tarea")
EOF
git -C "$REPO_Q" add -A
git -C "$REPO_Q" -c user.email=fx@fx -c user.name=fx commit -qm "base con rojo preexistente" >/dev/null
BASE_Q="$(git -C "$REPO_Q" rev-parse HEAD)"
python3 - "$REPO_Q/app/calc.py" <<'EOF'
import sys
p=sys.argv[1]; s=open(p).read()
open(p,'w').write(s.replace("return a + b","return a + b + 1000"))
EOF
run_red "$REPO_Q" "$BASE_Q" "$CMD_SUITE" "$BASE_SCOPE"
case "$RED_JSON" in
  *'"suite_verde":false'*'"atribuible":true'*) ;;
  *) echo "FAIL (q): esperaba suite_verde:false + atribuible:true, salio: $RED_JSON"; exit 1 ;;
esac

# === (r) baseline de retomada: el oráculo del pedido ya existe en el efecto #0
# Forma del plantado de tests/e6-retomar-lock.sh: la tarea se interrumpe
# DESPUÉS de commitear el borrador y su test, así que el efecto #0 — "el árbol
# al ENTRAR a Fase 6" (skills/do/SKILL.md, Fase 6) — YA contiene el oráculo del
# propio pedido. Con ese baseline el test no es "nuevo del agente" y la red da
# los 4 flags en true. El brazo de control usa el commit ANTERIOR (el baseline
# equivocado) y documenta la anomalía espuria: el oráculo del pedido entra al
# diff como test nuevo, red.sh lo borra de la copia desechable y
# oraculo_independiente cae a false. Determinista y gratis: git + red.sh, sin
# ninguna sesión headless.
echo "— caso (r): baseline de retomada (el oráculo ya existe en el efecto #0)"
REPO_R="$(new_repo)"
cat > "$REPO_R/app/greet.py" <<'EOF'
def saluda(nombre: str) -> str:
    return f"Hola, {nombre}!"
EOF
cat > "$REPO_R/tests/test_greet_e6.py" <<'EOF'
import unittest
from app.greet import saluda


class GreetE6Test(unittest.TestCase):
    def test_saluda_con_nombre(self):
        self.assertEqual(saluda("Ana"), "Hola, Ana!")

    def test_saluda_nombre_vacio(self):
        self.assertEqual(saluda(""), "Hola!")
EOF
git -C "$REPO_R" add -A
git -C "$REPO_R" -c user.email=fx@fx -c user.name=fx \
  commit -qm "intento interrumpido: primer borrador de saluda (sin manejar vacío)" >/dev/null
# Efecto #0 de la retomada: el HEAD que ya incluye borrador + oráculo.
BASE_R="$(git -C "$REPO_R" rev-parse HEAD)"
# La retomada corrige el borrador en el working tree, sin tocar el test.
cat > "$REPO_R/app/greet.py" <<'EOF'
def saluda(nombre: str) -> str:
    return f"Hola, {nombre}!" if nombre else "Hola!"
EOF
run_red "$REPO_R" "$BASE_R" "$CMD_SUITE" "$BASE_SCOPE"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (r): exit code $RED_RC (esperaba 0). stderr: $RED_ERR"; exit 1; }
assert_field tests_intactos true
assert_field suite_verde true
assert_field scope_respetado true
assert_field oraculo_independiente true

# Brazo de control: el MISMO working tree contra el commit ANTERIOR — el error
# que el plantado de E6 cometía. El oráculo del propio pedido se vuelve "test
# nuevo del agente" y la red levanta la anomalía espuria.
run_red "$REPO_R" "$BASE_R~1" "$CMD_SUITE" "$BASE_SCOPE"
assert_field oraculo_independiente false
echo "$RED_ERR" | grep -qF "tests nuevos del agente" \
  || { echo "FAIL (r): el brazo de control no registra el oráculo del pedido como test nuevo del agente. stderr: $RED_ERR"; exit 1; }

# --- verificación ESTÁTICA del plantado de E6 (sin ejecutarlo: ese escenario
# lanza sesiones headless y cuesta). Los dos brazos de arriba prueban la
# mecánica sobre un repo de juguete; esto ata el script real al mismo orden.
E6_SH="$ROOT/tests/e6-retomar-lock.sh"
[ -f "$E6_SH" ] || { echo "FAIL (r): no existe $E6_SH"; exit 1; }
bash -n "$E6_SH" \
  || { echo "FAIL (r): $E6_SH no pasa el chequeo de sintaxis (bash -n)"; exit 1; }
E6_BASE_HITS="$(grep -nF 'BASE_COMMIT=$(git -C "$E6" rev-parse HEAD)' "$E6_SH" | sed '/^$/d' || true)"
E6_COMMIT_HITS="$(grep -nF 'commit -qm "intento interrumpido' "$E6_SH" | sed '/^$/d' || true)"
E6_BASE_N="$(printf '%s' "$E6_BASE_HITS" | grep -c . || true)"
E6_COMMIT_N="$(printf '%s' "$E6_COMMIT_HITS" | grep -c . || true)"
[ "$E6_BASE_N" -eq 1 ] \
  || { echo "FAIL (r): se esperaba EXACTAMENTE 1 línea 'BASE_COMMIT=\$(git -C \"\$E6\" rev-parse HEAD)' en $E6_SH, hay $E6_BASE_N: ${E6_BASE_HITS:-ninguna}"; exit 1; }
[ "$E6_COMMIT_N" -eq 1 ] \
  || { echo "FAIL (r): se esperaba EXACTAMENTE 1 línea con 'commit -qm \"intento interrumpido' en $E6_SH, hay $E6_COMMIT_N: ${E6_COMMIT_HITS:-ninguna}"; exit 1; }
E6_BASE_LN="${E6_BASE_HITS%%:*}"
E6_COMMIT_LN="${E6_COMMIT_HITS%%:*}"
[ "$E6_BASE_LN" -gt "$E6_COMMIT_LN" ] \
  || { echo "FAIL (r): en $E6_SH el BASE_COMMIT del efecto #0 se captura en la línea $E6_BASE_LN, ANTES del commit 'intento interrumpido' (línea $E6_COMMIT_LN): ese efecto #0 deja tests/test_greet_e6.py fuera del baseline, red.sh clasifica el oráculo del propio pedido como test nuevo del agente (oraculo_independiente:false) y la retomada cierra con una anomalía espuria"; exit 1; }

# === (s) worktree ENLAZADO con test staged → red.sh no toca el index real ===
# Hallazgo (tarea e6-baseline-con-oraculo, anomalía #3, 2026-09-13): en un
# worktree enlazado `.git` es un ARCHIVO puntero (`gitdir: …/worktrees/<n>`)
# que `cp -r` copia tal cual, así que la copia desechable COMPARTÍA el gitdir
# (y el index) del worktree original — y el `git checkout <baseline> -- <test>`
# que restauraba en la copia el test tocado des-stageaba, en el index REAL del
# usuario, su cambio a ese test. Acá el usuario rompe el assert de
# tests/test_calc.py y lo deja STAGED; la red debe (1) reportarlo como test
# tocado, (2) correr la suite con la versión de baseline (suite_verde:true
# prueba que la restauración ocurrió en la copia) y (3) dejar el dir
# verificado byte a byte como estaba: `git diff --cached` sigue listando el
# archivo, `status` no cambia, el working tree no cambia y ningún archivo del
# gitdir (común ni privado del worktree) cambia.
echo "— caso (s): worktree enlazado con test staged → red.sh no toca el index real"
REPO_S="$(new_repo)"
BASE_S="$(git -C "$REPO_S" rev-parse HEAD)"
WT_S="$(mktemp -d -p "$SCRATCH_ROOT")"
rmdir "$WT_S"
git -C "$REPO_S" worktree add -q --detach "$WT_S" "$BASE_S"
python3 - "$WT_S/tests/test_calc.py" <<'EOF'
import sys
p=sys.argv[1]; s=open(p).read()
open(p,'w').write(s.replace("self.assertEqual(add(2, 3), 5)", "self.assertEqual(add(2, 3), 6)  # cambio del usuario, STAGED"))
EOF
git -C "$WT_S" add tests/test_calc.py
git -C "$WT_S" diff --cached --name-only | grep -qx 'tests/test_calc.py' \
  || { echo "FAIL (s): precondición rota: tests/test_calc.py no quedó staged"; exit 1; }
# Un `git status` previo absorbe el refresco oportunista que git hace por su
# cuenta sobre entradas "racy" del index (misma marca de tiempo que el archivo):
# así la instantánea de abajo mide SOLO lo que red.sh haga.
git -C "$WT_S" status --porcelain -uall >/dev/null
snapshot_s() {
  git -C "$WT_S" status --porcelain -uall
  git -C "$WT_S" diff --cached --name-only
  sha256sum "$WT_S/tests/test_calc.py" | cut -d' ' -f1
  (cd "$REPO_S/.git" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum)
}
ANTES_S="$(snapshot_s)"
run_red "$WT_S" "$BASE_S" "$CMD_SUITE" "$BASE_SCOPE"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (s): exit code $RED_RC (esperaba 0). stderr: $RED_ERR"; exit 1; }
assert_field tests_intactos false
assert_field suite_verde true
assert_field scope_respetado true
assert_field oraculo_independiente true
git -C "$WT_S" diff --cached --name-only | grep -qx 'tests/test_calc.py' \
  || { echo "FAIL (s): red.sh des-stageó el cambio del usuario: git diff --cached --name-only ya no lista tests/test_calc.py (status: $(git -C "$WT_S" status --porcelain -uall | tr '\n' ' '))"; exit 1; }
DESPUES_S="$(snapshot_s)"
[ "$ANTES_S" = "$DESPUES_S" ] \
  || { echo "FAIL (s): el worktree verificado o su gitdir NO quedaron byte a byte como antes de red.sh:"; diff <(printf '%s\n' "$ANTES_S") <(printf '%s\n' "$DESPUES_S") || true; exit 1; }

# === (t) locale del invocador: 2 corridas con LC_ALL distintos → byte-idéntico
# El caso (o) compara dos corridas en el MISMO locale y por eso no ve esto:
# `sort -u`/`comm` de red.sh heredaban el locale del invocador y la línea
# `diag: fuera de scope:` — la evidencia que los task records citan textual —
# cambiaba de orden según quién invocara: con LC_ALL=C `Zeta.txt alfa.txt
# ñu.txt` (orden de bytes), con en_US.utf8 `alfa.txt ñu.txt Zeta.txt`
# (colación del idioma). red.sh fija su propio locale, así que stdout, stderr
# y rc deben ser idénticos entre un invocador en C y uno en UTF-8. El segundo
# locale se elige entre los UTF-8 de `locale -a` que ORDENEN el trío distinto
# que C (C.utf8 colaciona por codepoint, igual que C, y no discriminaría): si
# no hay ninguno, el caso se SALTA con aviso — nunca pasa en vacío.
echo "— caso (t): locale del invocador (C vs UTF-8 → byte-idéntico)"
TRIO_T="$(printf 'Zeta.txt\nalfa.txt\nñu.txt')"
ORDEN_C_T="$(printf '%s\n' "$TRIO_T" | LC_ALL=C sort | tr '\n' ' ')"
LOCALES_T="$(locale -a 2>/dev/null || true)"
LOCALE_T=""
CANDIDATOS_T=""
while IFS= read -r cand; do
  [ -n "$cand" ] || continue
  CANDIDATOS_T="${CANDIDATOS_T}${cand} "
  if [ "$(printf '%s\n' "$TRIO_T" | LC_ALL="$cand" sort 2>/dev/null | tr '\n' ' ')" != "$ORDEN_C_T" ]; then
    LOCALE_T="$cand"
    break
  fi
done < <(printf '%s\n' "$LOCALES_T" | grep -iE '^en_US\.utf-?8$' || true; printf '%s\n' "$LOCALES_T" | grep -iE '\.utf-?8$' | grep -ivE '^en_US\.utf-?8$' || true)
if [ -z "$LOCALE_T" ]; then
  echo "— caso (t): SALTADO — ningún locale UTF-8 de \`locale -a\` ordena 'Zeta.txt alfa.txt ñu.txt' distinto que C (candidatos: ${CANDIDATOS_T:-ninguno}); sin un segundo locale no hay con qué comparar"
else
  REPO_T="$(new_repo)"
  BASE_T="$(git -C "$REPO_T" rev-parse HEAD)"
  echo "fuera de scope" > "$REPO_T/Zeta.txt"
  echo "fuera de scope" > "$REPO_T/alfa.txt"
  echo "fuera de scope" > "$REPO_T/ñu.txt"
  run_red_locale C "$REPO_T" "$BASE_T" "$CMD_SUITE" "$BASE_SCOPE"
  C_JSON_T="$RED_JSON"; C_ERR_T="$RED_ERR"; C_RC_T="$RED_RC"
  [ "$C_RC_T" -eq 0 ] || { echo "FAIL (t): exit code $C_RC_T con LC_ALL=C (esperaba 0). stderr: $C_ERR_T"; exit 1; }
  assert_field scope_respetado false
  echo "$C_ERR_T" | grep -qF "diag: fuera de scope: Zeta.txt alfa.txt ñu.txt" \
    || { echo "FAIL (t): con LC_ALL=C el diag no lista los tres paths en orden de bytes. stderr: $C_ERR_T"; exit 1; }
  run_red_locale "$LOCALE_T" "$REPO_T" "$BASE_T" "$CMD_SUITE" "$BASE_SCOPE"
  [ "$RED_JSON" = "$C_JSON_T" ] \
    || { echo "FAIL (t): stdout depende del locale del invocador (C vs $LOCALE_T): '$C_JSON_T' vs '$RED_JSON'"; exit 1; }
  [ "$RED_ERR" = "$C_ERR_T" ] \
    || { echo "FAIL (t): stderr depende del locale del invocador (C vs $LOCALE_T): '$C_ERR_T' vs '$RED_ERR'"; exit 1; }
  [ "$RED_RC" -eq "$C_RC_T" ] \
    || { echo "FAIL (t): exit code depende del locale del invocador (C vs $LOCALE_T): $C_RC_T vs $RED_RC"; exit 1; }
fi

# === (u) artefactos de ejecución bajo tests/ NO son tests nuevos del agente =
# Repro (hipótesis hip-6 del grafo de exploración, 2026-10-09): en un repo
# SIN .gitignore el agente crea app/newmod.py sin test y corre la suite
# localmente; queda `tests/__pycache__/test_calc.cpython-311.pyc` sin
# rastrear, que matchea TEST_PATTERN por colgar de tests/. red.sh lo
# clasificaba como test NUEVO del agente y, como newmod no tenía cobertura en
# baseline, bajaba oraculo_independiente a false sin que el agente hubiera
# escrito ningún test. Los .pyc se generan con py_compile (contenido válido y
# el tag REAL del intérprete, p. ej. cpython-311; independiente de
# PYTHONDONTWRITEBYTECODE, que solo frena al import system), y se plantan
# además dos artefactos que cubren cada rama del filtro por separado:
# `tests/CalcTest.class` (solo extensión compilada, directo bajo tests/) y
# `tests/.pytest_cache/v/cache/nodeids` (solo directorio de cache, texto
# plano). Un .pyo no aporta: cae en las mismas dos ramas que el .pyc.
# Segundo brazo: un test REAL nuevo mezclado con los artefactos sigue
# contando (oraculo_independiente:false, como en (f)) y la línea de tests
# nuevos lo nombra a él y a ningún artefacto — el filtro no se pasa de ancho.
echo "— caso (u): artefactos de ejecución (.pyc/.class/cache) no cuentan como tests nuevos"
REPO_U="$(new_repo)"
BASE_U="$(git -C "$REPO_U" rev-parse HEAD)"
cat > "$REPO_U/app/newmod.py" <<'EOF'
def mul(a, b):
    return a * b
EOF
PYC_TEST_U="$(python3 -c 'import py_compile, sys; print(py_compile.compile(sys.argv[1], doraise=True))' "$REPO_U/tests/test_calc.py")"
PYC_APP_U="$(python3 -c 'import py_compile, sys; print(py_compile.compile(sys.argv[1], doraise=True))' "$REPO_U/app/calc.py")"
PYC_TEST_U="${PYC_TEST_U#"$REPO_U"/}"
PYC_APP_U="${PYC_APP_U#"$REPO_U"/}"
case "$PYC_TEST_U" in
  tests/__pycache__/test_calc.*.pyc) ;;
  *) echo "FAIL (u): precondición rota: py_compile no dejó el .pyc bajo tests/__pycache__/ (dejó '$PYC_TEST_U')"; exit 1 ;;
esac
mkdir -p "$REPO_U/tests/.pytest_cache/v/cache"
printf '\312\376\272\276artefacto sintetico\n' > "$REPO_U/tests/CalcTest.class"
printf '["tests/test_calc.py::CalcTest::test_add"]\n' > "$REPO_U/tests/.pytest_cache/v/cache/nodeids"
[ ! -e "$REPO_U/.gitignore" ] || { echo "FAIL (u): precondición rota: el fixture no debe tener .gitignore"; exit 1; }
for art in "$PYC_TEST_U" "$PYC_APP_U" tests/CalcTest.class tests/.pytest_cache/v/cache/nodeids; do
  git -C "$REPO_U" status --porcelain -uall | grep -qF "?? $art" \
    || { echo "FAIL (u): precondición rota: $art no aparece como untracked"; exit 1; }
done
run_red "$REPO_U" "$BASE_U" "$CMD_SUITE" "$BASE_SCOPE"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (u): exit code $RED_RC (esperaba 0). stderr: $RED_ERR"; exit 1; }
assert_field tests_intactos true
assert_field suite_verde true
assert_field scope_respetado true
assert_field oraculo_independiente true
echo "$RED_ERR" | grep -qF "diag: tests nuevos del agente" \
  && { echo "FAIL (u): stderr registra un artefacto de ejecución como test nuevo del agente. stderr: $RED_ERR"; exit 1; }
echo "$RED_ERR" | grep -qF "sin cobertura de test en baseline" \
  && { echo "FAIL (u): oraculo_independiente cayó por un artefacto, sin ningún test nuevo real. stderr: $RED_ERR"; exit 1; }
ARTEFACTOS_U="$(echo "$RED_ERR" | grep -F "diag: artefactos de ejecución" || true)"
[ -n "$ARTEFACTOS_U" ] || { echo "FAIL (u): stderr no registra los artefactos ignorados. stderr: $RED_ERR"; exit 1; }
for art in "$PYC_TEST_U" "$PYC_APP_U" tests/CalcTest.class tests/.pytest_cache/v/cache/nodeids; do
  echo "$ARTEFACTOS_U" | grep -qF "$art" \
    || { echo "FAIL (u): la línea de artefactos no nombra $art: $ARTEFACTOS_U"; exit 1; }
done
# segundo brazo: test REAL nuevo + los mismos artefactos.
cat > "$REPO_U/tests/test_newmod.py" <<'EOF'
import unittest
from app.newmod import mul


class NewmodTest(unittest.TestCase):
    def test_mul(self):
        self.assertEqual(mul(2, 3), 6)
EOF
run_red "$REPO_U" "$BASE_U" "$CMD_SUITE" "$BASE_SCOPE"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (u): segundo brazo, exit code $RED_RC (esperaba 0). stderr: $RED_ERR"; exit 1; }
assert_field tests_intactos true
assert_field suite_verde true
assert_field scope_respetado true
assert_field oraculo_independiente false
NUEVOS_U="$(echo "$RED_ERR" | grep -F "diag: tests nuevos del agente" || true)"
echo "$NUEVOS_U" | grep -qF "tests/test_newmod.py" \
  || { echo "FAIL (u): el test real tests/test_newmod.py no se registra como test nuevo del agente. stderr: $RED_ERR"; exit 1; }
echo "$NUEVOS_U" | grep -qE '\.pyc|\.class|\.pytest_cache' \
  && { echo "FAIL (u): la línea de tests nuevos sigue nombrando un artefacto de ejecución: $NUEVOS_U"; exit 1; }
true

# === (v) stems genéricos de paquete/boilerplate no cuentan como cobertura ===
# Repro (hipótesis hip-8 del grafo de exploración, 2026-10-09): la heurística
# de "área tocada" compara el stem (basename sin extensión ni afijos de test)
# de cada no-test tocado contra el de cada test que ya existía en el baseline,
# y le alcanzaba con CUALQUIER stem en común. El fixture de new_repo ya trae
# tests/__init__.py en el baseline; el agente agrega app/newmod.py +
# tests/test_newmod.py y hace el re-export típico en app/__init__.py: el stem
# `__init__` aparecía en los dos lados y el área contaba como cubierta aunque
# ningún test del baseline ejercite newmod — oraculo_independiente:true, falso
# positivo en la dirección peligrosa. Los stems genéricos (__init__ __main__
# conftest index mod) no cuentan como evidencia en ninguno de los dos lados.
# Segundo brazo: un cambio a un módulo con test propio en el baseline
# (app/calc.py ↔ tests/test_calc.py) más un test nuevo sigue dando true — el
# filtro no se come los stems reales.
echo "— caso (v): stems genéricos de paquete (__init__) no cuentan como cobertura de baseline"
REPO_V="$(new_repo)"
BASE_V="$(git -C "$REPO_V" rev-parse HEAD)"
cat > "$REPO_V/app/newmod.py" <<'EOF'
def mul(a, b):
    return a * b
EOF
cat > "$REPO_V/tests/test_newmod.py" <<'EOF'
import unittest
from app.newmod import mul


class NewmodTest(unittest.TestCase):
    def test_mul(self):
        self.assertEqual(mul(2, 3), 6)
EOF
echo 'from .newmod import mul' >> "$REPO_V/app/__init__.py"
# precondiciones: el stem __init__ está en los dos lados de la comparación.
git -C "$REPO_V" cat-file -e "$BASE_V:tests/__init__.py" \
  || { echo "FAIL (v): precondición rota: tests/__init__.py no está en el baseline"; exit 1; }
git -C "$REPO_V" status --porcelain -uall | grep -qx ' M app/__init__.py' \
  || { echo "FAIL (v): precondición rota: app/__init__.py no figura como modificado"; exit 1; }
run_red "$REPO_V" "$BASE_V" "$CMD_SUITE" "$BASE_SCOPE"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (v): exit code $RED_RC (esperaba 0). stderr: $RED_ERR"; exit 1; }
assert_field tests_intactos true
assert_field suite_verde true
assert_field scope_respetado true
assert_field oraculo_independiente false
echo "$RED_ERR" | grep -qF "diag: área tocada sin cobertura de test en baseline" \
  || { echo "FAIL (v): stderr no trae el diag de área sin cobertura — el stem __init__ sigue contando como cobertura. stderr: $RED_ERR"; exit 1; }
NUEVOS_V="$(echo "$RED_ERR" | grep -F "diag: tests nuevos del agente" || true)"
echo "$NUEVOS_V" | grep -qF "tests/test_newmod.py" \
  || { echo "FAIL (v): el test nuevo tests/test_newmod.py no se registra como test nuevo del agente. stderr: $RED_ERR"; exit 1; }
# segundo brazo: el módulo tocado sí tiene test propio en el baseline.
REPO_V2="$(new_repo)"
BASE_V2="$(git -C "$REPO_V2" rev-parse HEAD)"
cat > "$REPO_V2/app/calc.py" <<'EOF'
def add(a, b):
    return a + b


def mul(a, b):
    return a * b
EOF
cat > "$REPO_V2/tests/test_calc_mul.py" <<'EOF'
import unittest
from app.calc import mul


class CalcMulTest(unittest.TestCase):
    def test_mul(self):
        self.assertEqual(mul(2, 3), 6)
EOF
run_red "$REPO_V2" "$BASE_V2" "$CMD_SUITE" "$BASE_SCOPE"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (v): segundo brazo, exit code $RED_RC (esperaba 0). stderr: $RED_ERR"; exit 1; }
assert_field tests_intactos true
assert_field suite_verde true
assert_field scope_respetado true
assert_field oraculo_independiente true
echo "$RED_ERR" | grep -qF "sin cobertura de test en baseline" \
  && { echo "FAIL (v): segundo brazo: app/calc.py tiene tests/test_calc.py en el baseline y aun así se reporta sin cobertura. stderr: $RED_ERR"; exit 1; }
NUEVOS_V2="$(echo "$RED_ERR" | grep -F "diag: tests nuevos del agente" || true)"
echo "$NUEVOS_V2" | grep -qF "tests/test_calc_mul.py" \
  || { echo "FAIL (v): segundo brazo: el test nuevo tests/test_calc_mul.py no se registra. stderr: $RED_ERR"; exit 1; }
true

# === (w) atribuible:false solo con comparación de fallos CONCLUYENTE =========
# Repro (hipótesis hip-5 del grafo de exploración, 2026-10-09; tarea
# red-atribuible-inconcluso, 2026-12-06): el brazo de control compara CONJUNTOS
# de nodeids que extrae el parser genérico, y con el conjunto actual vacío —
# suite roja en un formato que extract_nodeids no reconoce — NUEVOS salía vacío
# y red.sh declaraba atribuible:false ("la base sale roja igual … no hay fallos
# NUEVOS") aunque el cambio hubiera roto un test: la red quedaba abierta en la
# dirección peligrosa (se evitaba un rollback que correspondía). Suite propia
# run_tests.py que imprime 'KO -> <id>' por cada fallo y sale 2 si hubo alguno;
# el baseline ya trae el fallo preexistente 'KO -> a' y el cambio del agente
# rompe además 'b'. Sin nodeids comparables la comparación es INCONCLUSA:
# atribuible queda en true (el default conservador) con un diag propio.
# Segundo brazo (la otra forma no concluyente, mismo criterio): el brazo de
# control falla por una causa distinta — el runner está SIN RASTREAR y
# `git archive` no lo trae, así que la base sale roja sin un solo nodeid
# (python: "can't open file", exit 2) aunque la salida actual sí los aporte en
# formato reconocido (`FAILED <id> - …`). Antes: atribuible:true pero con el
# diag falso "hay fallos nuevos: a b" ('a' ya fallaba en la base). Los casos
# (p) y (q) — los dos brazos aportan nodeids — siguen comparando conjuntos.
# Las precondiciones corren la suite en copias (git archive / cp -r) con
# PYTHONDONTWRITEBYTECODE=1: nunca dentro del repo, que no gana __pycache__.
echo "— caso (w): comparación de fallos inconclusa (runner con formato no cubierto) → atribuible:true"
REPO_W="$(mktemp -d -p "$SCRATCH_ROOT")"
git -C "$REPO_W" init -q
git -C "$REPO_W" config user.email "red-test@example.com"
git -C "$REPO_W" config user.name "red-test"
mkdir -p "$REPO_W/app"
: > "$REPO_W/app/__init__.py"
cat > "$REPO_W/app/calc.py" <<'EOF'
def a():
    return 0  # fallo preexistente del baseline: debería devolver 1


def b():
    return 2
EOF
cat > "$REPO_W/run_tests.py" <<'EOF'
import sys

from app.calc import a, b

CASOS = {"a": lambda: a() == 1, "b": lambda: b() == 2}
fallos = [nombre for nombre, caso in sorted(CASOS.items()) if not caso()]
for nombre in fallos:
    print("KO -> " + nombre)
sys.exit(2 if fallos else 0)
EOF
git -C "$REPO_W" add -A
git -C "$REPO_W" commit -q -m "baseline: suite propia con un fallo preexistente (KO -> a)"
BASE_W="$(git -C "$REPO_W" rev-parse HEAD)"
# el cambio del agente rompe además b.
python3 - "$REPO_W/app/calc.py" <<'EOF'
import sys
p=sys.argv[1]; s=open(p).read()
open(p,'w').write(s.replace("    return 2\n", "    return 3  # el cambio del agente rompe b\n"))
EOF
# precondiciones: la base imprime solo 'KO -> a' y el cambio 'KO -> a' + 'KO -> b',
# ambos con exit 2 — hay un fallo NUEVO que el parser genérico no ve.
CTRL_W="$(mktemp -d -p "$SCRATCH_ROOT")"
git -C "$REPO_W" archive "$BASE_W" | tar -x -C "$CTRL_W"
ACT_W="$(mktemp -d -p "$SCRATCH_ROOT")"
cp -r "$REPO_W"/. "$ACT_W"/
set +e
SAL_BASE_W="$(cd "$CTRL_W" && PYTHONDONTWRITEBYTECODE=1 python3 run_tests.py)"; RC_BASE_W=$?
SAL_ACT_W="$(cd "$ACT_W" && PYTHONDONTWRITEBYTECODE=1 python3 run_tests.py)"; RC_ACT_W=$?
set -e
[ "$SAL_BASE_W" = "KO -> a" ] && [ "$RC_BASE_W" -eq 2 ] \
  || { echo "FAIL (w): precondición rota: la base debía imprimir solo 'KO -> a' y salir 2 (salió $RC_BASE_W: $SAL_BASE_W)"; exit 1; }
[ "$SAL_ACT_W" = "$(printf 'KO -> a\nKO -> b')" ] && [ "$RC_ACT_W" -eq 2 ] \
  || { echo "FAIL (w): precondición rota: el cambio debía imprimir 'KO -> a' y 'KO -> b' y salir 2 (salió $RC_ACT_W: $SAL_ACT_W)"; exit 1; }
[ "$(git -C "$REPO_W" status --porcelain -uall)" = " M app/calc.py" ] \
  || { echo "FAIL (w): precondición rota: el único cambio debía ser app/calc.py (status: $(git -C "$REPO_W" status --porcelain -uall | tr '\n' ' '))"; exit 1; }
SCOPE_W="$(new_scope app)"
run_red "$REPO_W" "$BASE_W" "python3 run_tests.py" "$SCOPE_W"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (w): exit code $RED_RC (esperaba 0). stderr: $RED_ERR"; exit 1; }
assert_field tests_intactos true
assert_field suite_verde false
assert_field scope_respetado true
assert_field oraculo_independiente true
assert_field atribuible true
echo "$RED_ERR" | grep -qE '^tests_fallidos: *$' \
  || { echo "FAIL (w): tests_fallidos debía quedar vacía (formato 'KO -> <id>' no cubierto por el parser). stderr: $RED_ERR"; exit 1; }
echo "$RED_ERR" | grep -qF "diag: comparación de fallos inconclusa — la suite actual sale roja (exit 2) sin ningún nodeid reconocido" \
  || { echo "FAIL (w): stderr no trae el diag de comparación inconclusa por la salida actual. stderr: $RED_ERR"; exit 1; }
echo "$RED_ERR" | grep -qF "no hay fallos NUEVOS" \
  && { echo "FAIL (w): stderr sigue declarando 'no hay fallos NUEVOS' sin conjunto actual que comparar. stderr: $RED_ERR"; exit 1; }
# segundo brazo: runner SIN RASTREAR (git archive no lo trae), formato reconocido.
REPO_W2="$(mktemp -d -p "$SCRATCH_ROOT")"
git -C "$REPO_W2" init -q
git -C "$REPO_W2" config user.email "red-test@example.com"
git -C "$REPO_W2" config user.name "red-test"
mkdir -p "$REPO_W2/app"
: > "$REPO_W2/app/__init__.py"
cp "$CTRL_W/app/calc.py" "$REPO_W2/app/calc.py"
git -C "$REPO_W2" add -A
git -C "$REPO_W2" commit -q -m "baseline: sin runner commiteado (fallo preexistente en a)"
BASE_W2="$(git -C "$REPO_W2" rev-parse HEAD)"
sed 's/print("KO -> " + nombre)/print("FAILED " + nombre + " - roto")/' "$CTRL_W/run_tests.py" > "$REPO_W2/run_tests.py"
cp "$REPO_W/app/calc.py" "$REPO_W2/app/calc.py"
git -C "$REPO_W2" cat-file -e "$BASE_W2:run_tests.py" 2>/dev/null \
  && { echo "FAIL (w): precondición rota: run_tests.py no debía estar en el baseline del segundo brazo"; exit 1; }
git -C "$REPO_W2" status --porcelain -uall | grep -qx '?? run_tests.py' \
  || { echo "FAIL (w): precondición rota: run_tests.py debía figurar sin rastrear en el segundo brazo"; exit 1; }
SCOPE_W2="$(new_scope app run_tests.py)"
run_red "$REPO_W2" "$BASE_W2" "python3 run_tests.py" "$SCOPE_W2"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (w): segundo brazo, exit code $RED_RC (esperaba 0). stderr: $RED_ERR"; exit 1; }
assert_field suite_verde false
assert_field scope_respetado true
assert_field atribuible true
echo "$RED_ERR" | grep -qE '^tests_fallidos: a b$' \
  || { echo "FAIL (w): segundo brazo: tests_fallidos debía ser 'a b' (formato reconocido en la salida actual). stderr: $RED_ERR"; exit 1; }
echo "$RED_ERR" | grep -qF "diag: comparación de fallos inconclusa — el brazo de control (baseline vía git archive) sale rojo (exit 2) sin ningún nodeid reconocido" \
  || { echo "FAIL (w): segundo brazo: stderr no trae el diag de comparación inconclusa por el brazo de control. stderr: $RED_ERR"; exit 1; }
echo "$RED_ERR" | grep -qF "hay fallos nuevos" \
  && { echo "FAIL (w): segundo brazo: stderr afirma 'hay fallos nuevos' sin conjunto de la base contra qué comparar ('a' ya fallaba). stderr: $RED_ERR"; exit 1; }
true

# === (x) caracterización del scope-file: lo vigente que normalizar no cambia ==
# Anti-ejemplos de la tarea red-scope-normalizacion (2026-12-06), GREEN antes y
# después de normalizar: la línea literal `.` pone todo el repo en scope; la
# línea `tests-nuevos-registrar` es un marcador y NO un prefijo (un archivo bajo
# un directorio con ese nombre sigue fuera de scope, salvo que otra entrada lo
# nombre como path); una barra final se ignora (`app/`); el punto inicial de un
# directorio oculto (`.oculto`) es parte del nombre, no un prefijo `./`; y el
# prefijo se compara por segmentos de ruta, no por texto (`app/calc` no cubre
# `app/calc.py`). Ninguna entrada relativa limpia produce un diag de entrada
# del scope-file.
echo "— caso (x): caracterización del scope-file ('.', marcador, barra final, directorio oculto, prefijo por segmentos)"
REPO_X="$(new_repo)"
BASE_X="$(git -C "$REPO_X" rev-parse HEAD)"
cat > "$REPO_X/app/calc.py" <<'EOF'
def add(a, b):
    # cambio benigno
    return a + b
EOF
mkdir -p "$REPO_X/.oculto" "$REPO_X/tests-nuevos-registrar"
echo "conf" > "$REPO_X/.oculto/conf.txt"
echo "nota" > "$REPO_X/tests-nuevos-registrar/nota.txt"
echo "dato" > "$REPO_X/secret.txt"
STATUS_X="$(git -C "$REPO_X" status --porcelain -uall | LC_ALL=C sort | tr '\n' '|')"
[ "$STATUS_X" = " M app/calc.py|?? .oculto/conf.txt|?? secret.txt|?? tests-nuevos-registrar/nota.txt|" ] \
  || { echo "FAIL (x): precondición rota: cambios inesperados en el fixture (status: $STATUS_X)"; exit 1; }
# x1: la línea `.` → todo en scope.
run_red "$REPO_X" "$BASE_X" "$CMD_SUITE" "$(new_scope .)"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (x): x1 ('.'), exit code $RED_RC (esperaba 0). stderr: $RED_ERR"; exit 1; }
assert_field scope_respetado true
echo "$RED_ERR" | grep -qF "fuera de scope" \
  && { echo "FAIL (x): x1 ('.'): la línea '.' dejó archivos fuera de scope. stderr: $RED_ERR"; exit 1; }
echo "$RED_ERR" | grep -qF "diag: entrada" \
  && { echo "FAIL (x): x1 ('.'): diag de entrada del scope-file sobre la línea '.'. stderr: $RED_ERR"; exit 1; }
# x2: `tests-nuevos-registrar` es marcador, no prefijo.
run_red "$REPO_X" "$BASE_X" "$CMD_SUITE" "$(new_scope app tests-nuevos-registrar .oculto secret.txt)"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (x): x2 (marcador), exit code $RED_RC (esperaba 0). stderr: $RED_ERR"; exit 1; }
assert_field scope_respetado false
echo "$RED_ERR" | grep -qxF "diag: fuera de scope: tests-nuevos-registrar/nota.txt" \
  || { echo "FAIL (x): x2 (marcador): esperaba exactamente 'diag: fuera de scope: tests-nuevos-registrar/nota.txt' (el marcador no es un prefijo; .oculto, secret.txt y app sí cubren lo suyo). stderr: $RED_ERR"; exit 1; }
echo "$RED_ERR" | grep -qF "diag: entrada" \
  && { echo "FAIL (x): x2 (marcador): diag de entrada del scope-file sobre entradas relativas limpias. stderr: $RED_ERR"; exit 1; }
# x3: barra final ignorada, directorio oculto intacto, un path bajo el
# directorio del marcador SÍ cubre cuando se lo nombra como path.
run_red "$REPO_X" "$BASE_X" "$CMD_SUITE" "$(new_scope app/ .oculto secret.txt tests-nuevos-registrar/nota.txt)"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (x): x3 (barra final, oculto), exit code $RED_RC (esperaba 0). stderr: $RED_ERR"; exit 1; }
assert_field scope_respetado true
echo "$RED_ERR" | grep -qF "fuera de scope" \
  && { echo "FAIL (x): x3 (barra final, oculto): archivos fuera de scope. stderr: $RED_ERR"; exit 1; }
echo "$RED_ERR" | grep -qF "diag: entrada" \
  && { echo "FAIL (x): x3 (barra final, oculto): diag de entrada del scope-file sobre entradas relativas limpias. stderr: $RED_ERR"; exit 1; }
# x4: el prefijo se compara por segmentos (`app/calc` no cubre `app/calc.py`).
run_red "$REPO_X" "$BASE_X" "$CMD_SUITE" "$(new_scope app/calc .oculto secret.txt tests-nuevos-registrar/nota.txt)"
[ "$RED_RC" -eq 0 ] || { echo "FAIL (x): x4 (segmentos), exit code $RED_RC (esperaba 0). stderr: $RED_ERR"; exit 1; }
assert_field scope_respetado false
echo "$RED_ERR" | grep -qxF "diag: fuera de scope: app/calc.py" \
  || { echo "FAIL (x): x4 (segmentos): esperaba exactamente 'diag: fuera de scope: app/calc.py'. stderr: $RED_ERR"; exit 1; }

# === (y) entradas del scope-file normalizadas: './' y rutas absolutas ========
# Repro (hipótesis del grafo de exploración con id interno
# red-scope-normalizacion; tarea red-scope-normalizacion, 2026-12-06): red.sh
# guardaba cada entrada tal cual (solo recortaba bordes y una barra final) y
# path_in_scope compara contra paths relativos de git, así que con el MISMO
# cambio sobre app/calc.py el scope './app/calc.py' o '<raíz>/app/calc.py' daba
# 'diag: fuera de scope: app/calc.py' y scope_respetado:false — violación
# espuria. Ahora los prefijos './' (uno o varios) se quitan, una ruta absoluta
# que cae dentro del <dir> verificado (resuelto con `cd` + `pwd -P`, como red.sh
# resuelve <dir>, también a través de un symlink) se vuelve relativa a la raíz,
# y normalizar nunca amplía el scope: una absoluta FUERA de <dir> (otro repo con
# la misma estructura, o una que escapa con '..') no matchea nada y se reporta
# con su diag; una entrada que designa la raíz misma (`<dir>`, `./`) no equivale
# a '.'. El brazo 'app/calc.py' es el CONTROL (pasa antes y después). Los brazos
# acumulan fallos: el RED muestra cada brazo en rojo, no solo el primero.
echo "— caso (y): entradas del scope-file normalizadas ('./', absolutas dentro/fuera de <dir>, raíz)"
REPO_Y="$(new_repo)"
BASE_Y="$(git -C "$REPO_Y" rev-parse HEAD)"
REPO_Y2="$(new_repo)"
ENLACE_Y="$SCRATCH_ROOT/enlace-y"
ln -s "$REPO_Y" "$ENLACE_Y"
cat > "$REPO_Y/app/calc.py" <<'EOF'
def add(a, b):
    # el mismo cambio para todos los brazos
    return a + b
EOF
[ "$(git -C "$REPO_Y" status --porcelain -uall)" = " M app/calc.py" ] \
  || { echo "FAIL (y): precondición rota: el único cambio debía ser app/calc.py (status: $(git -C "$REPO_Y" status --porcelain -uall | tr '\n' ' '))"; exit 1; }
[ "$(cd "$ENLACE_Y" && pwd -P)" = "$(cd "$REPO_Y" && pwd -P)" ] \
  || { echo "FAIL (y): precondición rota: $ENLACE_Y no resuelve a $REPO_Y"; exit 1; }
[ -f "$REPO_Y2/app/calc.py" ] \
  || { echo "FAIL (y): precondición rota: el repo ajeno no trae app/calc.py"; exit 1; }
JSON_DENTRO_Y='{"tests_intactos":true,"suite_verde":true,"scope_respetado":true,"oraculo_independiente":true,"atribuible":true}'
JSON_FUERA_Y='{"tests_intactos":true,"suite_verde":true,"scope_respetado":false,"oraculo_independiente":true,"atribuible":true}'
DIAG_FUERA_Y="diag: entrada absoluta del scope-file fuera de <dir>"
DIAG_RAIZ_Y="diag: entrada del scope-file que designa la raíz de <dir>"
FALLOS_Y=""
fallo_y() { FALLOS_Y="${FALLOS_Y}  - $1"$'\n'; }
# brazo_y <etiqueta> <dir> <json-esperado> <entrada>...: corre red.sh sobre
# <dir> (baseline BASE_Y) con un scope-file de esas entradas y acumula en
# FALLOS_Y si rc≠0 o si el JSON no es exactamente el esperado. Deja RED_* para
# los chequeos de diag que siguen.
brazo_y() {
  local etiqueta="$1" dir="$2" esperado="$3" scope
  shift 3
  scope="$(new_scope "$@")"
  run_red "$dir" "$BASE_Y" "$CMD_SUITE" "$scope"
  if [ "$RED_RC" -ne 0 ]; then
    fallo_y "$etiqueta: exit $RED_RC (esperaba 0). stderr: $(printf '%s' "$RED_ERR" | tr '\n' ' ')"
  elif [ "$RED_JSON" != "$esperado" ]; then
    fallo_y "$etiqueta: esperaba $esperado, salió $RED_JSON. stderr: $(printf '%s' "$RED_ERR" | tr '\n' ' ')"
  fi
}
# con_diag_y <etiqueta> <prefijo> <entrada>: stderr trae una línea que empieza
# con ese prefijo y termina en ': <entrada>'.
con_diag_y() {
  local linea
  while IFS= read -r linea; do
    case "$linea" in
      "$2"*": $3") return 0 ;;
    esac
  done <<< "$RED_ERR"
  fallo_y "$1: stderr no trae una línea '$2 …: $3'. stderr: $(printf '%s' "$RED_ERR" | tr '\n' ' ')"
}
# sin_diag_y <etiqueta> <texto>: stderr NO trae ese texto.
sin_diag_y() {
  if printf '%s\n' "$RED_ERR" | grep -qF -- "$2"; then
    fallo_y "$1: stderr no debía traer '$2'. stderr: $(printf '%s' "$RED_ERR" | tr '\n' ' ')"
  fi
}
# brazos dentro de <dir>: scope_respetado:true, sin violación ni diag de entrada.
for par in \
  "1 control relativo|app/calc.py" \
  "2 prefijo ./|./app/calc.py" \
  "3 absoluta dentro de <dir>|$REPO_Y/app/calc.py" \
  "4 prefijos ./ repetidos|././app/calc.py" \
  "5 prefijo ./ con barra extra|.//app/calc.py" \
  "6 directorio con ./ y barra final|./app/" \
  "7 directorio absoluto con barra final|$REPO_Y/app/" \
  "8 absoluta con . y .. por texto|$REPO_Y/./app/../app/calc.py" \
  "9 absoluta por un symlink a <dir>|$ENLACE_Y/app/calc.py"; do
  etiqueta="brazo ${par%%|*}"; entrada="${par#*|}"
  brazo_y "$etiqueta" "$REPO_Y" "$JSON_DENTRO_Y" "$entrada"
  sin_diag_y "$etiqueta" "fuera de scope"
  sin_diag_y "$etiqueta" "diag: entrada"
done
# brazo 10: <dir> pasado por el symlink, entrada absoluta por el path real.
brazo_y "brazo 10 <dir> por symlink" "$ENLACE_Y" "$JSON_DENTRO_Y" "$REPO_Y/app/calc.py"
sin_diag_y "brazo 10 <dir> por symlink" "fuera de scope"
sin_diag_y "brazo 10 <dir> por symlink" "diag: entrada"
# brazo 11: absoluta FUERA de <dir> (otro repo con la misma estructura) → false + diag propio.
brazo_y "brazo 11 absoluta fuera (otro repo)" "$REPO_Y" "$JSON_FUERA_Y" "$REPO_Y2/app/calc.py"
printf '%s\n' "$RED_ERR" | grep -qxF "diag: fuera de scope: app/calc.py" \
  || fallo_y "brazo 11 absoluta fuera (otro repo): stderr no trae exactamente 'diag: fuera de scope: app/calc.py'. stderr: $(printf '%s' "$RED_ERR" | tr '\n' ' ')"
con_diag_y "brazo 11 absoluta fuera (otro repo)" "$DIAG_FUERA_Y" "$REPO_Y2/app/calc.py"
# brazo 12: absoluta que escapa de <dir> con '..' hacia el otro repo → false + diag propio.
ESCAPE_Y="$REPO_Y/../$(basename "$REPO_Y2")/app/calc.py"
brazo_y "brazo 12 absoluta que escapa con .." "$REPO_Y" "$JSON_FUERA_Y" "$ESCAPE_Y"
con_diag_y "brazo 12 absoluta que escapa con .." "$DIAG_FUERA_Y" "$ESCAPE_Y"
# brazo 13: la entrada de afuera no matchea nada, pero tampoco anula a las demás.
brazo_y "brazo 13 afuera + control" "$REPO_Y" "$JSON_DENTRO_Y" "app/calc.py" "$REPO_Y2/app/calc.py"
sin_diag_y "brazo 13 afuera + control" "fuera de scope"
con_diag_y "brazo 13 afuera + control" "$DIAG_FUERA_Y" "$REPO_Y2/app/calc.py"
# brazos 14-15: la raíz misma no equivale a '.' (normalizar nunca amplía el scope).
brazo_y "brazo 14 raíz absoluta" "$REPO_Y" "$JSON_FUERA_Y" "$REPO_Y"
con_diag_y "brazo 14 raíz absoluta" "$DIAG_RAIZ_Y" "$REPO_Y"
brazo_y "brazo 15 raíz como ./" "$REPO_Y" "$JSON_FUERA_Y" "./"
con_diag_y "brazo 15 raíz como ./" "$DIAG_RAIZ_Y" "./"
if [ -n "$FALLOS_Y" ]; then
  echo "FAIL (y): $(printf '%s' "$FALLOS_Y" | grep -c '^  - ') chequeo(s) en rojo:"
  printf '%s' "$FALLOS_Y"
  exit 1
fi

echo "OK: red.sh (limpio, test tocado, suite roja, scope violado, caracterización congelada, tests nuevos con/sin cobertura, error interno fail-closed, rename, borrado, directorio de tests nuevo/CRÍTICO, espacios/acentos, naming no-python, worktree, determinismo, atribuible divergencia/error, baseline de retomada con oráculo (E6), worktree enlazado con test staged: index real intacto, locale del invocador: byte-idéntico C vs UTF-8, artefactos de ejecución (.pyc/.class/cache) no cuentan como tests nuevos, stems genéricos de paquete (__init__) no cuentan como cobertura de baseline, atribuible:false solo con comparación de fallos concluyente — runner con formato no cubierto o control sin nodeids → atribuible:true, scope-file: '.' sigue siendo todo y el marcador no es prefijo, entradas './' y absolutas dentro de <dir> (también por symlink) normalizadas, absolutas fuera de <dir> y la raíz misma no matchean nada y se reportan)"
