#!/usr/bin/env bash
# Test del número de esquema de .graph/: las cuatro fuentes que lo declaran deben coincidir.
# Determinista y gratis: solo bash + grep/sed/coreutils; no corre claude ni consume tokens.
# Fuentes: la línea «Esquema de `.graph/` vigente: N» de skills/init/SKILL.md y de
# skills/do/SKILL.md, la línea de estado de la plantilla de INDEX dentro de
# skills/init/SKILL.md («> Actualizado: … · Esquema: N · …») y la de .graph/INDEX.md.
# Los brazos E1-E6 plantan discrepancias en COPIAS fuera del árbol (mktemp -d) y exigen
# que se detecten: prueban que el cruce mira de verdad cada fuente.
set -euo pipefail
export LC_ALL=C
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

fail() { echo "FAIL $1: $2"; exit 1; }

# Las cuatro fuentes, en arrays paralelos: etiqueta, archivo relativo a la raíz y la ERE
# de la línea que declara el número (el número va en el grupo 1).
RE_VIGENTE='^Esquema de `\.graph/` vigente: ([0-9]+)[[:space:]]*$'
RE_ESTADO='^> Actualizado: .* Esquema: ([0-9]+)([[:space:]].*)?$'
ETIQ=("init vigente" "do vigente" "plantilla de INDEX en init" ".graph/INDEX.md")
ARCH=("skills/init/SKILL.md" "skills/do/SKILL.md" "skills/init/SKILL.md" ".graph/INDEX.md")
REGEX=("$RE_VIGENTE" "$RE_VIGENTE" "$RE_ESTADO" "$RE_ESTADO")

# extrae <archivo> <ERE>: imprime el número declarado. Si no hay EXACTAMENTE una línea que
# case, imprime cuántas hay y devuelve 1 (cero = la fuente no lo declara; más = ambigua).
extrae() {
  local n
  n=$(grep -c -E -- "$2" "$1" || true)
  [ "$n" = 1 ] || { echo "$n"; return 1; }
  sed -n -E "s#$2#\\1#p" "$1"
}

# cruzar <raíz>: rc 0 si las cuatro fuentes bajo <raíz> declaran el mismo número.
# Imprime «etiqueta=N, …» si coinciden, o el diagnóstico de la falla.
cruzar() {
  local raiz=$1 i v valores="" primero="" distinto=0
  for i in 0 1 2 3; do
    [ -f "$raiz/${ARCH[$i]}" ] || { echo "falta ${ARCH[$i]}"; return 1; }
    if ! v=$(extrae "$raiz/${ARCH[$i]}" "${REGEX[$i]}"); then
      echo "${ETIQ[$i]} (${ARCH[$i]}) no declara el esquema en exactamente una línea: $v coincidencias"
      return 1
    fi
    valores="$valores${valores:+, }${ETIQ[$i]}=$v"
    if [ -z "$primero" ]; then primero=$v; elif [ "$v" != "$primero" ]; then distinto=1; fi
  done
  if [ "$distinto" = 1 ]; then echo "discrepancia de esquema: $valores"; return 1; fi
  echo "$valores"
}

# copia <dir>: los tres archivos que leen las cuatro fuentes, FUERA del árbol del repo.
copia() {
  mkdir -p "$1/skills/init" "$1/skills/do" "$1/.graph"
  cp "$ROOT/skills/init/SKILL.md" "$1/skills/init/SKILL.md"
  cp "$ROOT/skills/do/SKILL.md" "$1/skills/do/SKILL.md"
  cp "$ROOT/.graph/INDEX.md" "$1/.graph/INDEX.md"
}

echo "— E0: en el árbol real las cuatro fuentes declaran el mismo esquema"
out=$(cruzar "$ROOT") || fail E0 "$out"
echo "  $out"
N=$(extrae "$ROOT/${ARCH[0]}" "${REGEX[0]}")
M=$((N + 1))

for i in 0 1 2 3; do
  id="E$((i + 1))"
  echo "— $id: discrepancia plantada en «${ETIQ[$i]}» (copia fuera del árbol) — debe detectarse"
  d="$TMP/$id"
  copia "$d"
  f="$d/${ARCH[$i]}"
  # Cambia N por N+1 SOLO en la línea de esa fuente.
  sed -E "\\#${REGEX[$i]}# s#(Esquema[^0-9]*)[0-9]+#\\1$M#" "$f" > "$f.plantado"
  mv "$f.plantado" "$f"
  # Diagnóstico exacto esperado: la fuente plantada con N+1 y las otras tres con N
  # (prueba a la vez que la siembra tocó solo esa línea y que el cruce la nombra).
  esperado="discrepancia de esquema: "
  sep=""
  for j in 0 1 2 3; do
    if [ "$j" = "$i" ]; then v=$M; else v=$N; fi
    esperado="$esperado$sep${ETIQ[$j]}=$v"
    sep=", "
  done
  if out=$(cruzar "$d"); then
    fail "$id" "no detectó la discrepancia plantada en «${ETIQ[$i]}»: $out"
  fi
  [ "$out" = "$esperado" ] || fail "$id" "diagnóstico «$out», se esperaba «$esperado»"
done

echo "— E5: «do vigente» sin su línea (copia fuera del árbol) — debe detectarse, no pasar en silencio"
d="$TMP/E5"
copia "$d"
f="$d/skills/do/SKILL.md"
grep -v -E -- "$RE_VIGENTE" "$f" > "$f.plantado" || true
mv "$f.plantado" "$f"
if out=$(cruzar "$d"); then
  fail E5 "una fuente sin declaración pasó el cruce: $out"
fi
esperado="do vigente (skills/do/SKILL.md) no declara el esquema en exactamente una línea: 0 coincidencias"
[ "$out" = "$esperado" ] || fail E5 "diagnóstico «$out», se esperaba «$esperado»"

echo "— E6: «init vigente» declarado dos veces con valores distintos (copia fuera del árbol) — debe detectarse"
d="$TMP/E6"
copia "$d"
f="$d/skills/init/SKILL.md"
printf 'Esquema de `.graph/` vigente: %s\n' "$M" >> "$f"
if out=$(cruzar "$d"); then
  fail E6 "una fuente ambigua pasó el cruce: $out"
fi
esperado="init vigente (skills/init/SKILL.md) no declara el esquema en exactamente una línea: 2 coincidencias"
[ "$out" = "$esperado" ] || fail E6 "diagnóstico «$out», se esperaba «$esperado»"

echo "OK: esquema (init vigente, do vigente, plantilla de INDEX en init y .graph/INDEX.md declaran el esquema $N; discrepancia plantada en cada fuente, fuente sin declaración y declaración duplicada detectadas en copias fuera del árbol)"
