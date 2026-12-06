#!/usr/bin/env bash
# Test de la Fase 6 (Git) de skills/init/SKILL.md y de su rama no interactiva:
#   (1) en un refresh, la decisión commitear-vs-.gitignore que .graph/decisions.md
#       ya registra se aplica sin volver a preguntar, diciendo cuál se aplicó;
#   (2) el mensaje de commit de un refresh no dice "inicial";
#   (3) el commit se limita a .graph/ con pathspec: un cambio ajeno que el
#       usuario tenga en stage queda en stage, sin commitear.
# La propiedad (3) se verifica EJECUTANDO el comando exacto que prescribe la
# Fase 6 — extraído del SKILL.md por este test, nunca copiado a mano — en repos
# temporales fuera del árbol. Solo bash + coreutils + git; no corre claude ni
# consume tokens.
set -euo pipefail
export LC_ALL=C
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

SKILL_INIT="$ROOT/skills/init/SKILL.md"

# Los casos se acumulan: un pedido de varias piezas tiene que mostrar TODAS las
# que fallan, no solo la primera. `aborta` queda para lo que impide seguir.
FALLAS=0
fail() { echo "FAIL $1: $2"; FALLAS=$((FALLAS + 1)); }
aborta() { echo "FAIL $1: $2"; exit 1; }

[ -f "$SKILL_INIT" ] || aborta 0 "falta el archivo $SKILL_INIT (raíz detectada: $ROOT)"
command -v git >/dev/null 2>&1 || aborta 0 "falta git en el PATH"
case "$TMP/" in "$ROOT"/*) aborta 0 "el temporal $TMP cae dentro del árbol del repo";; esac

# Git aislado: ni la config global/sistema del que corre el test (firma de
# commits, hooksPath, plantillas) ni un GIT_DIR heredado pueden cambiar el veredicto.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES
: > "$TMP/gitconfig"
export GIT_CONFIG_GLOBAL="$TMP/gitconfig" GIT_CONFIG_NOSYSTEM=1

# Extrae una sección markdown: desde el primer heading `## ` cuyo texto empieza con
# <prefijo> hasta el siguiente heading `## ` (exclusivo). Misma función que
# tests/test-init-docs.sh.
extrae_seccion() { # <archivo> <prefijo-del-heading>
  awk -v p="$2" '
    /^## / { if (dentro) exit; dentro = (index($0, p) == 1); next }
    dentro { print }
  ' "$1"
}

# Extrae un párrafo: desde la primera línea que empieza con <prefijo> hasta la
# siguiente línea en blanco (exclusiva), unido en UNA línea — la prosa corta
# renglones donde quiere, y las aserciones no deben depender de dónde.
extrae_parrafo() { # <archivo> <prefijo-de-la-línea>
  awk -v p="$2" '
    !dentro && index($0, p) == 1 { dentro = 1 }
    dentro && /^[[:space:]]*$/ { exit }
    dentro { printf "%s ", $0 }
  ' "$1"
}

extrae_seccion "$SKILL_INIT" '## Fase 6' > "$TMP/fase6.txt"
extrae_parrafo "$SKILL_INIT" '**Modo no interactivo**' > "$TMP/noint.txt"
extrae_parrafo "$TMP/fase6.txt" '**Refresh' > "$TMP/refresh.txt"

# Los comandos de commit que prescribe la Fase 6: todo span de código inline que
# contenga a la vez `git add` y `git commit` (la cadena completa, tal cual se
# ejecutaría). Una mención suelta en prosa — `git commit -a` — no es un comando
# prescrito y no se extrae. Etiqueta: `refresh` si el renglón del comando dice
# refresh; si no, `arranque`. Salida: <etiqueta>\t<comando>, uno por renglón.
awk '
  {
    renglon = $0; resto = $0
    while (match(resto, /`[^`]*`/)) {
      span = substr(resto, RSTART + 1, RLENGTH - 2)
      resto = substr(resto, RSTART + RLENGTH)
      if (index(span, "git add") && index(span, "git commit")) {
        etiqueta = (tolower(renglon) ~ /refresh/) ? "refresh" : "arranque"
        print etiqueta "\t" span
      }
    }
  }
' "$TMP/fase6.txt" > "$TMP/comandos.tsv"

mensaje_de() { # <comando> → el texto de su -m "..."
  printf '%s\n' "$1" | sed -n 's/.*-m "\([^"]*\)".*/\1/p'
}

