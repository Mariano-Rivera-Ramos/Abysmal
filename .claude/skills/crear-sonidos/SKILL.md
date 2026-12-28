---
name: crear-sonidos
description: >
  Hace y corrige sonidos de Abysmal en rondas que dirige Mariano, y genera la página HTML para escucharlos en el móvil: un sonido por
  tamaño, «Disparar», «Disparar 8», comparación con la ronda anterior y notas para copiar al hilo. Úsala cuando pida un sonido nuevo
  (explosiones, armas, motores, casco, sonar, interfaz, ambiente), cambiar uno, pegue las notas de la página («Sobre «…»:») o pida «el
  HTML de sonidos». No mete sonidos en el juego.
---

# Crear sonidos con la dirección de Mariano

Él dirige de oído y tú traduces a cambios concretos. No puedes oír: mides, miras espectrogramas y nunca dices que algo suena bien ni
que lo has escuchado.

## 1. El encargo

Saca de la biblia y del código qué es, de qué facción, qué tamaños tiene en el juego y cuánto dura su efecto visual. No preguntes lo que
puedas leer: supón lo demás, dilo y enseña una primera ronda, que se corrige más rápido que una lista de preguntas. Si hay varios
tamaños, haz uno por tamaño; el sonido ya aprobado se queda intacto y los demás salen de él.

## 2. Usa todo lo que hay

Mira por este orden y combina; empezar de cero es lo último.

| Qué | Dónde | Para qué |
| --- | --- | --- |
| Aprobados y sus diseños | PF: `sonidos/<nombre>/direccion.md` dice cuáles son y dónde están · `herramientas/sonidos/ejemplos/` | Partir de lo que ya le gustó |
| Piezas | `herramientas/sonidos/explosiones.py` | Golpe, rugido, burbuja, hervor, fracturas, tapar bajo el agua |
| Síntesis en Python | PF: `sonidos/implosion-hadal/`, `explosion-batis/`, `desde-cero/`, `sintesis/` | Base propia: `explosiones.py base` saca variantes. No se editan |
| Tamaños de esas síntesis | PF: `sonidos/paginas/sonidos_por_tamano.py` | Qué parámetros cambiar para hacerlas más grandes o pequeñas |
| sfx-skill | `$SFX/../SKILL.md` y `references/`, tras `preparar.sh` | Recetas y capas: interfaz, ciencia ficción, impactos, ambiente, bucles, voces |
| Grabaciones CC0 | `sfx samples --find "creaking metal" --passing` | Hielo, metal, agua, vapor, máquinas |
| Packs de Freesound | PF: `sonidos/freesound/LEEME.md` | Elegidos por uso. Hay que bajarlos con sesión iniciada: si uno hace falta, pídeselo a Mariano con el enlace |
| Oficio de las explosiones | [`sonido-explosiones`](../../agents/sonido-explosiones.md) | Léelo si algo revienta. Lo que Mariano ya rechazó y las trampas valen para cualquier sonido |
| Mezcla | skill `audio-design` | Solo cuando haya que repartir volumen entre muchos sonidos |

PF es `/mnt/project-files/`. Grabaciones, solo CC0 o nuestras.

## 3. Hacerlo

```sh
herramientas/sonidos/preparar.sh /tmp/sonidos          # una vez por contenedor
. /tmp/sonidos/entorno; export PYTHONPATH=herramientas/sonidos:$SFX
$PY <diseño>.py /tmp/d.json && sfx render /tmp/d.json --output /tmp/r --no-page && sfx check /tmp/r
sfx spectrogram /tmp/r --all-variants --output /tmp/png
```

Tres variantes por sonido, para que no canse al repetirse; en un bucle basta una. Mira todos los espectrogramas. Si es una explosión, pasa
también `revisar_explosion.py`. Para que algo sea más grande: más grave, más largo y con más cuerpo, no solo más fuerte.

## 4. La página

Un `pagina.json` junto a los WAV (campos en la cabecera de `pagina.py`) y:

```sh
$PY herramientas/sonidos/pagina.py <carpeta>/pagina.json <carpeta>/<nombre>.html
```

- Título con el sonido y la ronda («Batis, ronda 4»): encabeza las notas que él pega, y así se sabe de qué versión habla.
- Agrupa por tamaño y pon los torpedos aparte. Color: Forja `#ff9a4d`, Hadal `#8fd0ff`.
- Desde la segunda ronda, `antes` apunta a los WAV de la anterior en lo que haya cambiado, y la nota dice qué cambió.
- `golpe` es el segundo en que estalla. Con `bucle` no hay «Disparar 8». Cambia `boton` si no es un disparo («Tocar», «Encender»).
- Hay otro generador, el de PF `sonidos/paginas/`, de antes de esta skill: no lo uses, solo sirve para rehacer aquellas dos páginas.
- El segundo de silencio delante lo pone la página: los WAV van sin él, listos para el juego.
- Si cambias `plantilla.html`, prueba todos los botones con Playwright en tamaño iPhone antes de entregar.

## 5. Dónde se guarda

En PF, `sonidos/<nombre>/ronda-<n>/`: WAV, diseño, `pagina.json` y página. No pises una ronda. En `sonidos/<nombre>/direccion.md`, una
línea por ronda: qué pidió con sus palabras, qué cambiaste y qué quedó aprobado. Léelo antes de tocar un sonido que ya existe.

Crea la página también como Artifact (la herramienta que publica desde archivos, con la página como `index.html`) y entrega el enlace junto
al archivo: una de 2,5 MB no se le abrió a Mariano en el iPhone como archivo adjunto. Con el enlace o el archivo, en pocas líneas, qué cambió, qué es nuevo y qué debería juzgar de oído.

## 6. Traducir su dirección

Cambia solo lo que pide y compara lo demás por medidas con la ronda anterior: si algo más se movió, dilo.

| Dice | Suele ser |
| --- | --- |
| Más grave, tapado, «muffeado», como bajo el agua | Quitar agudos sobre 750 Hz **a todo el sonido** y reponer volumen con `tapar --subir`. No es bajarlo |
| No se oye, se distingue poco | Falta energía entre 250 y 700 Hz, lo que saca un móvil. No es subir el volumen |
| Suena a martillo, disco, xilófono | Una capa con notas sueltas: busca la raya horizontal en el espectrograma y quita esa capa. Si no se ve, mira en qué recipiente se grabó: compara el espectro medio de las variantes y busca el pico que se repite |
| Se pierden cuando suenan muchas | Más cuerpo en el golpe y menos cola |
| Suenan a audios distintos | Las partes no pasan por el mismo filtro ni tienen el mismo volumen |
| No concuerda con la explosión | Sacar los tiempos del código del efecto, no de la intuición |

Si algo se puede leer de dos maneras, elige una, dilo y sigue. Lo que apruebe o rechace y valga para otros sonidos, añádelo a esta
tabla o al agente de explosiones en un pull request, para no tropezar dos veces.
