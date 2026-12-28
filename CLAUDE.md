# Reglas para Claude en Abysmal

## Mapa sinóptico primero

1. **Antes de buscar o leer archivos del proyecto, consulta siempre primero [`MAPA.md`](MAPA.md).** Dice qué tema vive en
   qué ruta (biblia, código, datos, escenas o archivos del proyecto) y su estado. Ve directo a esas rutas en lugar de
   explorar el repositorio con búsquedas amplias: así se ahorra contexto. Busca a ciegas solo si el mapa no cubre lo que
   necesitas, y en ese caso añade el tema al mapa.
2. **Si cambias la arquitectura, actualiza el mapa en el mismo PR.** Cuenta como cambio de arquitectura: crear, mover,
   renombrar o borrar carpetas o archivos que el mapa cita; añadir un sistema, escena de prueba o carpeta de datos nueva;
   cambiar el estado de un tema (por ejemplo, de discusión a canon) o añadir o quitar entradas de la biblia. Actualiza
   también la fecha al pie de `MAPA.md` (solo la fecha, sin lista de cambios), y la versión visual del mapa
   (https://claude.ai/artifact/WTKRnfoaZs9v3JeRu4pZxD) si puedes publicarla.

## Pruebas en Godot: decide y prueba el agente probador

1. **Todo cambio del juego pasa por el agente [`probador`](.claude/agents/probador.md), y él decide qué se prueba.** Ningún hilo elige
   pruebas, escenas ni medidas, lanza Godot a mano o ejecuta `probar.ps1` por su cuenta para comprobar un cambio.
2. **Encárgale solo esto:** la rama ya subida, qué cambia y si está `en marcha` o `lista para fusionar`. Si hay algo que mirar en pantalla,
   di qué debería verse. No le pases listas de pruebas, `-Todas`, `-Solo` ni `-Cargar`: no las seguirá. Tras un arreglo, el mismo
   encargo otra vez: recuerda lo que falló y lo que ya pasó.
3. **Desde un hilo en la nube**, empieza una sesión de Remote Control en `C:\Program Files (x86)\GODOT` con el modelo
   `claude-haiku-5-5` y estas instrucciones, sin repetir los pasos, que ya están en su definición:

   > Eres el agente probador de Abysmal. Ejecuta `git -C /c/Users/maria/Godot/Abysmal fetch -q origin` y
   > `git -C /c/Users/maria/Godot/Abysmal show origin/main:.claude/agents/probador.md`, y sigue esa definición.
   > Encargo: rama `<rama>`, `<en marcha | lista para fusionar>`. Cambia: `<qué>`. Debería verse: `<qué, si algo se ve>`.

4. **Desde una sesión en Venator dentro del clon**, lánzalo como subagente `probador` con el mismo encargo.
5. **Un pull request que cambie el juego no está listo sin su informe de `lista para fusionar`**, sobre el último commit. Copia en la
   descripción su primera línea (`VERDE`, commit y total) y la línea `FPS:`. Si el código cambia después, vuelve a pasar.
6. Elige con la tabla de [`plan.ps1`](herramientas/probador/plan.ps1). Si creas una prueba o una carpeta del juego, añádele su fila en
   el mismo PR: sin fila, la prueba se pasa con cualquier cambio y la carpeta lo pide todo (salvo dentro de otra que ya la tenga, que usa la de esa).
   Si crees que elige de más o de menos, corrige la tabla, no el encargo.
7. No es cosa suya arreglar, medir rendimiento, los duelos ni Blender. Quien investiga un fallo sí puede ejecutar pruebas sueltas
   (`-Solo`) en Venator para encontrar la causa, pero eso no sustituye su informe.

## Rendimiento: usa el agente vigilante

1. **Si el probador dice `FPS: HACE FALTA`**, encárgaselo antes de fusionar al agente [`vigilante`](.claude/agents/vigilante.md)
   (modelo barato): compara la rama con el punto de `main` del que sale y avisa si algo empeora. Si dice que no hace falta, no midas.
2. Se lanza igual que el probador: subagente `vigilante` en Venator, o Remote Control con el mismo mensaje cambiando
   `probador.md` por `vigilante.md`. Encargo: rama `<rama>` y qué cambia.
   No pidas facción ni escenarios: el script mide solo los que el cambio puede afectar y dice cuáles deja fuera. Se encarga una
   vez, con el código terminado, y otra tras arreglar una bajada.
3. **Ocupa la pantalla hasta 9 minutos por facción**, menos si mide pocos escenarios, y no mide si Mariano
   está usando el PC: si responde que no es buen momento, inténtalo más tarde, sin `-Forzar` salvo que Mariano lo pida.
   No lo lances a la vez que otras pruebas en Venator.
4. Dice qué empeora, no por qué. Para buscar la causa están `herramientas/medir_procesador.tscn` y `medir_iluminacion.tscn`,
   también con `-- --faccion=hadal`.

## Equilibrio: mide los duelos

1. **Si un cambio toca daño, vida, blindaje, cadencia, alcance, puntería, munición o la dotación de una nave**, mide antes de fusionar
   con `herramientas/probador/duelos.ps1 -Ref <rama> -Comparar`, en Venator. Enfrenta uno contra uno a todas las naves, de frente
   (solo tira la torreta de proa) y de lado (tiran todas), a 100 m, a medio alcance y casi al límite, y deja un dashboard, `duelos.html`: se elige una nave y se ve cuánto tarda
   en hundir a cada otra y en caer, junto a lo que tardaba antes. Una nave nueva entra sola por su `diseno_*.tres`.
2. Desde la nube, por Remote Control como el probador, pero pidiendo esa orden y nada más. Se ejecuta con los scripts sacados de la
   rama (`git archive origin/<rama> herramientas`) a una carpeta de `%TEMP%`. Si acaba en `PENDIENTE`, se repite igual. No ocupa la
   pantalla, pero no va a la vez que otra prueba.
3. Dale a Mariano el dashboard, no un veredicto: solo cuenta torretas y naves quietas. Un duelo desigual puede ser lo que toca; lo
   decide él.

## Código limpio y versiones: usa el agente guardián

1. **Arregla la causa, no el síntoma.** Antes de corregir un fallo o una caída de FPS, explica por qué pasa. Recortar el efecto,
   saltarse el caso que falla, añadir una espera o aflojar la prueba no es arreglarlo. Si de verdad hace falta un parche, dilo en
   el pull request con el problema que queda, y que lo decida Mariano.
2. **Antes de abrir un pull request que cambie código** (más de unas 30 líneas, o cualquier arreglo de un fallo o de rendimiento),
   lanza el subagente [`guardian-codigo`](.claude/agents/guardian-codigo.md) con la rama y qué problema resuelve. Funciona en la
   nube, sin Venator. Arregla lo que marque como `ARREGLAR ANTES`.
3. **Antes de escribir una función, mira [`CATALOGO.md`](CATALOGO.md)**, que lista las compartidas por tema. Si algo se va a usar en
   dos sitios, va en la clase de su tema con un `##` de una frase, no copiado. Crea una librería nueva solo cuando haya un segundo
   uso y ninguna encaje. Si tocas funciones compartidas, regenera el catálogo: `python3 herramientas/guardian/catalogo.py`.
4. **Comentarios puntuales:** el porqué, una unidad o una trampa; nunca lo que ya dice la línea ni la historia del cambio.
5. **Versiones:** el número está en `project.godot` y las notas en [`VERSIONES.md`](VERSIONES.md). No los toques en un pull
   request normal. Cuando Mariano pida cerrar versión, encárgaselo al guardián; la etiqueta de Git se pone tras fusionar.

## De arte conceptual a 3D: usa el agente modelador

1. **Si Mariano da una imagen y quiere ese objeto en 3D**, encárgaselo al agente
   [`modelador-concepto`](.claude/agents/modelador-concepto.md): desglosa la imagen, iguala la cámara, hace los bloques y corrige
   comparando lado a lado.
2. Se lanza igual que el probador (subagente en Venator, o Remote Control cambiando `probador.md` por `modelador-concepto.md`),
   pero con el modelo que dice su definición. Encargo: ruta de la imagen, qué objeto es, rama y cambios sobre el dibujo.
3. Hace maquetas de concepto. Para que la nave pelee en Godot, sigue con la skill
   [`nave-jugable`](.claude/skills/nave-jugable/SKILL.md).

## Sonidos: usa la skill crear-sonidos

1. **Si Mariano pide un sonido, cambiar uno o su página para escuchar**, usa la skill [`crear-sonidos`](.claude/skills/crear-sonidos/SKILL.md)
   en su mismo hilo: rondas cortas, y él dirige desde la página. En la nube, sin Venator.
2. Si es algo que revienta bajo el agua, la skill sigue el oficio del agente [`sonido-explosiones`](.claude/agents/sonido-explosiones.md).
   Lánzalo como subagente solo si el encargo no necesita ir y venir con Mariano. Encargo: qué revienta, facción, tamaño, duración y el
   segundo en que estalla el efecto visual, si lo hay.
3. Nadie mete sonidos en el juego hasta que Mariano lo pida.

## La copia de Mariano

- Para poner al día `C:\Users\maria\Godot\Abysmal`, usa siempre la skill
  [`actualizar-mi-pc`](.claude/skills/actualizar-mi-pc/SKILL.md). Ningún agente prueba ni edita nada en esa copia.

## Otras referencias

- La biblia (`biblia/`) es la fuente oficial del mundo y las reglas; si algo la contradice, manda la biblia.
- Teclas de las escenas de prueba y convención de nombres de Blender: `README.md`.