# ---------------------------------------------------------------------------
# Caso 1 — caracterización (anti-ejemplos): lo que la Fase 6 y la rama no
# interactiva ya decían, y que el pedido NO cambia ni puede truncar.
[ -s "$TMP/fase6.txt" ] || aborta 1 "skills/init/SKILL.md no tiene una sección '## Fase 6' con contenido"
for s in 'AskUserQuestion' '.gitignore' 'decisions.md' 'recomendado' 'En repos sin git' 'GRAPH: base de conocimiento inicial'; do
  grep -qF -- "$s" "$TMP/fase6.txt" || fail 1 "la Fase 6 de skills/init/SKILL.md perdió '$s'"
done
[ -s "$TMP/noint.txt" ] || aborta 1 "skills/init/SKILL.md no tiene el párrafo '**Modo no interactivo**'"
for s in 'en fase 5 imprime el resumen sin esperar correcciones' 'default (commitear `.graph/`)' 'decisions.md'; do
  grep -qF -- "$s" "$TMP/noint.txt" || fail 1 "el párrafo '**Modo no interactivo**' perdió '$s'"
done
N_CMD=$(wc -l < "$TMP/comandos.tsv")
[ "$N_CMD" -ge 1 ] || aborta 1 "la Fase 6 no prescribe ningún comando de commit (span con 'git add' y 'git commit')"

# ---------------------------------------------------------------------------
# Caso 2 — (3) ejecutable: cada comando prescrito, corrido TAL CUAL en un repo
# temporal con cambios ajenos del usuario (uno en stage, uno sin stage, uno sin
# rastrear), commitea solo .graph/ y deja lo ajeno exactamente como estaba.
# Se corre en los dos escenarios — arranque (.graph/ nuevo, sin rastrear) y
# refresh (.graph/ ya rastreado: modificado, nuevo y borrado) — porque la
# propiedad no depende de qué mensaje lleve el commit.
prepara_repo() { # <dir> <arranque|refresh>
  local d="$1"
  git -c init.defaultBranch=main init -q "$d"
  git -C "$d" config user.name 'test-init-git'
  git -C "$d" config user.email 'test-init-git@ejemplo.invalid'
  mkdir -p "$d/src"
  printf 'uno\n' > "$d/src/x.js"
  printf 'leeme\n' > "$d/README.md"
  if [ "$2" = refresh ]; then
    mkdir -p "$d/.graph"
    printf '# INDEX\n' > "$d/.graph/INDEX.md"
    printf 'viejo\n' > "$d/.graph/viejo.md"
  fi
  git -C "$d" add -A
  git -C "$d" commit -q -m base
  # Lo ajeno: el usuario tiene src/x.js en stage, README.md sin stage y un no-rastreado.
  printf 'dos\n' >> "$d/src/x.js"
  git -C "$d" add src/x.js
  printf 'otra\n' >> "$d/README.md"
  printf 'ajeno\n' > "$d/ajeno.txt"
  # Lo que init acaba de escribir en .graph/.
  mkdir -p "$d/.graph"
  if [ "$2" = refresh ]; then
    printf 'refrescado\n' >> "$d/.graph/INDEX.md"
    printf 'nuevo\n' > "$d/.graph/nuevo.md"
    rm "$d/.graph/viejo.md"
  else
    printf '# INDEX\n' > "$d/.graph/INDEX.md"
    printf 'mapa\n' > "$d/.graph/map.md"
  fi
}

esperado_commit() { # <escenario> → name-status exacto del commit de GRAPH
  if [ "$1" = refresh ]; then
    printf 'M\t.graph/INDEX.md\nA\t.graph/nuevo.md\nD\t.graph/viejo.md\n'
  else
    printf 'A\t.graph/INDEX.md\nA\t.graph/map.md\n'
  fi
}

