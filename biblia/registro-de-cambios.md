# Registro de cambios

Cambios a la biblia, del más nuevo al más antiguo.

| Fecha | Cambio |
| --- | --- |
| 2026-12-18 | Sonar: si una nave deja de oírse, su recuadro se difumina un escalón en cada barrido hasta perder el contacto. |
| 2026-12-18 | Sonar más rápido: el barrido pulsa cada 2 s (antes 3 s); los puntos siguen durando 5 barridos, ahora 10 s. Contactos sin identificar con el punto hueco [o] y etiquetas que no tapan el recuadro de otro contacto. |
| 2026-12-18 | Sonar: el recuadro del contacto y su información siguen sobre el último punto hasta perder el contacto (5 barridos sin oír ni ver la nave); si una nave visible se pierde de vista, el recuadro se queda donde se la vio por última vez. |
| 2026-12-18 | Movimiento y formaciones en prueba (Batallas): solo por la proa con marcha atrás lenta, formaciones Escolta (X), Cuña, Línea, Columna y Despliegue con puestos del más grande al más chico, rutas según el tamaño de la nave (toma rodeos; la que no cabe se queda y avisa), sombras de destino en flecha. Movimiento de la Forja en los datos: media vuelta Ascua 2 s, Martillo 4,5 s, Crisol 15 s. |
| 2026-12-18 | Antiproximidad de la Forja repartidas por todo el costado (antes juntas en el centro), para no dejar el frente sin protección. Los costados siguen por fuera de la proa y la popa en una franja exterior. |
| 2026-12-18 | Antiproximidad de la Forja: +2 en cada chasis. Ascua 4 (2 por lado), Martillo 6 (3 por lado), Crisol 10 (5 por lado), con los mismos huecos de defensa. Las zonas del casco se marcan en los modelos con cajas `zona_` de Blender. |
| 2026-12-18 | Daño al casco: zonas físicas por chasis (en la Forja: proa, costados, torre técnica, popa y ciudadela interior con mando y núcleo), vida única, tres capas por dificultad (casco en bloque, zonas, daño a módulos). El blindaje se paga con lentitud y ruido. En la fase de batalla nada se repara; el daño de la torre afecta a las órdenes solo en el tablero. La torre visible de la Forja es la torre técnica; el mando va dentro. Fuego en baja y media: el motor solo falla un momento. Electricidad en baja y media: pendiente hasta diseñar su facción. Coraza de titán: igual de lenta que el blindaje, pero da más vida al casco y resiste algunos efectos genéricos. Las explosiones son esferas: zona de vientre con poco blindaje, solo alcanzada por daño de área con centro bajo el plano (las minas flotan un poco por debajo); la antiproximidad las derriba igual. |
| 2026-12-18 | El juego tiene dos momentos: el **tablero** (mapa general) y las **batallas**. "Tablero" pasa a ser el nombre del mapa general; el terreno de combate se llama "plano de batalla". |
| 2026-12-18 | Arte: el Martillo lleva sus torretas en la línea central (delante del puente y en la popa), como el Crisol. Ascua y Martillo muestran un tubo de torpedos a cada lado de la proa. |
| 2026-12-18 | Corrección: la torreta de popa del Crisol es doble, no triple. |
| 2026-12-18 | Crisol: 2 torretas triples (delante del puente y en la popa, mirando atrás) y 2 huecos de torreta; proa ancha que acaba en la boca del Aliento. Todas las torretas de la Forja son torretas de bola. |
| 2026-12-18 | Nueva entrada Batallas: tablero plano sin cambio de profundidad, mapas interesantes para compensarlo; la duración de 10-15 min pasa ahí. |
| 2026-12-18 | Crisol: 8 antiproximidad (4 por lado) y 8 huecos de defensa, por su tamaño a escala (180 m). El Aliento de Batis forma parte del frente de la proa. |
| 2026-12-18 | Nota pendiente en electricidad: empate de alcance entre la torreta mediana del fuego y los rayos (750 m). |
| 2026-12-18 | Aliento de Batis: espera de 60 s entre disparos (2 o 3 por batalla). Batallas de 10 a 15 minutos de media. La Forja no tiene modo silencio (solo es más silenciosa si no dispara y va despacio). Primeros módulos de la Forja: torreta lanza, motor forzado y sonar oído fino. |
| 2026-12-18 | El daño sobrante al tumbar un escudo pasa al casco. Torpedos: recarga base 20 s por tubo; una salva puede tumbar el escudo de un Martillo y un torpedo hunde a un Ascua (aceptado). Alcance de las torretas de la Forja: 750 / 800 / 850 m. |
| 2026-12-18 | Movimiento base (ajustable), versión ágil: Ascua 40 m/s, Martillo 25, Crisol 10; aceleración y media vuelta por chasis; torpedos a 60 m/s. Principio: siempre hay tiempo de reacción para salir de apuros. |
| 2026-12-18 | Vida y daño base de la Forja (ajustables): casco = un tercio del escudo (35 / 130 / 400); torretas 9 cada 3 s, 18 cada 3,5 s y 36 cada 4 s; torpedo 200. Objetivo: Martillo contra Martillo, 50-60 s para tumbar el escudo y 15-20 s para hundirlo. |
| 2026-12-18 | Alcances base ajustables: torpedos 500 m, rayos 750, láser 800, flak 950. Sonar: escucha pasiva ~1.500 m, ping 1.000 m (1.300 con el Ascua), el ping se oye a 2.200 m. La electricidad pasa a "el alcance más corto de las tres, aunque por poco". |
| 2026-12-18 | El Aliento de Batis también pierde fuerza con la distancia (sin excepciones a la regla común). |
| 2026-12-18 | Sobrecalentamiento: primero falla y luego daña la gema. Antiproximidad: prioridades, derribo de torpedos, delata al disparar, modos "solo torpedos" y apagado. |
| 2026-12-18 | Forma del Aliento de Batis (rayo de lava hasta un punto y explosión en área). Nuevo sistema de dificultad: fuego amigo desde dificultad media. |
| 2026-12-18 | Forja: purga por arma y a mano; sobrecalentada hace daño extra pero puede fallar. Aliento de Batis: 15 s de carga ruidosa y visible, cancelable. |
| 2026-12-18 | Torpedos contra escudo: sin multiplicador, mucho daño; módulo delantero de torpedos perforantes (30 % de atravesar, daño mitad y mitad). |
| 2026-12-18 | Escudo: para el 100 % del daño mientras tiene reserva y no vuelve al caer; se enciende al instante pero delata nave y tonelaje; se activa solo al recibir un golpe. |
| 2026-12-18 | Energía: cuenta al diseñar (cada módulo consume una parte fija); en batalla solo se desactivan secciones. Escudo de serie, independiente del núcleo, con reserva igual a su potencia. Núcleos de la Forja: 100, 400 y 1.200. |
| 2026-12-18 | Huecos de módulo: seis tipos (torreta, defensa, motor, sensor, utilidad delantera y trasera), mejoras de casco sin hueco, y huecos por chasis de la Forja. |
| 2026-12-18 | Forja: el calor sube muy despacio (sobrecarga hacia los 7 minutos disparando sin parar, acelerada solo por fuego enemigo sin escudo o krill); la purga dura unos 15 s. |
| 2026-12-18 | La biblia pasa a esta enciclopedia en el repositorio. Se aplica la **Forja de Batis** completa. Se recogen las decisiones de titanes, dioses, ciudades, economía, población, investigación, núcleo y gemas focales, escudos, armas, sonar (barrido de 3 s) y dificultad. Hielo y electricidad quedan en discusión. Se aparca la coordinación del Arca. Se quitan las firmas de luz por clase y la cruz del Arca. La regla de "no parecer barcos históricos" deja de aplicar: manda la imagen de referencia. |
| 2026-12-17 | Primera versión de la biblia (documento "Abysmal: biblia de lore y arquitectura de herramientas") y decisiones 1 a 15: Límite de Presión, chimeneas, tonelaje, combate a distancia, dificultad por sistemas, caída con la distancia. |
