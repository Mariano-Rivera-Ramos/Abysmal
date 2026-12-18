# Herramientas de ambiente

Herramientas de editor para construir los mapas de batalla del Abismo y su atmósfera. Siguen la biblia: `biblia/mundo/abismo.md`, `biblia/mundo/ecologia.md`, `biblia/juego/sonar-y-vision.md` y `biblia/juego/batallas.md`.

Para verlas: abre `escenas/vitrina_ambiente.tscn` y pulsa **F6**.

| Tecla | Qué hace |
| --- | --- |
| WASD o flechas | Mover la cámara |
| Rueda | Zoom |
| Botón central + ratón | Girar |
| `0` | Atmósfera por zonas (lo normal) |
| `1`-`6` | Forzar un perfil: llanura, trinchera, fumarola viva, zona muerta, sima, chasmo |
| `7` / `8` / `9` | Ir a la fumarola, la sima o la zona muerta |
| `H` | Ocultar el texto |

## 1. Atmósfera

| Pieza | Qué es |
| --- | --- |
| `PerfilAtmosfera` (recurso) | Cómo se ve el agua en una zona: fondo, luz ambiente, luz de lectura, niebla, nieve marina, motas bioluminiscentes y brillo. Hay uno por zona en `datos/atmosferas/`. |
| `Atmosfera` (nodo) | Pone el perfil en la escena: crea el entorno, la luz y las partículas. Funciona igual en el editor y en el juego. |
| `ZonaAtmosfera` (nodo) | Un círculo del tablero con su propio perfil. La atmósfera se mezcla con él cuando la cámara mira dentro. En el editor se ven dos aros: el radio y el final del borde. |

Reglas que siguen los perfiles:

- **La oscuridad domina, pero se lee.** La niebla se mide desde el punto que mira la cámara, no desde la cámara, así que funciona igual con el zoom cerca o lejos. Lo que está lejos del foco se disuelve en un agua algo más clara que la roca, y las siluetas se recortan contra ella, como en la imagen de referencia.
- **La luz de lectura no es el sol.** En el Abismo no llega luz de arriba. Es una concesión de juego, tenue, para leer el relieve desde la cámara estratégica.
- **La vida brilla, el agua no.** Las motas vivas siguen la ecología: muchas en la fumarola viva, casi ninguna en el lado oscuro y **ninguna en la zona muerta**.

Para retocar un perfil, ábrelo en el inspector: los cambios se ven al momento en la escena abierta. Para volver a los valores de partida:

```sh
godot --headless --path . -s res://herramientas/generar_atmosferas.gd
```

## 2. Relieve: trincheras, chasmos y llanuras

La batalla ocurre en un **tablero plano** (altura 0): las naves no cambian de profundidad. El relieve da la variedad táctica con pasillos, cuellos de botella y paredes que tapan la línea de visión.

| Pieza | Qué es |
| --- | --- |
| `MapaAbismo` (nodo) | El mapa. Empieza como roca maciza y sus hijos la tallan. Genera la malla, la colisión y la máscara navegable. Se regenera solo al cambiar algo (botón «Regenerar relieve» en el inspector). |
| `TallaTrinchera` (Path3D) | Dibuja la curva desde la vista superior. Abre una trinchera de paredes verticales. Con **tipo Chasmo** es una conexión estrecha con vetas de cobre y bronce en las paredes. `perfil_ancho` hace cuellos de botella y ensanches a lo largo del recorrido. |
| `TallaLlanura` (Node3D) | Abre una llanura o una cuenca de forma irregular. Muévela y cambia su radio. |

Cómo se forman las paredes (parámetros de `MapaAbismo`):

- `altura_borde`: la pared sube casi en vertical hasta esta altura en `ancho_acantilado` metros.
- `repisas` y `fondo_repisas`: después sube en escalones hasta `altura_max`.
- `rugosidad_borde` y `rugosidad_roca`: ruido para que nada parezca hecho con regla.
- `talud` y `relieve_suelo`: un poco de derrubio al pie de las paredes. El fondo sigue siendo plano.

Para el juego, `MapaAbismo` responde `es_navegable(punto)` y `altura_en(punto)`, y `relieve.imagen_navegable()` da la máscara como imagen. La colisión va en la capa `capa_colision`: sirve para los rayos de la línea de visión de la dificultad Comandante.

El mapa de ejemplo está en `escenas/mapas/mapa_prueba.tscn`. Se puede editar a mano o volver a generar:

```sh
godot --headless --path . -s res://herramientas/generar_mapa_prueba.gd
```

## Provisional

- La fumarola y las gemas de titán del mapa de ejemplo son marcadores. Las piezas de bioma de verdad son la siguiente herramienta.
- La vitrina usa las naves de la Forja si están en `modelos/forja/` y, si no, el Vigía provisional.
