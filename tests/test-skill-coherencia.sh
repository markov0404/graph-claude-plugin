#!/usr/bin/env bash
# Test de coherencia interna del orquestador: lo que la Fase 6 (efecto #1) de
# skills/do/SKILL.md y skills/do/references/exploracion.md dicen sobre el caso
# "ejemplo aprobado que ya pasa" / "anti-ejemplo que falla" tiene que coincidir
# con la regla dura 8, que es el ruling final de r10: ese caso CONSERVA el
# bloqueo de r9 en los dos regímenes — en no interactivo/`--gate-aprobado`
# cierra con `cerrado por bloqueo (pre-aprobado)` por la excepción de la regla
# dura 5 — y la política de `pendiente` + continuar queda SOLO para las
# divergencias durante la ejecución.
#
# Asserta sobre el TEXTO real del plugin (la instrucción, no la conducta de un
# modelo que la lea). Solo bash + grep + coreutils; no corre claude ni consume
# tokens. Determinista: sin red, sin reloj, sin git.
set -euo pipefail
# Locale fijo: el recorte de párrafos y los [[ == ]] trabajan por bytes, igual
# en cualquier máquina.
export LC_ALL=C
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

SKILL_DO="$ROOT/skills/do/SKILL.md"
EXPLORACION="$ROOT/skills/do/references/exploracion.md"

# El estado de cierre exacto, con sus backticks: es el token de la plantilla del
# task record (`Estado: ... | cerrado por bloqueo (pre-aprobado) | ...`).
CIERRE='`cerrado por bloqueo (pre-aprobado)`'

# sha256 de la línea ENTERA de la regla dura 8 (con su salto de línea final),
# tal como la dejó el ruling final de r10. Caracterización: el pedido que
# alineó la Fase 6 con esta regla la declaró intocable. Si una tarea futura la
# cambia A PROPÓSITO, este hash se actualiza en el mismo commit — nunca para
# "hacer pasar" el test sin que el pedido lo diga.
REGLA8_SHA256='23962ffdf792f6e44aa70321e996f6605dafba4a7d68275c14e3014f8531d453'
REGLA8_PREFIJO='8. **Una divergencia entre lo preregistrado y lo observado nunca se arregla en silencio**'

fail() { echo "FAIL $1: $2"; exit 1; }

# tramo <archivo> <prefijo-inicio> <prefijo-fin>: imprime desde la primera
# línea que EMPIEZA con <prefijo-inicio> hasta la línea anterior a la primera
# posterior que empieza con <prefijo-fin>. Sale 1 si no encuentra alguno de los
# dos bordes (un tramo sin cierre es un archivo truncado o reestructurado, no
# un tramo vacío que pase de largo).
tramo() {
  local archivo=$1 inicio=$2 fin=$3 dentro=0 cerrado=0 linea
  while IFS= read -r linea || [ -n "$linea" ]; do
    if [ "$dentro" -eq 0 ]; then
      if [[ "$linea" == "$inicio"* ]]; then dentro=1; printf '%s\n' "$linea"; fi
    else
      if [[ "$linea" == "$fin"* ]]; then cerrado=1; break; fi
      printf '%s\n' "$linea"
    fi
  done < "$archivo"
  [ "$dentro" -eq 1 ] && [ "$cerrado" -eq 1 ]
}

# aplana: une las líneas en una sola y colapsa espacios. La prosa del skill está
# cortada a ~75 columnas, así que una frase puede partirse en dos líneas (con la
# sangría de la viñeta delante): sin esto, un grep por frase daría falsos
# negativos según dónde caiga el salto.
aplana() { tr '\n' ' ' | tr -s ' '; }

# parrafos <archivo>: un párrafo (bloque separado por líneas en blanco) por
# línea de salida, ya aplanado.
parrafos() {
  local acum='' linea
  while IFS= read -r linea || [ -n "$linea" ]; do
    if [[ -z "${linea//[[:space:]]/}" ]]; then
      [ -n "$acum" ] && printf '%s\n' "$acum" | tr -s ' '
      acum=''
    else
      acum+="$linea "
    fi
  done < "$1"
  [ -n "$acum" ] && printf '%s\n' "$acum" | tr -s ' '
  return 0
}

contiene() { [[ "$1" == *"$2"* ]]; } # <texto> <subcadena>

# --- Caso 0 — los archivos y los tramos existen ------------------------------
for f in "$SKILL_DO" "$EXPLORACION"; do
  [ -f "$f" ] || fail 0 "falta el archivo $f (raíz detectada: $ROOT)"