i=0
while IFS="$(printf '\t')" read -r etiqueta cmd; do
  i=$((i + 1))
  # El test ejecuta texto de un documento: solo si es git puro, encadenado con &&.
  case "$cmd" in *[\;\|\$\<\>]*|*'`'*) fail 2 "comando $i ($etiqueta) no es git puro, no se ejecuta: $cmd"; continue;; esac
  if ! printf '%s\n' "$cmd" | awk -F'&&' '{ for (k = 1; k <= NF; k++) { s = $k; gsub(/^ +| +$/, "", s); if (s !~ /^git /) exit 1 } }'; then
    fail 2 "comando $i ($etiqueta) tiene un tramo que no empieza con 'git ', no se ejecuta: $cmd"; continue
  fi
  msg=$(mensaje_de "$cmd")
  for esc in arranque refresh; do
    d="$TMP/repo-$i-$esc"
    prepara_repo "$d" "$esc"
    if (cd "$d" && bash -c "$cmd") > "$TMP/log" 2>&1; then rc=0; else rc=$?; fi
    quien="comando $i ($etiqueta) en escenario $esc"
    if [ "$rc" -ne 0 ]; then
      fail 2 "$quien salió $rc: $(tr '\n' ' ' < "$TMP/log")"; continue
    fi
    n=$(git -C "$d" rev-list --count HEAD)
    [ "$n" -eq 2 ] || fail 2 "$quien: se esperaba exactamente 1 commit nuevo sobre la base y hay $((n - 1))"
    real=$(git -C "$d" diff-tree --no-commit-id --name-status -r HEAD)
    [ "$real" = "$(esperado_commit "$esc")" ] || \
      fail 2 "$quien: el commit de GRAPH debía tocar solo .graph/ y tocó: $(printf '%s' "$real" | tr '\n\t' ', ')"
    staged=$(git -C "$d" diff --cached --name-only)
    [ "$staged" = 'src/x.js' ] || \
      fail 2 "$quien: el cambio ajeno en stage debía seguir en stage (solo src/x.js) y el stage quedó: '$(printf '%s' "$staged" | tr '\n' ',')'"
    [ "$(git -C "$d" show :src/x.js)" = "$(printf 'uno\ndos')" ] || \
      fail 2 "$quien: el contenido en stage de src/x.js cambió"
    [ "$(git -C "$d" show HEAD:src/x.js)" = 'uno' ] || \
      fail 2 "$quien: HEAD:src/x.js ya no es el de la base — el commit de GRAPH arrastró el cambio ajeno"
    [ "$(git -C "$d" diff --name-only)" = 'README.md' ] || \
      fail 2 "$quien: el cambio ajeno sin stage (README.md) no quedó como estaba"
    [ "$(git -C "$d" ls-files --others --exclude-standard)" = 'ajeno.txt' ] || \
      fail 2 "$quien: el no-rastreado ajeno (ajeno.txt) no quedó como estaba"
    [ -z "$(git -C "$d" status --porcelain -- .graph)" ] || \
      fail 2 "$quien: quedaron cambios de .graph/ sin commitear"
    [ "$(git -C "$d" log -1 --format=%s)" = "$msg" ] || \
      fail 2 "$quien: el asunto del commit no es el mensaje prescrito «$msg»"
  done
done < "$TMP/comandos.tsv"

# ---------------------------------------------------------------------------
# Caso 3 — (3) textual: el `git commit` de cada comando prescrito termina en el
# pathspec `-- .graph` y no lleva -a/--all (que commitearía todo lo rastreado).
while IFS="$(printf '\t')" read -r etiqueta cmd; do
  resto=${cmd#*git commit}
  case "$resto" in
    *' -- .graph'|*' -- .graph/') ;;
    *) fail 3 "el comando de commit ($etiqueta) no termina con el pathspec '-- .graph': $cmd";;
  esac
  case " $resto " in
    *' -a '*|*' --all '*|*' -am '*) fail 3 "el comando de commit ($etiqueta) lleva -a/--all: $cmd";;
  esac
