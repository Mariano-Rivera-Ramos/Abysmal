# Reglas para Claude en Abysmal

## Mapa sinóptico primero

1. **Antes de buscar o leer archivos del proyecto, consulta siempre primero [`MAPA.md`](MAPA.md).** Dice qué tema vive en
   qué ruta (biblia, código, datos, escenas o archivos del proyecto) y su estado. Ve directo a esas rutas en lugar de
   explorar el repositorio con búsquedas amplias: así se ahorra contexto. Busca a ciegas solo si el mapa no cubre lo que
   necesitas, y en ese caso añade el tema al mapa.
2. **Si cambias la arquitectura, actualiza el mapa en el mismo PR.** Cuenta como cambio de arquitectura: crear, mover,
   renombrar o borrar carpetas o archivos que el mapa cita; añadir un sistema, escena de prueba o carpeta de datos nueva;
   cambiar el estado de un tema (por ejemplo, de discusión a canon) o añadir o quitar entradas de la biblia. Actualiza
   también la fecha al pie de `MAPA.md`, y la versión visual del mapa
   (https://claude.ai/artifact/WTKRnfoaZs9v3JeRu4pZxD) si puedes publicarla.

## Otras referencias

- La biblia (`biblia/`) es la fuente oficial del mundo y las reglas; si algo la contradice, manda la biblia.
- Teclas de las escenas de prueba y convención de nombres de Blender: `README.md`.
