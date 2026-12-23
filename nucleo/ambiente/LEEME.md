# Herramientas de ambiente

Herramientas de editor para construir los mapas de batalla del Abismo y su atmósfera. Siguen la biblia: `biblia/mundo/abismo.md`, `biblia/mundo/ecologia.md`, `biblia/juego/sonar-y-vision.md` y `biblia/juego/batallas.md`.

Para verlas: abre `escenas/vitrina_ambiente.tscn` y pulsa **F6**.

| Tecla | Qué hace |
| --- | --- |
| WASD, flechas o arrastrar con los dos botones | Mover la cámara |
| Rueda | Zoom |
| Botón central + ratón | Girar |
| `0` | Atmósfera por zonas (lo normal) |
| `1`-`6` | Forzar un perfil: llanura, trinchera, fumarola viva, zona muerta, sima, chasmo |
| `F` | Volver a la flota (escala: Crisol 180 m, Martillo 60 m, Ascua 15 m) |
| `7` / `8` / `9` | Ir a la fumarola, la sima o la zona muerta |

Con Terrain3D instalado, `godot --path . res://escenas/vitrina_ambiente.tscn -- --terrain3d` vuelca el mapa a un terreno temporal (en `user://`) para verlo con Terrain3D.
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

### Luces vivas

`LucesAmbiente` (nodo) reparte un campo de luces pequeñas y puntos que brillan sobre el fondo, y las hace latir despacio. Elige `tipo` (tapete de vida verde, vida de roca azul pálido o gemas en bruto violeta), `mapa` (el `MapaAbismo` sobre el que se apoyan), `cantidad`, `radio` y la fuerza de cada luz.

- Son puntos localizados, nunca una luz general. En las zonas muertas, ninguna.
- Son decorado: no abren la niebla de guerra ni delatan a nadie.
- `GestorLuces` les reserva una cuarta parte del presupuesto de luz: una batalla no las apaga.

## 2. Relieve: el fondo abisal

La batalla ocurre en un **tablero plano** (altura 0): las naves no cambian de profundidad. Un mapa es un **trozo del fondo de una trinchera gigantesca**, de unos 5 × 5 km. Las paredes de la trinchera quedan en los bordes y dentro se levantan formaciones de roca que dan la variedad táctica: rutas, cuellos de botella y roca que tapa el sonar y la línea de visión.

Escala de referencia: el Crisol mide 180 m y el Ascua 15 m.

| Pieza | Qué es |
| --- | --- |
| `MapaAbismo` | El mapa. Genera el relieve, la colisión y la máscara navegable, y comprueba que se pueda jugar. Se regenera solo al cambiar algo. |
| `FormacionMeseta` | Bloque de cima plana con paredes casi verticales y repisas. Se estira con `alargamiento` y se gira con el nodo. |
| `FormacionAgujas` | Grupo de columnas altas y estrechas. Las naves pequeñas pasan entre ellas; las grandes, no. |
| `FormacionCresta` (Path3D) | Muralla que sigue una curva. Con `pasos` deja huecos para cruzar. |
| `TallaTrinchera` (Path3D) | Abre paso a través de la roca. Con **tipo Chasmo** es un paso estrecho con vetas de cobre y bronce en las paredes. |
| `TallaLlanura` | Abre un hueco amplio e irregular en la roca. |

Botones de `MapaAbismo` en el inspector:

- **Esbozar mapa**: propone un borrador con mesetas, agujas y crestas al azar (cuántas, en el grupo «Esbozo»). Respeta lo puesto a mano y deja libres los despliegues. Cambia `semilla_esbozo` para otro borrador.
- **Regenerar relieve**: rehace la malla.
- **Volcar a Terrain3D**: pasa el borrador a un terreno de Terrain3D para esculpirlo y pintarlo a mano (ver abajo).

**Mapas iguales para los dos bandos:** `simetria` en `MapaAbismo` junta las dos mitades (oeste y este) reflejadas (`ESPEJO`) o giradas media vuelta (`GIRO`). Basta con poner las formaciones en una mitad; las zonas de atmósfera y las luces no se copian.

`MapaEscaramuza.crear(semilla, simetría, lado)` genera un mapa entero así, con salidas protegidas, algo en el centro que lo parte en rutas y una fumarola por bando. Lo usa la escaramuza. La semilla decide uno de seis tipos (un cuarto argumento lo fuerza):

