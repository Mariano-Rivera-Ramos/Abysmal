# Abysmal

RTS de combate submarino en un océano alienígena abismal. Proyecto de **Godot 4.7.2**.

La biblia del mundo está en [`biblia/`](biblia/README.md): es la referencia oficial. El diseño de las herramientas está en el documento del proyecto
«Abysmal: biblia de lore y arquitectura de herramientas».

## Abrir el proyecto

1. Abre Godot 4.7.2 y elige **Importar** → selecciona `project.godot`.
2. Pulsa **F5**: arranca la pantalla de título (ver [abajo](#pantalla-de-título)). Para las gemas, abre `escenas/vitrina_gemas.tscn` y
   pulsa **F6**: sale la vitrina con la Ascua de la Forja (Tab pasa al Martillo, al Crisol y al Vigía provisional).
   Teclas: `F` flota a escala, `1`-`4` estado de las gemas, `Q`/`E` afinación, `W`/`S` empuje, `L` modo silencio,
   `A` Aliento de Batis (el Crisol se queda 5 s sin energía), espacio pausa.

## Polígono de tiro (ataques de la Forja)

Abre `escenas/poligono_tiro.tscn` y pulsa **F6**. Ascua, Martillo y Crisol disparan a tres blancos.
Teclas: `1`-`3` elige nave (`4` las tres), `Tab` blanco, `Espacio` fuego libre de torretas, `O` orientar,
`T` torpedos (gira y lanza), `A` Aliento de Batis, `X` los blancos lanzan torpedos (antiproximidad),
`P` purga, `D` distancia (300 / 500 / 750 m), `V` vista, `R` reinicia esperas, `Y` arcos de tiro sí / no. Botón derecho gira la cámara.
La nave elegida enseña sus arcos de tiro: un solo contorno con todo lo que alcanzan sus cañones principales (no hacia dónde
apuntan ahora), sin Aliento, torpedos ni antiproximidad. Con varias naves elegidas solo se ve el relleno suave de la zona que
cubren entre todas.

Capturas automáticas: `godot --path . res://escenas/poligono_tiro.tscn -- --capturas=arte/renders/combate`.

## Generador de explosiones

Abre `escenas/prueba_explosiones.tscn` y pulsa **F6**. Un Martillo de blanco y cada receta de `datos/explosiones/` detonando
contra su costado. Teclas: `1` golpe directo, `2` contacto, `3` proximidad, `4` mina, `5` secundaria, `6` derribo, `7` torpedo
de la Forja, `8` láser y `9` flak de Hadal (recetas sacadas del arma), `Espacio` o clic detonar, `R` repetir cada 3 s, `+`/`-` tamaño,
`D` distancia al casco (0 / 8 / 25 / 60 m; lejos no salta metal), `F` distancia de tiro (solo `7`, `8` y `9`: la caída del arma),
`C` color del elemento, `E` capa de Effekseer sí / no (para comparar). Botón derecho gira la cámara.

Capturas automáticas: `godot --path . res://escenas/prueba_explosiones.tscn -- --capturas=<carpeta>` (añade `--sin-effekseer` para las de antes).

## Ataques contra un Arca enemiga (con niebla)

Abre `escenas/prueba_ataque_arca.tscn` y pulsa **F6**. Tu flota de la Forja (con el movimiento y las formaciones de
`prueba_movimiento`) contra un Arca enemiga quieta (un Crisol zafiro), con la niebla de guerra. Cada disparo abre la niebla
donde brilla. Teclas, además de las del movimiento: `Espacio` alto el fuego de las elegidas sí / no, `Q` torpedos (salen de la formación,
giran y lanzan), `E` superarma del Arca propia (Aliento de Batis o Apagavelas), `P` purga, `X` el Arca dispara, `V` nivel de niebla (Armchair / Staff / Línea),
`N` niebla sí / no, `O` (en Línea) sin círculos de luz: sin el realce de lo que ves ni la luz de lectura de las naves;
alumbran gemas, motores, disparos y explosiones sobre una luz general tenue (`Atmosfera.luz_general_natural`) (`--sin-circulos` en las capturas; `--solo-aliento` saca solo el disparo del Aliento; `--solo-apagavelas`, el de un Tenebrario; `--solo-bengala`, la bengala y la caída de su brasa; `--solo-hundimiento`, tres naves que se hunden), `C` recuadros, `B` apuntar bengalas, `J` enemigos en sigilo, `K` ping (sonar activo) de una de las elegidas, `Z` cámara al Arca, `R` reinicia daño y esperas y repone las naves hundidas, `Y` arcos de tiro de las elegidas sí / no. Una orden de movimiento devuelve
las naves a la formación.

Marchas: clic derecho en el mapa mueve en **sigilo** (media velocidad; el sonar pasivo enemigo no la oye moverse,
aunque disparar la delata) y doble clic a **toda máquina**. `U` enciende la **sobremarcha**: +30 % sobre toda máquina
durante 20 s como mucho; luego el motor se recalienta y hay que esperar a que se enfríe (20 s) para volver a pedirla
(el camino se dibuja cian, ámbar o rojo). `J` pone a los enemigos en sigilo, para ver que el sonar deja de oírlos. Órdenes de ataque, como en Age of Empires: **clic derecho sobre un enemigo** (que se vea, o su marca de sonar) y las
elegidas lo atacan: se acercan hasta tenerlo a tiro, disparan y lo siguen si se mueve (doble clic, a toda máquina). El
objetivo dura hasta la siguiente orden: un clic de movimiento lo suelta. Sin objetivo marcado, cada nave dispara sola al
enemigo visible más cercano que tenga a tiro; en Línea solo se ve lo que alumbra algo, así que no delata a ciegas.
El **alto el fuego** (`Espacio` o el botón Fuego apagado) calla las torretas y anula los torpedos que esperaban a que la nave
girara; se mantiene aunque la nave se mueva y se levanta con la misma tecla o con una orden de ataque. La antiproximidad
sigue defendiendo.

Arrastrar con el botón derecho elige hacia dónde miran al llegar. Con varias naves se traza el frente, como en Total War:
de izquierda a derecha miran hacia el fondo de la pantalla y de derecha a izquierda hacia la cámara. Con una sola, va a
donde empieza el arrastre y mira hacia el cursor; si empieza sobre ella, gira en el sitio.

Con el botón izquierdo y el derecho pulsados a la vez, arrastrar mueve el mapa, como `WASD` o las flechas; no elige naves
ni da órdenes. `Retroceso` dos veces seguidas vuelve a la cámara predeterminada, sobre tu flota. Las dos cosas valen en todas
las escenas que usan `escena_mapa.gd` (en la demostración, `Retroceso` es el capítulo anterior). `F` lleva la cámara a las
naves elegidas; sin ninguna elegida, a tu Arca.

Capturas automáticas: `godot --path . res://escenas/prueba_ataque_arca.tscn -- --capturas=arte/renders/ataque_arca`.

## Interfaz de batalla (Mando clásico)

Abre `escenas/prueba_ui_batalla.tscn` y pulsa **F6**. La misma prueba de ataque al Arca, con 8 naves (1 Crisol, 3 Martillos y 4 Ascuas) y la interfaz de
batalla del boceto A, al estilo Total War: medidor de **sonar de la flota** (Oculta, En el sonar, Delatada)
arriba a la izquierda; reloj y estado del Arca enemiga arriba; **minimapa** con el barrido del sonar abajo a la izquierda
(clic izquierdo lleva la cámara, clic derecho mueve a las elegidas en sigilo); una **tarjeta por nave** con
casco, calor del motor y torpedos (clic elige, `Mayús` suma, doble clic va a la nave; pestañas por grupo); y los
**botones de órdenes** abajo a la derecha (formación, sigilo, toda máquina, sobremarcha, fuego, torpedos, Aliento,
purga, bengala, ping), en un panel que se arrastra por su cabecera y se pliega con **Plegar**. Las teclas de la prueba de ataque
siguen igual; `H` oculta la interfaz. **Bengalas** (botón o `B`): salen tantos círculos junto al cursor como bengalas
cargadas (una por nave elegida, recarga de 15 s); clic izquierdo pone cada zona, derecho quita la última, y otro clic
izquierdo sobre la última (o en cualquier sitio con todas puestas, o `B`) las dispara. Un doble clic izquierdo sin zonas repite
la salva anterior y `Esc` sale. Menos en Línea, un círculo rayado enseña lo que alumbrará cada una. **Aliento sin naves elegidas** (botón o `E`): pasa de un Arca a otra, con la cámara y el camino del
disparo; clic izquierdo dispara hacia el cursor, derecho sale o cancela la carga (`--solo-apuntar-aliento` en las capturas).
El daño baja el casco (= un tercio de la potencia del núcleo; 20 el Ascua); al acabarse, la nave se hunde y su tarjeta desaparece.
Empieza en Línea **sin círculos de luz**, para juzgar cómo se ve la batalla: alumbran gemas, motores, fogonazos y
explosiones, sobre una luz general tenue y verde azulada; `O` vuelve a poner los círculos. Arriba a la derecha, tres botones de **dificultad** (Armchair,
Staff, Línea) reinician el escenario con la niebla y la luz de ese nivel: flota en su salida, enemigos sin daño,
niebla y contactos borrados y reloj a cero. El enemigo espera quieto en dos grupos, y en cuanto disparas
a una nave responde su grupo entero (`X` los despierta o los duerme a todos): una **avanzada** (1 Martillo y 2 Ascuas) a unos 750 m de la salida, con un Ascua que lanza pings y así se delata, y la
**armada** (el Crisol y 2 Martillos) en la llanura del este, detrás de la meseta central.
La batalla **termina** cuando se hunde el Crisol enemigo (victoria, aunque queden otras) o toda tu flota (derrota). El panel
del resultado deja repetirla o seguir mirando el mapa.

Capturas automáticas: `godot --path . res://escenas/prueba_ui_batalla.tscn -- --capturas=arte/renders/ui_batalla` (con `--solo-final`, solo los paneles
de victoria y derrota; con `--solo-ping`, un ping tuyo y otro enemigo).

## Batalla de defensa (la IA ataca)

Abre `escenas/batalla_defensa.tscn` y pulsa **F6**. La misma interfaz y el mismo mapa, al revés: una armada enemiga (1 Crisol, 2 Martillos y
4 Ascuas) con la IA estándar sale del este hacia tu posición, y tú la defiendes con 1 Crisol, 3 Martillos y 6 Ascuas. Va
directa a tu punto de salida, pero a tus naves solo las persigue si las oye o las ve: puedes esperarla callado o
salir a emboscarla. Ganas al hundir su Crisol y pierdes al quedarte sin naves. `X` para a la armada o la pone en marcha.

Capturas automáticas: `godot --path . res://escenas/batalla_defensa.tscn -- --capturas=arte/renders/defensa`.

## Escaramuza (mapas simétricos)

Entra desde el título: primero el astillero, donde eliges tu facción y los módulos, y después (`escenas/escaramuza.tscn`) las dos flotas, la
facción enemiga, la dificultad y el mapa. Cada flota lleva el Arca de su facción y hasta seis naves más; el tope es `MAX_ESCOLTAS` en
`nucleo/datos/ajustes_escaramuza.gd`. El mapa se genera
a partir de su número, igual para los dos bandos: girado media vuelta o en espejo, en tres tamaños (3,6, 4,6 y 5,6 km). El mismo
número da siempre el mismo mapa. **Astillero** (o `Esc`) vuelve al astillero, y lo elegido sigue como lo dejaste. **Empezar** abre `escenas/batalla_escaramuza.tscn`: tú sales al oeste, y la IA sale del este a por ti. Se gana al
hundir el Arca enemiga. `Esc` deja repetir la batalla o volver a elegir mapa y flotas. Las teclas de prueba (quitar la niebla,
parar a la IA, reponer naves…) no hacen nada aquí.

Capturas automáticas: `godot --path . res://escenas/escaramuza.tscn -- --capturas=<carpeta>` (18 mapas) y lo mismo con `batalla_escaramuza` (una batalla entera; con `--propia=hadal` y `--enemiga=hadal` se eligen las facciones).

## Editor de naves

Entra desde el título con **Editor** (`escenas/editor.tscn`). El mapa de prueba, con luz y sin niebla, para colocar hasta 20
naves por bando: a la izquierda las tuyas, a la derecha las enemigas. Arrástralas de la lista al mapa, o elige una y haz clic
en el agua para poner varias; si arrastras desde ahí, mira hacia el cursor. Sin ninguna elegida, arrastra una nave para
moverla, `Q` y `E` la giran, y el clic derecho o `Supr` la quitan. **Empezar** abre `escenas/batalla_editor.tscn` con cada
nave en su sitio. El enemigo se queda quieto y no ataca; solo su antiproximidad tira a los torpedos. `Esc` en la batalla deja
volver al editor, con todo como estaba. Tus naves llevan los módulos del astillero. Lo colocado dura mientras el juego está
abierto.

La lista sale de `datos/cascos/<facción>/diseno_*.tres`: una facción nueva aparece sola.

Capturas automáticas: `godot --path . res://escenas/editor.tscn -- --capturas=<carpeta>` y lo mismo con `batalla_editor`.

## IA enemiga estándar

Abre `escenas/prueba_ia.tscn` y pulsa **F6**. La misma interfaz, con otro despliegue y un enemigo que pelea: una flota (1 Martillo
y 3 Ascuas) patrulla y te persigue, y una guarnición (2 Martillos) defiende el Arca. Solo saben lo que oyen y ven: con un clic
vas en sigilo y no te oyen moverte; con doble clic, a toda máquina, sí. Teclas nuevas: `X` enciende o apaga la IA, `I` enseña u
oculta qué hace cada grupo. Termina al hundirse toda una flota.

Prueba automática: `godot --path . res://escenas/prueba_ia.tscn -- --capturas=arte/renders/ia`.

## Escena de demostración (para enseñar el juego)

Abre `escenas/demostracion.tscn` y pulsa **F6**. Un recorrido guiado que avanza solo, con rótulos: la portada a oscuras,
las tres naves de la Forja de cerca y los estados de sus gemas, las cinco formaciones, rutas y órdenes en cola, la niebla
(Armchair, Staff y Línea, de fácil a difícil) con el sonar y la bengala, y el ataque al Arca enemiga (fuego libre, respuesta del
Arca, torpedos y antiproximidad, Aliento de Batis). Al final queda en juego libre, con el Arca enemiga patrullando un rombo al oeste de su puesto (para que el sonar deje rastro), con todas las teclas de
`prueba_ataque_arca`. Teclas del recorrido: `Intro` capítulo siguiente, `Retroceso` anterior, `M` parar o seguir el
avance automático, `Fin` juego libre, `K` ocultar el rótulo. Mover la cámara suelta la cámara automática.

Capturas automáticas: `godot --path . res://escenas/demostracion.tscn -- --capturas=arte/renders/demostracion`.

## Pantalla de título

`escenas/titulo.tscn`, la escena principal: el Crisol en el dique del astillero y el menú. **Jugar** es la escaramuza: abre
el astillero y, desde él, la elección de flotas y mapa (`escaramuza`); **Escenarios** abre ahí mismo **Ataque** (`prueba_ui_batalla`) y **Defensa**, en el que ataca la IA (`batalla_defensa`);
**Editor**, colocar naves de los dos bandos y probarlas (`editor`); **Glosario**, las explicaciones con práctica; **Dificultad**, cambiar de rango; y **Salir**. Jugar y Escenarios piden elegir [rango](#elegir-rango) solo la primera vez. Se maneja con el ratón, las flechas e `Intro`, o el mando. Las flechas bajo
la nave (o izquierda y derecha) enseñan el Martillo, la Ascua y las tres de Hadal (Tenebrario, Sepulcro y Vigilia), solo para mirarlas. Al cambiar, la cámara se acerca
o se aleja a velocidad media, para que se note la diferencia de tamaño. Arrastra con cualquier botón del ratón para girar la nave y usa la rueda para acercarla. Para volver: `Esc` en la batalla la para
y ofrece seguir, repetir o volver al título; en el astillero, `Esc` vuelve al título.

Capturas automáticas: `godot --path . res://escenas/titulo.tscn -- --capturas=arte/renders/titulo`.

## Elegir rango

`escenas/seleccion_rango.tscn`, la primera vez que se pulsa **Jugar** o **Escenarios** en el título, y siempre con **Dificultad**: una columna por dificultad (Armchair, Staff y Línea), con sus reglas
y una pantallita que enseña en bucle cuándo ataca el enemigo, con la luz de ese rango. Tus naves se mandan ahí como en el glosario, y el enemigo
responde. **Elegir** lo guarda en `user://ajustes.cfg` y sigue a donde ibas; `Esc` vuelve al título. Los nombres se cambian en
`datos/dificultad/` (`nombre`) y valen para todas las pantallas; las reglas de cada columna, en `datos/rangos/`: con `false` salen como «pronto».

Capturas automáticas: `godot --path . res://escenas/seleccion_rango.tscn -- --capturas=<carpeta>`.

## Glosario

`escenas/glosario.tscn`, desde el título, con **F6** o, en una batalla, con el botón **Ayuda** de arriba a la derecha, que la pausa. A la izquierda, los temas; en el centro, el texto; a la derecha, una
práctica con naves de verdad, con los dibujos que se pulsan justo encima (o teclas `1`-`5`) y la ficha de lo pulsado debajo.
Clic elige una nave, arrastrar elige las del recuadro (Mayús suma), clic derecho mueve en sigilo, doble clic derecho a toda
máquina y arrastrar el derecho traza el frente. La cámara va como en batalla, `F` incluida; las teclas valen mientras la
práctica tiene el foco, que coge al pasar el ratón por encima. **Elegir todas** devuelve el mando de la flota entera. `Esc`
vuelve al título o a la batalla.

Los textos se cambian en `datos/glosario/`, sin tocar código. Para añadir un tema: crea un `TemaGlosario` (`.tres`) y añádelo a los
`subtemas` de su padre (`glosario.tres` es el índice). Un tema sin texto sale como «pronto».

Capturas automáticas: `godot --path . res://escenas/glosario.tscn -- --capturas=<carpeta>`.

## Astillero (plantillas y módulos)

Entra desde el título con **Jugar**, o abre `escenas/astillero.tscn` y pulsa **F6**. La nave elegida en un dique seco, con un recuadro por hueco alrededor
(torretas, utilidad delantera y sensor a la izquierda; defensa, motor y utilidad trasera a la derecha) y una línea a su
sitio en el casco. Arriba a la izquierda, la
facción (**Forja** o **Hadal**): cambia las naves y sus módulos, y se conserva para la escaramuza y la próxima vez que abras el
juego. Abajo, sus tres clases: pulsa una para verla.
**Siguiente**, abajo a la derecha, pasa a elegir las flotas y el mapa. Pulsa un recuadro y se abre la ficha con los módulos que
caben: los que pide más tecnología, más tonelaje o más energía de la que queda salen bloqueados con el motivo. Arriba, la
energía del núcleo y el nivel de tecnología (I, II, III) que hace de investigación por ahora.

Teclas: `Tab` siguiente clase, `1`-`3` nivel de tecnología, `Esc` cierra la ficha o, si no hay ninguna, vuelve al título. Arrastra para girar la cámara y usa la
rueda para acercarla. Los módulos están en `datos/astillero/`, un catálogo por
facción.

Los módulos de una clase los llevan todas tus naves de esa clase, también en **Ataque** y **Defensa**. Cada cambio se
guarda en `user://flota.json`; **De fábrica** devuelve la clase a los de serie. En las torretas de la Forja se elige la munición:
normal, o inteligente (la mitad de dispersión, pero dispara un 15 % más despacio); las de Hadal solo llevan flak por ahora. En batalla, deja el ratón sobre la tarjeta de una
nave para ver qué lleva montado. Las naves enemigas van siempre de fábrica.

La interfaz usa dos complementos MIT: **ThemeGen** (`addons/theme_gen/`), que genera el tema desde código
(`herramientas/temas/tema_astillero.gd` → `datos/temas/astillero_forja.tres`; se regenera al guardar el script o con
`godot --headless --path . -s res://herramientas/temas/generar_temas.gd`), y **TweenFX** (`addons/TweenFX/`), para las
animaciones de la ficha y los recuadros.

Capturas automáticas: `godot --path . -s res://herramientas/capturas_astillero.gd -- arte/renders/astillero`.
Clics al azar para cazar cierres (semilla y segundos): `godot --path . -s res://herramientas/clics_astillero.gd -- 1 60`. El
registro sale en `user://clics_astillero_1.log`; tu flota no se toca. Hace falta ventana: con `--headless` no salieron los cierres.

## Estructura

| Carpeta | Contenido |
| --- | --- |
| `nucleo/datos/` | Resources del modelo de datos (`GemaDef`, `CascoDef`, `ModuloDef`, `ArmaDef`, `DisenoNave`, `PerfilDificultad`…) |
| `nucleo/gemas/` | Shader y material de gema, y `AplicadorGemas` |
| `nucleo/ambiente/` | Herramientas de ambiente: atmósfera por zonas y relieve de los mapas de batalla (ver su [LEEME](nucleo/ambiente/LEEME.md)) |
| `addons/abysmal_herramientas/` | Plugin de editor: importador de modelos (y, más adelante, Astillero y demás herramientas) |
| `datos/` | Datos de ejemplo (`.tres`), editables en el inspector |
| `modelos/` | Modelos GLB (`modelos/forja/`: naves de la Forja de Batis) |
| `nucleo/combate/` | Ataques en escena: `ArmamentoNave` (apunta, dispara, recarga, purga, Aliento), proyectiles, torpedos y efectos (explosión submarina, burbujas, chorro de lava del Aliento, pulso de la Apagavelas) |
| `nucleo/naves/` | Utilidades de naves en escena (`LucesNave`: luces, brasas y toberas) |
| `arte/` | Archivos `.blend` y renders de revisión (Godot no los importa) |
| `escenas/` | Escenas de prueba |
| `herramientas/` | Scripts que generan datos y modelos de ejemplo |
| `herramientas/blender/` | Scripts de Blender que construyen las naves (`kit_forja.py` + uno por casco) |
| `pruebas/` | Pruebas automáticas, un archivo por sistema (`pruebas_*.gd`) |

## Convención de nombres en Blender

Al importar un GLB, el plugin lee los nombres de los objetos:

| Prefijo | Qué es | Qué hace Godot |
| --- | --- | --- |
| `anc_<tipo>_NN` | Punto de anclaje (Empty). Tipos: `torreta`, `tubo`, `motor`, `sensor`, `popa`, `nucleo`, `organo`, `antiprox`, `aliento`, `purga`, `escudo` | Lo marca como anclaje; `CascoDef` lo lee con «actualizar anclajes» |
| `gema_<nombre>` | Malla de una gema | Le pone el material de gema (color y estado por instancia) |
| `zona_<nombre>` | Caja de una zona de impacto (`proa`, `babor`, `estribor`, `torre`, `popa`, `vientre`). Una zona puede tener varias cajas: `zona_babor_02` | Oculta la malla y le añade un `Area3D` en la capa de zonas (bit 5); cada anclaje guarda en `zona` dónde está montado (el núcleo, en la `ciudadela`) |
| `mov_<nombre>` | Pieza móvil. En las torretas, girada como su `anc_` y con los cañones hacia su +Y: es el lado que apunta al blanco | Grupo `moviles` |
| `dmg_`, `lod1_`, `col_` | Daño, nivel de detalle, colisión | Grupos `variantes_dano`, `lod1`, `colision` |
| `brasa_`, `luz_`, `tobera_` | Juntas que brillan con el calor, ojos de buey y luces, brillo de motores | Grupos `brasas`, `luces`, `toberas`; `LucesNave.fijar()` cambia su brillo por nave |

Ejes: 1 unidad de Blender = 1 m, Z arriba y proa hacia +Y. El GLB llega a Godot con Y arriba y la proa hacia −Z.

## Cómo se calcula la firma

El ruido de esta fórmula solo lo enseña la vitrina: las batallas no lo usan (ver [Sonar y visión](biblia/juego/sonar-y-vision.md#qué-capta-el-sonar)).

Ruido = ruido del casco + ruido por velocidad + Σ (potencia de la gema × ruido por potencia × multiplicador del estado × (1 − amortiguación)) + ruido mecánico de cada módulo. La luz se calcula igual. El eco suma el eco de cada gema por (1 − amortiguación).

## Comandos útiles

```sh
# Pruebas
godot --headless --fixed-fps 60 --path . -s res://pruebas/ejecutar_pruebas.gd
# Probar una rama subida en Windows, en copias aparte: elige las pruebas y escenas según lo que cambia (-Final, antes de fusionar)
powershell -NoProfile -ExecutionPolicy Bypass -File herramientas/probador/probar.ps1 -Ref mi-rama
# Comparar los FPS de una rama subida con los de su base (solo donde el cambio puede notarse; hasta 9 minutos por facción, sin tocar el PC)
powershell -NoProfile -ExecutionPolicy Bypass -File herramientas/probador/medir.ps1 -Ref mi-rama
# Lo mismo con las naves y armas de Hadal en los dos bandos
powershell -NoProfile -ExecutionPolicy Bypass -File herramientas/probador/medir.ps1 -Ref mi-rama -Faccion hadal
# Duelos uno contra uno de todas las naves, de frente y de lado, en un dashboard (sin ventana; -Comparar añade la base)
powershell -NoProfile -ExecutionPolicy Bypass -File herramientas/probador/duelos.ps1 -Ref mi-rama
# Avisos de código repetido, parches y comentarios en la rama actual (--todo para el proyecto entero)
python3 herramientas/guardian/revisar.py
# Regenerar CATALOGO.md (funciones compartidas) tras tocar alguna
python3 herramientas/guardian/catalogo.py
# Regenerar el modelo provisional y los datos de ejemplo
godot --headless --path . -s res://herramientas/generar_modelo_provisional.gd
godot --headless --path . --import
godot --headless --path . -s res://herramientas/generar_datos_ejemplo.gd
# Rehacer una nave de Hadal para el juego (tenebrario, sepulcro o vigilia)
blender --background --factory-startup --python herramientas/blender/hadal_juego.py -- tenebrario
# Rehacer el Crisol de la boca de horno, aligerado para el juego (el que se juega)
blender --background --factory-startup --python herramientas/blender/forja_juego.py -- crisol_horno   # o martillo_ariete, ascua_tubos
# Rehacer los cascos, torretas y diseños de Hadal (tras importar los modelos)
godot --headless --path . -s res://herramientas/generar_hadal.gd
# Cuánto cuesta dibujar las naves de Hadal frente a las de la Forja (unos 2 minutos, sin tocar el PC)
godot --path . res://herramientas/medir_modelos.tscn
# Regenerar las armas y los cascos de la Forja (en este orden)
godot --headless --path . -s res://herramientas/generar_armas_forja.gd
godot --headless --path . -s res://herramientas/generar_cascos_forja.gd
```

Los PNG que `--render arte/renders` deja sueltos en `arte/renders/` no se suben (están en `.gitignore`): se regeneran
cuando hagan falta. Lo que se quiera conservar va en una subcarpeta con nombre, como `arte/renders/horneado/`.

## Modelos de la Forja de Batis

Cada nave sale de un script de Blender 5.x que escribe el `.blend` en `arte/blender/` y el GLB en `modelos/forja/`.
Las torretas son de bola (una esfera blindada en un aro que gira hacia cualquier lado); `ESTILO_TORRETA = "casamata"` en `kit_forja.py` vuelve a la torreta clásica.
El `.blend` se puede abrir y retocar a mano; si se retoca, ya no conviene volver a ejecutar el script.

**Texturas horneadas.** Con `exportar(..., horneado=True)` (las tres naves de la Forja) el script hace UVs automáticas de las
piezas de casco en un solo atlas y hornea con Cycles una textura de 2048 px (4096 en naves de 100 m o más, como el Crisol): R oclusión, G bordes. Va dentro del GLB como textura de oclusión (Godot la
extrae al importar a `modelos/forja/<nave>_<nave>_horneado.png`, que no se sube) y queda una copia en
`arte/blender/<nave>_horneado.png`; `ProcesadorModelo` se la pasa a `casco_forja.gdshader`, que mete
suciedad en los rincones y gasta la pintura en los cantos salientes. Las placas y los remaches siguen siendo del shader.
Ajustes por material en `nucleo/naves/materiales/` (grupo «horneado»: `fuerza_oclusion`, `suciedad_rincones`,
`fuerza_bordes`). Hornear tarda unos minutos por nave (unos 4 el Martillo y 20 el Crisol en el PC).

```sh
# Con Blender instalado
blender -b -P herramientas/blender/forja_ascua.py -- --render arte/renders
# o con el módulo de Python (pip install bpy)
python herramientas/blender/forja_ascua.py --render arte/renders
python herramientas/blender/forja_crisol.py --render arte/renders
python herramientas/blender/forja_martillo.py --render arte/renders
# Después, en Godot
godot --headless --path . --import
godot --headless --path . -s res://herramientas/generar_cascos_forja.gd
```

## Efectos de armas (Blender)

`herramientas/blender/efectos_armas.py` renderiza en Cycles los atlas animados de la explosión (`datos/efectos/explosion.png`,
8x8 fotogramas) y del impacto en casco (`datos/efectos/impacto.png`, 8x4), y una hoja de revisión de cada uno en
`arte/renders/efectos/`. Los canales son datos que Godot tiñe (`nucleo/combate/efecto_atlas.gdshader`): R espuma, G calor
(color del elemento), B metal fundido, A opacidad. Sin los atlas, el juego vuelve a la bola de espuma de shader.

```sh
blender -b -P herramientas/blender/efectos_armas.py -- --muestras 32 --celda 256   # --solo explosion|impacto
godot --headless --path . --import
```
