---
name: nave-jugable
description: >
  Lleva una nave de Abysmal de maqueta de Blender (o de idea ya modelada) a nave que pelea en Godot: versión ligera, anclajes y
  zonas, armas, ficha, pruebas, FPS, equilibrio y todos los sitios donde tiene que salir. Úsala cuando Mariano pida meter una
  nave en el juego, hacerla jugable, ponerle ficha o armas, o añadir las naves de una facción. Para pasar de un dibujo a la
  maqueta, antes va el agente modelador-concepto.
---

# De maqueta a nave jugable

Ejemplo completo: las tres naves de Hadal, PR 101. Trabaja en la rama del hilo; todo lo que abre Blender o Godot va en Venator.

## 1. Preguntar lo que solo decide Mariano

Lee en la biblia la entrada de la facción, `biblia/tecnologia/naves.md` y las cuatro preguntas de `biblia/README.md`. Lo que ya esté
decidido no se pregunta. Lo que falte, en **una sola** tarjeta con una propuesta recomendada:

- **Dotación:** cuántas torretas y de cuántos cañones, dónde van, tubos de torpedos y antiproximidad. Mira la maqueta: una cúpula
  o un cañón pequeño del dibujo puede ser torreta, antiproximidad o adorno, y eso lo dice él.
- **Equivalente:** a qué nave de la Forja se parece (Ascua, Martillo o Crisol). De ella salen vida, velocidad y tonelaje de partida.
- **Lo que es distinto de verdad:** un arma o superarma nueva. Si no está programada, va en otro encargo; mientras, la nave dispara
  como su equivalente y se dice.

Sigue con la propuesta mientras contesta: cambiar la dotación después es cambiar una tabla.

## 2. Versión ligera

La maqueta no vale para el juego: lo que más pesa no son los triángulos, sino las más de mil piezas sueltas.

- Hadal: añade la nave a `NAVES` de `herramientas/blender/hadal_juego.py`. Otra facción: saca antes a un módulo común lo que las dos
  usen de ese script, en vez de copiarlo. Las de la Forja salen de `kit_forja.py`.
- Piezas unidas en una malla por función; suciedad, nieve y juntas, en `casco_forja.gdshader` con el horneado. Si el sombreador
  necesita algo nuevo, apagado de serie para que las demás naves no cambien.
- Las luces de la nave son `gema_*`, sin lámparas: así tienen los mismos estados y se apagan al hundirse.
- Eslora en metros reales, la de su equivalente. Nombres `anc_`, `mov_`, `gema_` y `zona_`: tabla en `README.md`. Hacen falta las
  seis zonas, una torreta `anc_` con su `mov_` por cada una de la dotación, y `anc_motor_01`, `anc_nucleo_01` y `anc_sensor_01`.
- **Topes:** ni más triángulos ni más superficies que su equivalente (línea `PESO`). Silueta igual a la maqueta: `--silueta` dio
  un 98,5 % o más en Hadal. Si baja, se ha perdido una forma, no un detalle.

## 3. Ficha y armas

- Una tabla por facción, como `NAVES` de `herramientas/generar_hadal.gd`: copia los datos de su equivalente y escribe solo lo que
  cambia. Los `.tres` no se editan a mano, porque el generador los pisa.
- Salen `datos/cascos/<facción>/<nave>.tres` y `diseno_<nave>.tres`, y `datos/armas/<facción>/`. La facción necesita su afinación en
  `datos/afinaciones/`.
- Orden: importar los GLB, generador, importar otra vez.

## 4. Todos los sitios donde sale

Aquí es donde se olvidan cosas: con Hadal, la vitrina del inicio quedó fuera y hubo que pedirla aparte. Empieza por buscar dónde se
nombra a otra nave ya hecha:

```sh
grep -rnE 'vigilia|diseno_ascua' --include=*.gd --include=*.py --include=*.md .
```

| Sitio | Qué hacer |
| --- | --- |
| `escenas/titulo.gd` (`NAVES`) y `_prueba_titulo` | Añadirla: es la vitrina del inicio |
| Editor (`AjustesEditor.catalogo`) | Sale sola de la carpeta; comprobar que aparece |
| `herramientas/capturas_naves.gd` (`NAVES`) | Añadirla, y su afinación si la facción es nueva |
| `herramientas/medir_modelos.gd` (`CASOS`) | Añadirla junto a su equivalente, con las mismas copias |
| `herramientas/medir_duelos.gd` (`CASOS`) | Los dos sentidos contra su equivalente |
| `pruebas/ejecutar_pruebas.gd` | Peso, gemas, zonas, dotación y tonelaje, como `_prueba_modelos_hadal` |
| Astillero, escaramuza, Atacar y Defender | **Solo si Mariano lo pide.** Hoy son de la Forja |
| Biblia: facción, `naves.md`, `armas.md`, `datos-y-codigo.md`, registro | Lo decidido, y «en prueba» lo que son números de partida |
| `MAPA.md`, su versión visual y `README.md` | Rutas y órdenes nuevas |

En el pull request, di en cuáles sale y en cuáles no.

## 5. Venator

Un solo encargo de Remote Control en `C:\Program Files (x86)\GODOT`, en una copia propia de `%TEMP%` (`git worktree`), nunca en el
clon de Mariano, y con estas normas: no cerrar programas ajenos, no arreglar nada y copiar los errores literales.

1. Blender 5.3.1, `--background --factory-startup`: la versión ligera con horneado.
2. Godot: importar, generador, importar.
3. Capturas: `capturas_naves.gd -- --salida=<carpeta> --solo=<naves>`. Míralas tú: que se reconozca de lejos y no salga negra.
4. Subir a la rama los `.glb` con sus `.import`, `.blend`, horneados, `.tres`, `.uid` nuevos y las capturas en JPG. Los PNG de prueba
   no: si entran en un commit, engordan el repositorio aunque luego se borren.

Con la rama subida, y **de uno en uno** (si otro hilo usa Venator, acuerda el turno con él):

- [`probador`](../../agents/probador.md): pruebas, y que carguen `titulo`, `editor` y `batalla_editor`.
- `medir_modelos.tscn` y [`vigilante`](../../agents/vigilante.md): necesitan el PC libre, así que pídele a Mariano el rato.
- [`balanceador`](../../agents/balanceador.md): los duelos contra su equivalente, en los dos sentidos.
- [`guardian-codigo`](../../agents/guardian-codigo.md), que va en la nube.

## 6. Entregar

Capturas, y una tabla con dotación, triángulos y mallas frente a su equivalente, FPS y duelos. Después: qué se añadió que no estaba
en el dibujo, qué es provisional y qué falta. Si una nave destaca en los duelos, dale el número y una propuesta; no lo cambies sin él.
Cuando se fusione, ofrécele poner su copia al día con la skill `actualizar-mi-pc`.