done

EFECTO1=$(tramo "$SKILL_DO" '**Efecto #1 — ejemplos aprobados**' '**Preregistro (solo régimen' | aplana) \
  || fail 0 "skills/do/SKILL.md: no se encontró el tramo del efecto #1 de la Fase 6 (desde '**Efecto #1 — ejemplos aprobados**' hasta '**Preregistro (solo régimen')"
POSITIVO=$(tramo "$SKILL_DO" '- Cada **ejemplo positivo**' '- Cada **anti-ejemplo**' | aplana) \
  || fail 0 "skills/do/SKILL.md: no se encontró la viñeta del ejemplo positivo seguida de la del anti-ejemplo"
ANTI=$(tramo "$SKILL_DO" '- Cada **anti-ejemplo**' '**Preregistro (solo régimen' | aplana) \
  || fail 0 "skills/do/SKILL.md: no se encontró la viñeta del anti-ejemplo antes de '**Preregistro (solo régimen'"
contiene "$EFECTO1" "$POSITIVO" || fail 0 "la viñeta del ejemplo positivo no cae dentro del tramo del efecto #1"
contiene "$EFECTO1" "$ANTI" || fail 0 "la viñeta del anti-ejemplo no cae dentro del tramo del efecto #1"

# Orden deliberado: primero la caracterización (casos 4 y 5, verdes contra el
# estado previo al cambio) y después los ejemplos positivos (casos 1-3). Así
# una corrida que falla en el caso 1 prueba de paso que 4 y 5 ya pasaban.
# Los números de caso siguen la numeración (1)-(4) del pedido.

# --- Caso 4 — (4) caracterización: la regla dura 8 queda byte-idéntica ------
N8=$(grep -c -F -- "$REGLA8_PREFIJO" "$SKILL_DO" || true)
[ "$N8" -eq 1 ] || fail 4 "se esperaba UNA línea de la regla dura 8 (prefijo «$REGLA8_PREFIJO») y hay $N8"
REGLAS=$(tramo "$SKILL_DO" '## Reglas duras' '## Fase 0 — Precondiciones') \
  || fail 4 "skills/do/SKILL.md: no se encontró la sección '## Reglas duras' seguida de '## Fase 0 — Precondiciones'"
REGLA8=$(printf '%s\n' "$REGLAS" | grep -F -- "$REGLA8_PREFIJO" || true)
[ -n "$REGLA8" ] || fail 4 "la regla dura 8 ya no vive dentro de la sección '## Reglas duras'"
SHA=$(printf '%s\n' "$REGLA8" | sha256sum | cut -d' ' -f1)
[ "$SHA" = "$REGLA8_SHA256" ] || fail 4 \
  "el texto de la regla dura 8 cambió (sha256 $SHA, se esperaba $REGLA8_SHA256): el pedido la declaró intocable"

# --- Caso 5 — caracterización: el modo interactivo y la guarda de retomada no
# cambian, y nada quedó truncado ----------------------------------------------
for s in '(a) **volver a la Fase 5**' '(b) **confirmar que el pedido ya estaba resuelto y cerrar**' 'AskUserQuestion' 'SOLO en la PRIMERA escritura del efecto #1'; do
  contiene "$EFECTO1" "$s" || fail 5 "el efecto #1 de la Fase 6 perdió «$s» (el modo interactivo y la guarda de retomada no cambian)"
done
contiene "$(aplana < "$SKILL_DO")" 'nunca en una retomada — espejo exacto de la guarda del efecto #0' \
  || fail 5 "skills/do/SKILL.md perdió la guarda «Si retomas» del efecto #1"
for s in '## Fase 7 — Verificación final' '## Fase 8 — Cierre' '### Plantilla compacta (ruta pelada-con-red — Fase 0.5)'; do
  grep -qF -- "$s" "$SKILL_DO" || fail 5 "skills/do/SKILL.md quedó truncado: falta '$s'"
done
for s in '**Tier M, paso 4 — Anomalía (regla dura 8), SOLO régimen `inexplorado`**' '## Fase 8, punto 5 — Grafo de exploración' '## Plantilla — sección `## Exploración` del record'; do
  grep -qF -- "$s" "$EXPLORACION" || fail 5 "references/exploracion.md quedó truncado: falta '$s'"
done

