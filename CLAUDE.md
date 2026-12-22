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

## Pruebas en Godot: usa el agente probador

1. **No lances Godot a mano para comprobar un cambio.** Sube la rama y encárgaselo al agente
   [`probador`](.claude/agents/probador.md) (modelo barato): pasa pruebas, abre escenas, saca capturas en Venator y devuelve
   solo los fallos. Pide solo lo que el cambio puede romper; `-Base origin/main` solo si hay fallos que quizá ya estaban o
   hay que comparar imágenes.
2. **Desde un hilo en la nube**, empieza una sesión de Remote Control en `C:\Program Files (x86)\GODOT` con el modelo
   `claude-haiku-5-5` y estas instrucciones, sin repetir los pasos, que ya están en su definición:

   > Eres el agente probador de Abysmal. Ejecuta `git -C /c/Users/maria/Godot/Abysmal fetch -q origin` y
   > `git -C /c/Users/maria/Godot/Abysmal show origin/main:.claude/agents/probador.md`, y sigue esa definición.
   > Encargo: rama `<rama>`, `<opciones>`. Fíjate en: `<qué debería verse o cambiar>`.

3. **Desde una sesión en Venator dentro del clon**, lánzalo como subagente `probador` con el mismo encargo.
4. Arreglar, medir rendimiento o trabajar en Blender no es cosa suya.

## Rendimiento: usa el agente vigilante

1. **Si un cambio puede afectar a los FPS** (efectos, luces, sombreadores, partículas, modelos, IA o código de cada
   fotograma), encárgaselo antes de fusionar al agente [`vigilante`](.claude/agents/vigilante.md) (modelo barato): compara la
   rama con el punto de `main` del que sale y avisa si algo empeora.
2. Se lanza igual que el probador: subagente `vigilante` en Venator, o Remote Control con el mismo mensaje cambiando
   `probador.md` por `vigilante.md`. Encargo: rama `<rama>`, qué cambia.
3. **Ocupa la pantalla unos 9 minutos** y no mide si Mariano está usando el PC: si responde que no es buen momento, inténtalo
   más tarde, sin `-Forzar` salvo que Mariano lo pida. No lo lances a la vez que otras pruebas en Venator.
4. Dice qué empeora, no por qué. Para buscar la causa están `herramientas/medir_procesador.tscn` y `medir_iluminacion.tscn`.

## Otras referencias

- La biblia (`biblia/`) es la fuente oficial del mundo y las reglas; si algo la contradice, manda la biblia.
- Teclas de las escenas de prueba y convención de nombres de Blender: `README.md`.
