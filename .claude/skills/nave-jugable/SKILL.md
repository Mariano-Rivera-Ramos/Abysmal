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

## 1. La biblia primero, y preguntar lo que falte

Lee la entrada de la facción, `biblia/tecnologia/naves.md` y las cuatro preguntas de `biblia/README.md`. **Si la facción no tiene esa
nave decidida, para** y díselo a Mariano: esta skill no inventa naves. Antes de tocar Godot, la biblia tiene que decir de esta nave:

- qué gema usa, cuándo la capta el sonar, qué luz emite y cómo se reconoce desde la cámara estratégica;
- para qué sirve, qué sacrifica y cómo la responde el rival.

La skill fija las preguntas, no las respuestas: la luz y la silueta salen de la facción, no de la Forja. La Forja brilla constante,
Hadal apenas brilla y la electricidad parpadea.

Lo ya decidido no se pregunta. Lo que falte, en **una sola** tarjeta con una propuesta recomendada:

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

La vitrina del inicio se olvidó con Hadal. La tabla puede quedarse vieja, así que manda la búsqueda; si sale un sitio nuevo, añádelo
aquí en el mismo pull request:

```sh
grep -rnE 'vigilia|diseno_ascua' --include=*.gd --include=*.py --include=*.md .
```

| Sitio | Qué hacer |
| --- | --- |
| `escenas/titulo.gd` (`NAVES`) y `_prueba_titulo` | Añadirla: es la vitrina del inicio |
| Editor (`AjustesEditor.catalogo`) | Sale sola de la carpeta; comprobar que aparece |
| `herramientas/capturas_naves.gd` (`NAVES`) | Añadirla, y su afinación si la facción es nueva |
| `herramientas/medir_modelos.gd` (`CASOS`) | Añadirla junto a su equivalente, con las mismas copias |
| Duelos (`herramientas/medir_duelos.gd`) | Entra sola por su `diseno_*.tres`; comprobar que sale en el dashboard |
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
3. Capturas: `capturas_naves.gd -- --salida=<carpeta> --solo=<naves>`. Pide a la vez su equivalente de las
   otras facciones y compara las `_estrategica`: se tiene que distinguir por silueta y luz, no solo por el color. Esa comparación la
   ve Mariano antes de fusionar.
4. Subir a la rama los `.glb` con sus `.import`, `.blend`, horneados, `.tres`, `.uid` nuevos y las capturas en JPG. Los PNG de prueba
   no: si entran en un commit, engordan el repositorio aunque luego se borren.

Con la rama subida, y **de uno en uno** (si otro hilo usa Venator, acuerda el turno con él):

- [`probador`](../../agents/probador.md): pruebas, y que carguen `titulo`, `editor` y `batalla_editor`.
- `medir_modelos.tscn` y [`vigilante`](../../agents/vigilante.md): necesitan el PC libre, así que pídele a Mariano el rato.
- `herramientas/probador/duelos.ps1 -Ref <rama>`: el dashboard de duelos de frente y de lado contra todas (`CLAUDE.md`, «Equilibrio»).
- [`guardian-codigo`](../../agents/guardian-codigo.md), que va en la nube.

## 6. Entregar

Capturas, y una tabla con dotación, triángulos y mallas frente a su equivalente, FPS y el dashboard de duelos. Después: qué se añadió que no estaba
en el dibujo, qué es provisional y qué falta. Da los duelos con lo que no cuentan; no cambies números sin él.
Cuando se fusione, ofrécele poner su copia al día con la skill `actualizar-mi-pc`.
