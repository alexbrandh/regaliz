# regaliz

## Comprobación automática

Al terminar cada turno, un hook (`.claude/hooks/al-terminar.sh`) pasa `pnpm typecheck` si hay
código cambiado respecto a la rama principal que aún no se comprobó. Si falla, el
error vuelve a Claude para arreglarlo; tras tres intentos con el mismo código deja
pasar. `pnpm lint` no se exige porque ya tenía errores de antes; se
puede añadir al hook cuando esté limpio.
