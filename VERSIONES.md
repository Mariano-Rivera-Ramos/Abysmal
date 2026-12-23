# Versiones de Abysmal

La última cerrada está arriba. El número vive en `project.godot` (`config/version`), sale en la pantalla de título y cada
versión tiene su etiqueta en Git (`v0.0.1`). Las cierra el agente [`guardian-codigo`](.claude/agents/guardian-codigo.md)
cuando Mariano lo pide; un pull request normal no toca este archivo ni el número.

- **0.0.X**: arreglos, ajustes y piezas nuevas mientras el juego sea un conjunto de pruebas.
- **0.X.0**: un hito que cambia lo que se puede jugar (por ejemplo, la primera campaña o la segunda facción).
- **1.0.0**: el juego publicado.

## 0.0.1 (23 de diciembre de 2026)

Primera versión numerada: el punto de partida.

- **Se juega:** pantalla de título con Atacar, Defender, Escaramuza y Astillero; victoria y derrota.
- **La Forja de Batis:** Ascua, Martillo y Crisol, con torretas, torpedos, antiproximidad, bengalas y el Aliento.
- **Batalla:** formaciones y rutas, marchas, sonar pasivo y ping, niebla de guerra con tres dificultades, blindaje por zonas,
  roca que tapa y se rompe, e IA estándar.
- **Mapas:** relieve por zonas y escaramuzas simétricas de seis tipos.
- **En prueba:** naves sin escudo y puntería calculada al alcance máximo.
