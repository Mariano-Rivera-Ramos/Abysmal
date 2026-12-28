# La Forja de Batis

**Estado: Canon.** Lo marcado *(propuesta)* es dirección aceptada con detalles por cerrar.

![Crisol escoltado por Ascuas](../referencias/forja-crisol-y-ascuas.jpg)

**Elemento:** fuego · **Color:** carmesí · **Estilo:** el choque · **Dios:** Batis

La Forja de Batis es la civilización de las **fumarolas vivas**: industrial, de ciudades grandes, ruidosas y brillantes. Es **autosuficiente** y no depende en nada de las otras facciones.

## Fe y gobierno

- Sigue a [Batis](../mundo/dioses.md), el fuego bajo la corteza del abismo. Las fumarolas son su aliento y la Forja se ve como su taller.
- **Dogma:** forjar es rezar. Afinar una gema para el fuego es liberar el aliento de Batis que lleva dentro.
- **El silencio es cobardía:** esconderse en la oscuridad es vivir como los abandonados. Por eso la Forja combate ruidosa y a la vista; su fe explica su estilo de juego.
- Se siente superior a la gente del hielo, porque cree que Batis la abandonó.
- **Gobierno:** un consejo de maestros forjadores que también son sacerdotes. Jerarquía: el **Consejo de la Llama** (maestros sacerdotes), los **capitanes de Arca** y los **aprendices**.
- **Rito de consagración:** al capturar una fumarola se consagra, lo que da una bonificación a la ciudad o la producción.
- **Herejes:** forjadores que adoptan el silencio. Gancho de historia.
- Para la Forja, una fumarola viva es prueba del favor de Batis y una que se apaga es una condena *(propuesta)*.

## Cascos