# --- Caso 1 — (1) el ejemplo positivo que ya pasa CIERRA en no interactivo ---
# Negativo: ninguna de las tres frases que mandaban seguir de largo sobrevive en
# el tramo del efecto #1. Positivo: después de nombrar el modo no interactivo,
# la viñeta nombra el cierre exacto y la regla dura 5 (cuya excepción lo
# habilita), y conserva los dos campos del registro de la anomalía.
# Sin distinguir mayúsculas (`,,` baja solo ASCII con LC_ALL=C, y las tres
# frases difieren de cualquier reescritura solo en eso): «Procedé…» al empezar
# una oración sigue siendo la instrucción vieja.
for viejo in 'NO bloquea ni cierra' 'procedé provisionalmente COMO (a)' 'tratá el ejemplo como ya satisfecho'; do
  contiene "${EFECTO1,,}" "${viejo,,}" && fail 1 \
    "el efecto #1 de la Fase 6 todavía dice «$viejo»: en no interactivo sigue de largo en vez de conservar el bloqueo de la regla dura 8"
done
contiene "$POSITIVO" 'no interactivo' || fail 1 "la viñeta del ejemplo positivo ya no nombra el modo no interactivo"
[[ "$POSITIVO" == *'no interactivo'*"$CIERRE"* ]] || fail 1 \
  "la viñeta del ejemplo positivo no nombra $CIERRE para el modo no interactivo/--gate-aprobado"
[[ "$POSITIVO" == *'no interactivo'*'regla dura 5'* ]] || fail 1 \
  "la viñeta del ejemplo positivo no remite, para el modo no interactivo, a la excepción de la regla dura 5 que habilita el cierre"
for campo in 'qué se esperaba' 'qué se observó'; do
  contiene "$POSITIVO" "$campo" || fail 1 "la viñeta del ejemplo positivo perdió el campo del registro «$campo» (regla dura 8: dos campos obligatorios)"
done

# --- Caso 2 — (2) el anti-ejemplo que falla remite al MISMO bloqueo ----------
# Se busca el marcador con backticks (`pendiente`), como lo escribe el skill,
# y no la palabra suelta: «humano-dependiente», que la viñeta usa para el modo
# interactivo, contiene la subcadena «pendiente».
for viejo in '`pendiente`' 'continuar'; do
  contiene "$ANTI" "$viejo" && fail 2 \
    "la viñeta del anti-ejemplo todavía remite a «$viejo» (\`pendiente\` + continuar): debe remitir al mismo bloqueo que el ejemplo positivo"
done
contiene "$ANTI" "$CIERRE" || fail 2 \
  "la viñeta del anti-ejemplo no nombra el mismo cierre $CIERRE en no interactivo/--gate-aprobado"
contiene "$ANTI" 'regla dura 8' || fail 2 "la viñeta del anti-ejemplo dejó de nombrarse como anomalía de la regla dura 8"

# --- Caso 3 — (3) exploracion.md no manda el RED/GREEN del efecto #1 a ------
# `pendiente` + continuar. Negativo: la frase vieja que lo metía en esa lista
# desaparece. Estructural: todo párrafo que enuncia esa política y menciona el
# efecto #1 tiene que excluirlo explícitamente nombrando el cierre. Positivo:
# alguno de sus párrafos dice qué le pasa al efecto #1 (el cierre).
EXPLO_PLANO=$(aplana < "$EXPLORACION")
contiene "$EXPLO_PLANO" 'del RED/GREEN esperado en régimen `conocido`' && fail 3 \
  "references/exploracion.md todavía mete «el RED/GREEN esperado en régimen \`conocido\`» (efecto #1) entre lo que va a \`pendiente\` + continuar"
hay_excepcion=0
while IFS= read -r p; do
  contiene "$p" 'efecto #1' || continue
  if contiene "$p" '`pendiente` + continuar' && ! contiene "$p" "$CIERRE"; then
    fail 3 "references/exploracion.md: un párrafo enuncia \`pendiente\` + continuar y menciona el efecto #1 sin excluirlo con $CIERRE: «${p:0:160}…»"
  fi
  contiene "$p" "$CIERRE" && hay_excepcion=1
done < <(parrafos "$EXPLORACION")
[ "$hay_excepcion" -eq 1 ] || fail 3 \
  "references/exploracion.md no dice en ningún párrafo que el RED/GREEN del efecto #1 conserva el bloqueo ($CIERRE en no interactivo)"

echo "OK: skill-coherencia (efecto #1 de la Fase 6 y exploracion.md alineados con la regla dura 8: ejemplo que ya pasa / anti-ejemplo que falla cierran con $CIERRE en no interactivo; regla dura 8 byte-idéntica)"