done < "$TMP/comandos.tsv"

# ---------------------------------------------------------------------------
# Caso 4 — (2): hay un comando de commit propio del refresh, y su mensaje no
# dice "inicial" (en ninguna capitalización).
N_REFRESH=$(grep -c "^refresh$(printf '\t')" "$TMP/comandos.tsv" || true)
if [ "$N_REFRESH" -lt 1 ]; then
  fail 4 "la Fase 6 no prescribe un comando de commit para el refresh (renglón que diga 'refresh' con 'git add … && git commit …'): el refresh hereda el mensaje del arranque"
fi
while IFS="$(printf '\t')" read -r etiqueta cmd; do
  [ "$etiqueta" = refresh ] || continue
  msg=$(mensaje_de "$cmd")
  [ -n "$msg" ] || { fail 4 "el comando de commit del refresh no tiene un -m \"…\" legible: $cmd"; continue; }
  if printf '%s\n' "$msg" | grep -qiF -- 'inicial'; then
    fail 4 "el mensaje de commit del refresh dice 'inicial': «$msg»"
  fi
done < "$TMP/comandos.tsv"

# ---------------------------------------------------------------------------
# Caso 5 — (1): en la Fase 6, el refresh consulta decisions.md ANTES de que
# aparezca la pregunta, y dice que no se vuelve a preguntar y cuál se aplicó.
N_REF=$(grep -n -F -m 1 -- '**Refresh' "$TMP/fase6.txt" | cut -d: -f1 || true)
N_DEC=$(grep -n -F -m 1 -- 'decisions.md' "$TMP/fase6.txt" | cut -d: -f1 || true)
N_ASK=$(grep -n -F -m 1 -- 'AskUserQuestion' "$TMP/fase6.txt" | cut -d: -f1 || true)
if [ -z "$N_REF" ]; then
  fail 5 "la Fase 6 no tiene un párrafo que empiece con '**Refresh' — el refresh no tiene camino propio y vuelve a preguntar"
elif [ -z "$N_DEC" ] || [ -z "$N_ASK" ] || [ "$N_REF" -gt "$N_DEC" ] || [ "$N_DEC" -ge "$N_ASK" ]; then
  fail 5 "en la Fase 6 '**Refresh' está en la línea ${N_REF:-—}, la primera 'decisions.md' en la ${N_DEC:-—} y 'AskUserQuestion' en la ${N_ASK:-—}: se pregunta antes de consultar decisions.md"
fi
for s in 'decisions.md' 'NO vuelvas a preguntar' 'cuál se aplicó'; do
  grep -qF -- "$s" "$TMP/refresh.txt" || fail 5 "el párrafo '**Refresh' de la Fase 6 no dice '$s'"
done

# ---------------------------------------------------------------------------
# Caso 6 — rama no interactiva: aplica la decisión YA REGISTRADA antes de caer
# al default, y su commit es el limitado a .graph de la Fase 6.
NOINT=$(cat "$TMP/noint.txt")
case "$NOINT" in
  *'ya registrada'*'default (commitear `.graph/`)'*) ;;
  *) fail 6 "el párrafo '**Modo no interactivo**' no aplica la decisión 'ya registrada' en decisions.md ANTES del 'default (commitear \`.graph/\`)'";;
esac
grep -qF -- 'limitado a `.graph`' "$TMP/noint.txt" || \
  fail 6 "el párrafo '**Modo no interactivo**' no dice que el commit va 'limitado a \`.graph\`'"

[ "$FALLAS" -eq 0 ] || { echo "FAIL: init-git — $FALLAS aserción(es) fallaron"; exit 1; }
echo "OK: init-git (Fase 6: el refresh aplica la decisión de decisions.md sin re-preguntar, su commit no dice 'inicial', y los $N_CMD comandos prescritos commitean solo .graph/ dejando en stage lo ajeno)"
