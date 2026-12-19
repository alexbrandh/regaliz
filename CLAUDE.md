# regaliz

## Comprobación automática

Al terminar cada turno, un hook (`.claude/hooks/al-terminar.sh`) pasa `pnpm lint` y `pnpm typecheck` si hay
código cambiado respecto a la rama principal que aún no se comprobó. Si falla, el
error vuelve a Claude para arreglarlo; tras tres intentos con el mismo código deja
pasar.
