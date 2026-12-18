#!/usr/bin/env bash
# Al terminar cada turno, Claude pasa las comprobaciones de abajo si hay
# cambios de código que aún no se han comprobado. Si fallan, sale con 2 y Claude
# lee el error y lo arregla antes de dar la tarea por hecha.
# Exit 0 = todo bien (o nada que comprobar); exit 2 = hay que arreglar algo.
# Solo van las comprobaciones que pasaban al instalarlo (18-dic-2026).

COMPROBACIONES=("pnpm -s lint" "pnpm -s typecheck")

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0

# Sin dependencias instaladas no se puede comprobar: no se frena a nadie.
[ -d node_modules ] || exit 0

ESTADO_DIR="$(git rev-parse --git-dir 2>/dev/null)/claude-al-terminar"
mkdir -p "$ESTADO_DIR" || exit 0

# Qué ha cambiado respecto a la rama principal: commits de la rama, cambios sin
# guardar y archivos nuevos. Cuenta el código y la configuración que cambia el
# resultado de las comprobaciones (tsconfig, package.json, lockfile, linter).
PRINCIPAL="$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main)"
BASE="$(git merge-base HEAD "$PRINCIPAL" 2>/dev/null || git rev-parse HEAD)"
CAMBIADOS="$( {
  git diff --name-only "$BASE"
  git ls-files --others --exclude-standard
} | grep -E '\.(ts|tsx|js|jsx|mjs|cjs|astro|vue|svelte)$|(^|/)(tsconfig[^/]*\.json|package\.json|pnpm-lock\.yaml|package-lock\.json|bun\.lockb|\.oxlintrc\.json|biome\.jsonc?|eslint\.config\.[a-z]+|\.eslintrc[^/]*)$' | sort -u )"
[ -n "$CAMBIADOS" ] || exit 0

# Huella del estado actual: si ya pasó con este mismo código, no se repite.
HUELLA="$( { git rev-parse HEAD; git diff "$BASE"; printf '%s\n' "$CAMBIADOS" | xargs -r cat 2>/dev/null; } | git hash-object --stdin 2>/dev/null )"
[ -n "$HUELLA" ] || HUELLA="sin-huella-$$"
[ "$(cat "$ESTADO_DIR/ok" 2>/dev/null)" = "$HUELLA" ] && exit 0

# Como mucho tres intentos seguidos sobre el mismo código; después se deja
# pasar para no quedarse en bucle.
INTENTOS="$ESTADO_DIR/intentos-$HUELLA"
N=$(( $(cat "$INTENTOS" 2>/dev/null || echo 0) + 1 ))
echo "$N" > "$INTENTOS"
if [ "$N" -gt 3 ]; then
  echo "Comprobación automática: tres intentos fallidos con este código; se deja pasar. Revísalo a mano antes de fusionar." >&2
  exit 0
fi

FALLOS=0
INFORME=""
for c in "${COMPROBACIONES[@]}"; do
  LOG="$ESTADO_DIR/ultimo.log"
  if ! bash -c "$c" </dev/null >"$LOG" 2>&1; then
    FALLOS=1
    INFORME="$INFORME
--- $c ---
$(grep -iE 'error' "$LOG" | head -30)"
    [ -n "$(grep -iE 'error' "$LOG")" ] || INFORME="$INFORME
$(tail -30 "$LOG")"
  fi
done

if [ "$FALLOS" = 0 ]; then
  echo "$HUELLA" > "$ESTADO_DIR/ok"
  rm -f "$ESTADO_DIR"/intentos-*
  exit 0
fi

echo "La comprobación automática falló (intento $N de 3). Arréglalo antes de terminar:$INFORME" >&2
exit 2
