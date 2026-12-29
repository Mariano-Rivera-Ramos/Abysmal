# Versiones de Abysmal

La última cerrada está arriba. El número vive en `project.godot` (`config/version`), sale en la pantalla de título y cada
versión tiene su etiqueta en Git (`v0.1.0.1`). Las cierra el agente [`guardian-codigo`](.claude/agents/guardian-codigo.md)
cuando Mariano lo pide; un pull request normal no toca este archivo ni el número.

Los cuatro números son `GENERAL.MENÚS.CAMPAÑA.BATALLAS`:

- **General:** la versión del juego entero. Solo sube cuando lo decide Mariano.
- **Menús:** título, elegir rango, glosario, pantalla de escaramuza y editor.
- **Campaña:** el tablero entre batallas (ciudades, economía, investigación, eventos). En 0 hasta que haya campaña.
- **Batallas:** lo que se juega en combate (naves, armas, sonar, IA, mapas, interfaz de batalla) y el astillero.

Cada número cuenta lo suyo y ninguno vuelve a 0 cuando sube otro: con 0.1.0.1, la primera campaña da 0.1.1.1. Si una versión
cambia varias partes, suben todas las que cambian. La 0.0.1 tenía tres números: aún no se contaban los menús.

## 0.2.0.2 (28 de diciembre de 2026)

La versión del refactor: se juega igual, con estos arreglos.

- **Fuego amigo:** en Armchair tus armas ya no dañan a tus naves, en ninguna batalla.
- **Repetir batalla:** empieza limpia, sin nada de la anterior y con la roca rota repuesta.
- **Sonar:** lanzar torpedos delata a quien los lanza y una explosión cercana ya no. La IA que oye un ping solo sabe desde
  dónde se lanzó, y el medidor de ruido marca lo mismo que oye la IA.
- **Astillero:** un hueco de defensa que dejas vacío sigue vacío al volver a ver la nave o guardarla.
- **Interno:** código y pruebas ordenados por sistemas, sin reglas repetidas.

## 0.1.0.1 (28 de diciembre de 2026)

El punto al que volver antes del refactor.

- **Naves:** llega Hadal (Vigilia, Sepulcro y Tenebrario, con la superarma Apagavelas), y la Forja estrena modelos.
- **Armas:** munición inteligente en lugar de la explosiva, flak que implosiona, antiproximidad repartidas de nuevo y con menos
  alcance, y bengalas más rápidas y amplias.
- **Batalla:** formaciones que lidera la nave más grande, marcha atrás tan rápida como avanzar, cambios de cámara y controles,
  sonido (explosiones, cañonazos de la Forja y ping) y volumen en la pausa.
- **Menús:** elegir rango, glosario (Movimiento y Formaciones, con práctica), editor de naves y título con las naves de Hadal; la
  escaramuza empieza en el astillero, ordenado por clases.
- **Interno:** versiones con cuatro números, y herramientas y agentes de pruebas, rendimiento, modelos y sonidos.

## 0.0.1 (23 de diciembre de 2026)

Primera versión numerada: el punto de partida.

- **Se juega:** pantalla de título con Atacar, Defender, Escaramuza y Astillero; victoria y derrota.
- **La Forja de Batis:** Ascua, Martillo y Crisol, con torretas, torpedos, antiproximidad, bengalas y el Aliento.
- **Batalla:** formaciones y rutas, marchas, sonar pasivo y ping, niebla de guerra con tres dificultades, blindaje por zonas,
  roca que tapa y se rompe, e IA estándar.
- **Mapas:** relieve por zonas y escaramuzas simétricas de seis tipos.
- **En prueba:** naves sin escudo y puntería calculada al alcance máximo.