La Forja empieza con **tres cascos**, sus plantillas ligera, media e insignia (ver [Tonelaje y plantillas](../tecnologia/naves.md#tonelaje-y-plantillas)). Las plantillas pesada y capital, el **Yunque** y el **Horno** *(propuesta, nombres provisionales, sin modelo todavía)*, se desbloquean investigando. Los tres usan como base la nave de la imagen de referencia. El tonelaje da el tamaño y la facción da la forma.

| Casco | Tonelaje | Papel | Tamaño relativo | Armas |
| --- | --- | --- | --- | --- |
| **Ascua** | Ligera | Exploración; busca al enemigo con sonar activo reforzado (ping de 1.300 m en vez de 1.000; la Forja no se esconde, así que delatarse le importa poco) | 1× | 1 torreta mediana de ráfagas, 2 tubos de torpedos, 4 antiproximidad (2 por lado) |
| **Martillo** | Media | De línea; el grueso de la flota, choque a media distancia | 4× | 2 torretas dobles de ráfagas, 4 tubos de torpedos (2 por lado), 4 antiproximidad (2 por lado) |
| **Crisol** | Insignia (el Arca) | Acorazado o dreadnought; la nave más grande, blindada e imponente | 12× | Aliento de Batis (integrado en el frente de la proa, no como pieza añadida), 1 torreta triple de ráfagas delante de la torre y 1 doble pesada en la popa (detrás de las chimeneas, mirando hacia atrás), 4 antiproximidad (2 por lado), **sin torpedos** |

Potencia del núcleo *(puede ajustarse)*: **Ascua 100, Martillo 400, Crisol 1.200**. El casco es un tercio de esa potencia, menos en el Ascua, que tiene 20 (las torretas grandes le aciertan poco). Las naves no llevan escudo *(en prueba)*.

### Vida y daño base (ajustables para el balance)

| Chasis | Casco |
| --- | --- |
| Ascua | 20 |
| Martillo | 133 |
| Crisol | 400 |

| Arma | Daño por andanada a corta distancia | Disparos por andanada | Cadencia | Alcance |
| --- | --- | --- | --- | --- |
| Torreta mediana de ráfagas | 3 | 1 | cada 3 s | 750 m |
| Torreta doble de ráfagas | 8 (4 por disparo) | 2, escalonados | cada 3,5 s | 800 m |
| Torreta doble pesada de ráfagas (popa del Crisol) | 10 (5 por disparo) | 2, escalonados | cada 4 s | 850 m |
| Torreta triple de ráfagas | 15 (5 por disparo) | 3, escalonados | cada 4 s | 850 m |
| Torpedo | 80 | 1 | recarga 20 s por tubo | 500 m |

La **doble pesada** lleva los mismos cañones que la triple, con uno menos: cada disparo es idéntico (daño, alcance, puntería, cadencia y explosión). No es la doble del Martillo.

Cada torreta suelta **una sola andanada por ciclo**: un disparo por cañón, que no salen a la vez sino uno tras otro (0,22 s entre cañón y cañón), así que la doble y la triple se leen como una andanada que sale por partes. Menos disparos, pero más fuertes: el daño por ciclo no cambia, y cada explosión cuenta más.

| Chasis | Velocidad máxima (motor por defecto) | Tiempo hasta velocidad máxima | Media vuelta |
| --- | --- | --- | --- |
| Ascua | 40 m/s | 2 s | 2 s |
| Martillo | 25 m/s | 4 s | 4,5 s |
| Crisol | 10 m/s | 10 s | 12 s (girar para apuntar el Aliento lleva su tiempo) |

El daño baja con la distancia, como todo ataque. **Objetivo:** que un Martillo contra otro tarde parecido a cuando había escudo. Medido solo con torretas y con blindaje: unos 65 s a 400 m, 100 s a 600 m y 130 s a 780 m (sin blindaje, 45, 70 y 95 s). Un Aliento de Batis en pleno centro (450) hunde a un Martillo de un golpe; de lejos, menos. Un solo torpedo que llega hunde a un Ascua: es un explorador frágil a propósito, pero el que mejor esquiva.

Huecos de cada chasis. La dotación de la tabla anterior es el diseño por defecto.

| Chasis | Torreta | Utilidad delantera | Defensa | Motor | Sensor | Utilidad trasera |
| --- | --- | --- | --- | --- | --- | --- |
| Ascua | 1 | 1 | 4 | 1 | 1 | 1 |
| Martillo | 2 | 1 | 6 | 1 | 1 | 2 |
| Crisol | 2 | 1 (solo el Aliento de Batis) | 10 | 2 | 1 | 3 |

**El Crisol** es el Arca de la Forja: la nave insignia, la más imponente y la del mejor arma. Lleva pocas armas secundarias para su tamaño porque los conductos que purgan el calor del Aliento ocupan medio casco, y ese calor sobrecalentaría las torretas cercanas. Por eso su segunda torreta va en la popa, lo más lejos posible del Aliento. Necesita coraza de titán.

### Zonas del casco

Las tres naves de la Forja comparten las mismas zonas (ver [las reglas de daño](../tecnologia/naves.md#daño-al-casco)):

| Zona | Qué lleva |
| --- | --- |
| Proa | Tubos de torpedos y utilidad delantera (en el Crisol, el Aliento de Batis), con la torreta delantera en su lomo |
| Costado de babor | Las antiproximidad de ese lado |
| Costado de estribor | Las antiproximidad de ese lado |
| Torre | Sonar, sensores y comunicaciones. Alta, expuesta y con poco blindaje |
| Popa | Motor, utilidad trasera y torreta trasera. Es el punto débil: el motor puede estallar con el fuego (en dificultad alta) |
| Vientre | Sin módulos y con poco blindaje. Solo lo alcanzan las explosiones por debajo del plano, como las minas |
| Ciudadela | Dentro del casco: puente de mando y núcleo. Sin superficie propia; solo se alcanza con el casco por debajo de la mitad |

Quedarse de lado expone las defensas de un solo flanco; enseñar la popa expone el motor.

En los modelos, cada zona es una caja `zona_<nombre>` en Blender (proa, babor, estribor, torre, popa, vientre). Las antiproximidad van en los costados, dos por lado, una hacia proa y otra hacia popa (el arte conceptual dibuja más), y con su alcance ningún tramo del costado queda sin cubrir. Por eso los costados siguen por fuera de la proa y la popa en una franja exterior del casco: un impacto en esa franja cuenta como costado. Las torretas delantera y trasera, en el centro, quedan en la proa y la popa. En el Crisol, los conductos que purgan el Aliento van por fuera de los costados, de la boca a la torre, y las dos chimeneas grandes, en la torre.

### Módulos

Habrá **muchos módulos por cada tipo de hueco**. Los primeros de la Forja, **en prueba** (números ajustables; dos porcentajes del mismo tipo se suman):

| Módulo | Hueco | Efecto en batalla |
| --- | --- | --- |
| Munición inteligente | Torreta | Corrige el tiro en vuelo: la mitad de [dispersión](../tecnologia/armas.md#puntería). Dispara un 15 % más despacio. El cañón, el alcance y el daño de cada disparo no cambian. Va mejor de lejos y contra naves pequeñas; de cerca y contra naves grandes rinde más la normal |
| Torpedos guiados | Utilidad delantera | Giran hacia la nave enemiga más cercana que capte el sonar; si se pone en sigilo y deja de disparar, la pierden. 65 de daño |
| Torpedos perforantes | Utilidad delantera | 30 % de atravesar el blindaje: ese torpedo pega con todo su daño |
| Aliento concentrado | Utilidad delantera del Crisol | Carga en 10 s; llega a 1.600 m (2.400 el normal) y su explosión es más pequeña (50 m de radio, no 80) |
| Antiproximidad de doble cañón | Defensa | Derriba el 50 % de los torpedos que cubre (la normal, el 30 %) |
| Red de chispas | Defensa | Derriba el 65 %, con mucha luz |
| Transmisión mejorada | Motor | +20 % de velocidad y aceleración |
| Motor de tobera estrecha | Motor | −20 % de velocidad; gasta menos energía y la deja libre para armas |
| Refuerzo de motor | Utilidad trasera | +10 % de velocidad |
| Refuerzo de casco | Utilidad trasera | +15 % de vida del casco |
| Sonar "oído fino" | Sensor | +30 % de alcance del sonar pasivo; los capitanes de la Forja que lo montan están mal vistos (escuchar en vez de hacerse oír) |
| Sonar activo reforzado | Sensor | +300 m de ping |

En los huecos de torreta **no se cambia el cañón: se elige su munición**, normal (la de serie) o inteligente. Las torretas "lanza" y de crisol abierto se retiran por ahora.

**Pendientes** (en el astillero salen bloqueados): soporte de minas, señuelo de sonar, tubo de bengalas y gema-faro.

## Armas y mecánicas

- **Arma principal: láser en ráfagas**, de alcance medio (estilo Star Trek o Warhammer 40k). Hierve el agua a su paso y deja un **trazo de burbujas** que señala al tirador. Pierde fuerza con la distancia.
- **Calor:** cada ráfaga calienta un poco las gemas del arma, pero el calor sube muy despacio. Disparando sin parar, el arma pasa a **sobrecargada** (más daño y riesgo de dañar su gema focal) hacia los **7 minutos de batalla**. Con pausas normales se enfría y casi nunca llega: sobrecalentarse es algo que normalmente no pasa. Solo lo aceleran causas externas: los impactos del fuego enemigo y la sobrecarga a propósito con krill mágico. En dificultad baja no hay daño a la gema (ver [Dificultad](../juego/dificultad.md)).
- **Sobrecalentada**, un arma de la Forja hace **daño extra**, pero primero empieza a **fallar** (la ráfaga no sale), y si se sigue forzando acaba **dañando su gema focal**.
- **Purga:** es **por arma** (cada torreta tiene su chimenea) y se puede hacer **a mano cuando quieras**. Es larga y espectacular: durante **unos 15 segundos** esa arma calla y suelta una columna de burbujas que se ve.
- **Aliento de Batis:** la superarma del Crisol. Tarda **unos 15 segundos en cargar**: mientras carga, las gemas del Crisol brillan cada vez más y la nave ruge, así que el sonar enemigo la capta y el enemigo puede apartarse. La carga se puede cancelar sin coste. Es el fogonazo más brillante del juego: la boca se enciende en naranja y tiñe el agua y la roca cercanas, y al disparar esa luz se apaga poco a poco. El rayo deja una línea tenue que brilla a su paso. Hay que orientar toda la nave. **Forma:** un gran chorro de lava sale recto por la proa y no para **hasta topar con algo**, sea una nave o la roca. Estalla **en el mismo instante en que lo toca**, en área: el daño es mayor en el centro y baja hacia el borde. La explosión ilumina la zona unos segundos. No atraviesa naves: la primera que encuentra protege a las de detrás. Si no topa con nada, se va estrechando hasta quedar en puras burbujas, sin estallar. **Alcance:** 2.400 m, casi el triple que la torreta triple (850 m). Llega más lejos de lo que oye la escucha pasiva (~1.500 m), así que a esa distancia hace falta que alguien marque el blanco. Como todo ataque, pierde fuerza con la distancia: cuanto más lejos topa, más débil y más pequeña es la explosión (al final del alcance queda un 40 % del daño). Con fuego amigo activo (desde dificultad media), también se para en las naves propias y las daña; sin él, las cruza sin tocarlas. **Precio:** vacía el núcleo del Crisol, y durante **unos 5 segundos** todos sus sistemas se quedan sin energía (armas, luces, motor). Se queda a oscuras y quieto justo después de su golpe más fuerte. **Espera:** después de dispararlo hay que esperar **60 segundos** para volver a cargarlo (ajustable), así que salen 2 o 3 Alientos por batalla.

**Efectos del fuego sobre los módulos del blanco:** el motor tiene más probabilidad de estallar, las armas se calientan (el blanco tiene que purgar antes) y el casco sufre un incendio interno que daña con el tiempo hasta que se apaga.

**Puntos débiles:** el trazo de burbujas que delata al tirador y el motor, que puede estallar si le pega el fuego.

## Ciudades y economía

Las ciudades de la Forja son cavernas junto a fumarolas vivas (ver [Ciudades](../civilizacion/ciudades.md)). Son las más ruidosas y visibles del mapa, y cada fumarola consagrada da más producción.

Distritos *(propuesta)*:
- **Gran Fragua** (templo y refinería): afina las gemas a carmesí, con tubos que traen el calor de la fumarola.
- **Minas de gemas**: fuera, en el campo de la fumarola.
- **Astillero y hangares**: en la boca de la caverna.
- **Barrios y Sala del Consejo**: al fondo, lo más protegido.
- **Escuela de Forja**: forma herreros.

Guarnición *(propuesta)*: Martillos viejos reforzados con blindaje fijo, más lentos pero más duros.

## Población y tripulación

Niveles de población *(propuesta)*:
- **Comunes**: crecen en los barrios si hay alimento. Granjas, minas, construcción.
- **Herreros**: se forman en la Escuela de Forja. Astilleros, armas, mantenimiento.
- **Sacerdotes de la Llama**: se forman en la Gran Fragua y afinan las gemas, así que toda nave necesita al menos uno. **Son escasos a propósito**: compiten entre tripular naves, consagrar fumarolas, investigar y hacer ritos temporales.

Tripulación por casco *(orientativa)*:

| Casco | Comunes | Herreros | Sacerdotes |
| --- | --- | --- | --- |
| Ascua | 50 | 10 | 1 |
| Martillo | 200 | 50 | 5 |
| Crisol | 800 | 200 | 30 |

Perder una nave es perder gente formada, no solo metal. Al desmantelar una nave, su tripulación vuelve a la ciudad.

## Investigación

Ver las reglas generales en [Investigación](../civilizacion/investigacion.md). En la Forja investigan los sacerdotes asignados a la Sala del Consejo. Ramas *(propuesta)*:
- **Fragua:** armas, calor, Aliento de Batis.
- **Casco:** chasis, núcleos, módulos.
- **Comunidad:** alimento, población, educación, ritos.

Revelaciones de Batis *(propuesta de ejemplos)*: llegar por primera vez a una caída de titán (rama Casco), descubrir un recurso especial nuevo (la rama que lo usa), consagrar una fumarola de un tipo nuevo (Comunidad), retirar una nave veterana cuya tripulación enseña lo aprendido (Fragua).

## Arte y sonido

La referencia manda: el arte conceptual del [Crisol](../referencias/forja-crisol-concepto.jpg), el [Martillo](../referencias/forja-martillo-concepto.jpg) y el [Ascua](../referencias/forja-ascua-concepto.jpg). La [imagen del Crisol y las Ascuas](../referencias/forja-crisol-y-ascuas.jpg) queda como origen. Su mástil, chimeneas y cubiertas valen; no se aplica la vieja regla de "no parecer barcos históricos".

- Casco largo, bajo y afilado, con proa en punta y cubiertas superpuestas (el Crisol es la excepción: proa ancha).
- **Torretas:** casamatas blindadas de caras planas sobre un aro que gira hacia cualquier lado, con los cañones por delante. Sustituyen a las antiguas torretas de bola.
- Torre técnica con mástil en la mitad trasera: lleva sonar, sensores y comunicaciones. El mando real va dentro del casco, en la ciudadela (ver [Zonas del casco](#zonas-del-casco)).
- Gemas conductoras (focales) carmesí repartidas por los costados, una por módulo. El núcleo **no** se ve.
- A popa, hélices en el Martillo y el Crisol y una tobera que brilla con el empuje en el Ascua. Pequeñas luces de ojos de buey a lo largo del casco.
- Metal oscuro y bronce ennegrecido, aspecto de acorazado industrial.
- La purga de calor suelta columnas de burbujas desde las chimeneas.
- Ritmo de luz: **constante**.
- **Ascua:** versión pequeña y achatada, como las escoltas de la imagen, con torreta mediana en el lomo y un tubo de torpedos a la vista a cada lado de la proa; se lee como un punto con estela de motor. Sin pértiga.
- **Martillo:** versión mediana y robusta, con proa de ariete. Sus 2 torretas dobles van en la línea central, una delante de la torre y otra en la popa mirando hacia atrás, como en el Crisol, para que la familia mantenga la misma forma. Dos tubos de torpedos a la vista a cada lado de la proa, uno sobre otro.
- **Crisol:** la nave de la imagen. **Proa ancha:** el casco no se estrecha y acaba en la boca del Aliento, que forma parte del frente y no es una pieza añadida. Una torreta triple delante de la torre y una doble pesada en la popa, detrás de las chimeneas, mirando hacia atrás. La torre técnica más alta y la mayor cantidad de gemas. Tras el Aliento, todas sus gemas y luces se apagan 5 segundos.
- Sus ciudades: fraguas, andamios, grúas, estandartes y faroles rojos.
- Sonido: martilleo, rugido de escapes, metal que se dilata.
