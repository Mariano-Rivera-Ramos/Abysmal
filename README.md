# Abysmal

RTS de combate submarino en un océano alienígena abismal. Proyecto de **Godot 4.7.2**.

La biblia del mundo está en [`biblia/`](biblia/README.md): es la referencia oficial. El diseño de las herramientas está en el documento del proyecto
«Abysmal: biblia de lore y arquitectura de herramientas».

## Abrir el proyecto

1. Abre Godot 4.7.2 y elige **Importar** → selecciona `project.godot`.
2. Pulsa **F5**: arranca la vitrina de gemas con el Vigía provisional.
   Teclas: `1`-`4` cambian el estado de las gemas, `Q`/`E` la afinación, espacio pausa.

## Estructura

| Carpeta | Contenido |
| --- | --- |
| `nucleo/datos/` | Resources del modelo de datos (`GemaDef`, `CascoDef`, `ModuloDef`, `ArmaDef`, `DisenoNave`, `PerfilDificultad`…) |
| `nucleo/gemas/` | Shader y material de gema, y `AplicadorGemas` |
| `nucleo/ambiente/` | Herramientas de ambiente: atmósfera por zonas y relieve de los mapas de batalla (ver su [LEEME](nucleo/ambiente/LEEME.md)) |
| `addons/abysmal_herramientas/` | Plugin de editor: importador de modelos (y, más adelante, Astillero y demás herramientas) |
| `datos/` | Datos de ejemplo (`.tres`), editables en el inspector |
| `modelos/` | Modelos GLB |
| `escenas/` | Escenas de prueba |
| `herramientas/` | Scripts que generan datos y modelos de ejemplo |
| `pruebas/` | Pruebas automáticas |

## Convención de nombres en Blender

Al importar un GLB, el plugin lee los nombres de los objetos:

| Prefijo | Qué es | Qué hace Godot |
| --- | --- | --- |
| `anc_<tipo>_NN` | Punto de anclaje (Empty). Tipos: `torreta`, `tubo`, `motor`, `sensor`, `popa`, `nucleo`, `organo` | Lo marca como anclaje; `CascoDef` lo lee con «actualizar anclajes» |
| `gema_<nombre>` | Malla de una gema | Le pone el material de gema (color y estado por instancia) |
| `mov_<nombre>` | Pieza móvil | Grupo `moviles` |
| `dmg_`, `lod1_`, `col_` | Daño, nivel de detalle, colisión | Grupos `variantes_dano`, `lod1`, `colision` |

## Cómo se calcula la firma

Ruido = ruido del casco + ruido por velocidad + Σ (potencia de la gema × ruido por potencia × multiplicador del estado × (1 − amortiguación)) + ruido mecánico de cada módulo. La luz se calcula igual. El eco suma el eco de cada gema por (1 − amortiguación).

## Comandos útiles

```sh
# Pruebas
godot --headless --path . -s res://pruebas/ejecutar_pruebas.gd
# Regenerar el modelo provisional y los datos de ejemplo
godot --headless --path . -s res://herramientas/generar_modelo_provisional.gd
godot --headless --path . --import
godot --headless --path . -s res://herramientas/generar_datos_ejemplo.gd
```
