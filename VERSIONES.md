# Versiones de Abysmal

La última cerrada está arriba. El número vive en `project.godot` (`config/version`), sale en la pantalla de título y cada
versión tiene su etiqueta en Git (`v0.0.1`). Las cierra el agente [`guardian-codigo`](.claude/agents/guardian-codigo.md)
cuando Mariano lo pide; un pull request normal no toca este archivo ni el número.

Los tres números son `GENERAL.CAMPAÑA.BATALLAS`:

- **General:** la versión del juego entero. Solo sube cuando lo decide Mariano.
- **Campaña:** el tablero entre batallas (ciudades, economía, investigación, eventos). En 0 hasta que haya campaña.
- **Batallas:** lo que se juega en combate (naves, armas, sonar, IA, mapas, interfaz de batalla) y el astillero.

Cada número cuenta lo suyo y ninguno vuelve a 0 cuando sube otro: con 0.0.7, la primera campaña da 0.1.7. Si una versión cambia
la campaña y las batallas, suben los dos.

## 0.0.1 (23 de diciembre de 2026)

Primera versión numerada: el punto de partida.

- **Se juega:** pantalla de título con Atacar, Defender, Escaramuza y Astillero; victoria y derrota.
- **La Forja de Batis:** Ascua, Martillo y Crisol, con torretas, torpedos, antiproximidad, bengalas y el Aliento.
- **Batalla:** formaciones y rutas, marchas, sonar pasivo y ping, niebla de guerra con tres dificultades, blindaje por zonas,
  roca que tapa y se rompe, e IA estándar.
- **Mapas:** relieve por zonas y escaramuzas simétricas de seis tipos.
- **En prueba:** naves sin escudo y puntería calculada al alcance máximo.