| Tipo | Cómo se juega |
| --- | --- |
| Meseta partida | Rodear la meseta por el norte o el sur, o atajar por un chasmo estrecho |
| Bosque de agujas | Emboscadas entre columnas de roca, alrededor de un peñasco |
| Las dos mesetas | Tres rutas anchas, con una sima en la del centro |
| El anillo | Una sima rodeada de cuatro mesetas, con cuatro entradas, o darle la vuelta entera |
| La muralla | Una cresta de pared a pared con un paso ancho y dos estrechos |
| Tres corredores | Dos crestas a lo largo; en los mapas mayores, con un hueco para cambiar de corredor |

Un reparto solo vale si un Crisol puede ir de una salida a la otra por dos caminos o más, si las salidas quedan despejadas y si se llega a las fumarolas. Tras tocar el generador, mira `escenas/hoja_mapas.tscn` (F6, flechas para cambiar de página): enseña ocho mapas de cada tipo y simetría.

Validación: si un despliegue cae dentro de la roca, si los bandos no pueden llegar el uno al otro o si el mapa está demasiado cerrado, sale un aviso en la salida del editor.

Otros parámetros:

- **Bordes**: qué lados tienen pared de trinchera, su ancho y su altura.
- **Paredes**: cómo suben las paredes: casi vertical hasta la primera repisa y después en escalones. Las formaciones usan la misma proporción.
- **Suelo**: el relieve suave del fondo y el talud al pie de las paredes.

Para el juego, `MapaAbismo` responde `es_navegable(punto)` y `altura_en(punto)`. La colisión sirve para los rayos de línea de visión de la dificultad Comandante.

Mapa de ejemplo: `escenas/mapas/mapa_prueba.tscn` (5 × 5 km). Despliegues al oeste y al este, una gran meseta central atravesada por un chasmo, una cresta con pasos en cada flanco y campos de agujas en las dos rutas. Se vuelve a generar con:

```sh
godot --headless --path . -s res://herramientas/generar_mapa_prueba.gd
```

## 3. Terrain3D: esculpir y pintar a mano

[Terrain3D](https://github.com/TokisanGames/Terrain3D) es un addon libre de terreno: niveles de detalle, esculpido, pintado de texturas, agujeros e instanciado de rocas. No viene en el repositorio porque lleva binarios para cada sistema.

Instalarlo (una vez):

1. En Godot, pestaña **AssetLib** → busca **Terrain3D** → Descargar → Instalar.
2. **Proyecto → Configuración del proyecto → Plugins**: activa Terrain3D y reinicia el editor.
3. Crea el recurso de texturas: `godot --headless --path . -s res://herramientas/generar_texturas_terreno.gd`.

Flujo de trabajo:

1. Abre el mapa, selecciona el nodo `MapaAbismo` y prepara el borrador (formaciones a mano o **Esbozar mapa**).
2. Pulsa **Volcar a Terrain3D**. Se crea un hijo `Terreno` con los datos en `escenas/mapas/terreno_<mapa>/`. El mapa deja de dibujar su propia malla.
3. Esculpe y pinta con las herramientas de Terrain3D. La navegación se lee del terreno: lo que quede por debajo de `umbral_navegable` (25 m) es navegable.
4. Las paredes salen de roca y el fondo de sedimento sin pintar nada: el material mezcla las dos texturas por pendiente. Las vetas de los chasmos van en el mapa de color.

Ojo: volver a volcar sobrescribe lo esculpido.

Los datos de Terrain3D de un mapa de 5 km ocupan decenas de MB. Conviene guardarlos con Git LFS.

## Provisional

- La fumarola y las gemas de titán del mapa de ejemplo son marcadores. Las piezas de bioma de verdad son la siguiente herramienta.
- La vitrina tiene un nodo `Flota` con el Crisol, el Martillo y cuatro Ascuas junto al despliegue oeste. Se ve también en el editor: selecciónalo y pulsa F para centrar la vista.
- Las texturas de sedimento y roca son procedurales (`herramientas/generar_texturas_terreno.gd`). Se sustituyen por texturas pintadas o escaneadas cuando las haya.
