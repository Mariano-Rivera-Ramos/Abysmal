# Sonar y visión

**Estado: Canon**

El sonar es el principal medio de detección. **No hay un sistema de ruido:** ninguna nave, arma ni módulo hace más o menos ruido que otro. Una nave a tu alcance o la capta el sonar o no la capta.

## Qué capta el sonar

El sonar pasivo capta a una nave enemiga a su alcance si hace algo de esto:

- **Se mueve más rápido que en sigilo.** Da igual cuánto: toda máquina y sobremarcha se captan a la misma distancia.
- **Dispara** cualquier arma, también la antiproximidad o los torpedos. Que algo estalle a su lado no la delata.
- **Carga el Aliento de Batis** o la superarma de su facción (la [Apagavelas](../facciones/hielo.md#apagavelas) en el Coro de Hadal).

Un **ping** se capta desde más lejos que todo lo demás, y los **torpedos** en marcha se captan siempre. Quieta o en sigilo y sin hacer nada de lo anterior, una nave solo se descubre con un ping o a la vista. El blindaje, la purga y los módulos no cambian nada de esto; hay módulos que mejoran el alcance de **tu** sonar.

## El barrido

- Un **barrido de sonar pulsa cada 2 segundos** y marca dónde ha captado algo.
- Cada pulso deja un **punto** donde detectó algo. El punto se **desvanece en 5 barridos** (10 segundos). La estela de puntos viejos permite deducir dirección y velocidad. Los puntos de una misma nave se unen con una línea tenue y no bajan de cierta opacidad hasta caducar, para leer el rumbo aunque estén juntos. Son **aros huecos azules** si el contacto no está identificado y **puntos rellenos naranjas** si lo está, como la marca de su recuadro.
- El **contacto actual** se muestra como en un radar de la Segunda Guerra Mundial: con un **recuadro pequeño** alrededor y la información que se tenga de él.
- El recuadro y su información **siguen sobre el último punto hasta que se pierde el contacto** (5 barridos, 10 s, sin oír ni ver la nave). Si la nave deja de oírse, el recuadro **se difumina un escalón en cada barrido** para avisar de que el contacto se está perdiendo; al moverse, el recuadro salta al punto nuevo y deja detrás los anteriores. Si una nave que se veía se pierde de vista, el recuadro se queda donde se la vio por última vez. Una vez vista, el recuadro **toma el tamaño de la nave y lo conserva mientras no se pierda el rastro**: no cambia al entrar y salir de la vista (fogonazos, impactos). Al perder el contacto, ese tamaño se olvida y vuelve el recuadro pequeño.
- **Color del recuadro:** **azul** si el contacto no está identificado, **naranja** si lo está (el mismo naranja de la nave a la vista). No cambia al entrar y salir de la vista.
- Los **torpedos** salen en el radar como un **triángulo** que apunta hacia donde van: **verde** si son tuyos, **rojo** si son enemigos. Los enemigos no llevan luz, pero el sonar los capta: pitan en el sonar como las naves (punto por barrido que se desvanece y triángulo sobre el último eco) si alguna nave tuya está a distancia de escucha; si se ven, el triángulo va pegado a ellos. Al estallar desaparecen del radar del todo.

## Identificación

Con identificación progresiva (dificultades altas), los contactos empiezan como **"objeto sumergible no identificado"** y se identifican poco a poco, sobre todo por el **eco de resonancia** de sus gemas. La identidad descubierta (clase, tamaño, recuadro naranja) **se conserva mientras se sigue el rastro**. Solo se pierde con el rastro: si la nave sale de la zona de escucha o se queda quieta o en sigilo hasta desvanecerse (5 barridos). Si vuelve a oírse, es un contacto nuevo sin identificar.

## Pasivo y activo

- **Pasivo:** escucha sin delatar. No oye a las naves que van en **sigilo** (ver [Batallas](batallas.md#movimiento-y-formaciones)), salvo cuando disparan o mientras frenan desde una marcha más rápida.
- **Activo:** un ping hace resonar todas las gemas a su alcance, revela e identifica contactos cercanos, pero todo el que escucha sabe dónde estás.

### Alcances base (ajustables en el balance)

| Sistema | Alcance |
| --- | --- |
| Escucha pasiva | ~1.500 m |
| Ping activo | 1.000 m (1.300 m con el sonar reforzado del Ascua) |
| Distancia a la que se oye un ping | 2.200 m |
| Antiproximidad | ~112 m |

Un ping se oye mucho más lejos de lo que revela: quien lo lanza se delata ante naves que él no ve.

### Cómo funciona el ping *(en prueba)*

- Vale igual para los dos bandos. Lo lanza **una sola nave**: con varias elegidas, la de más alcance que lo tenga listo.
- La onda se ve salir de la nave. A cada enemigo que toca, aunque esté quieto y callado, le pone su marca ya **identificada** al volver el eco; dura lo que cualquier contacto (5 barridos sin volver a oírlo).
- Si un enemigo la oye, su bando sabe **dónde se lanzó**. Para ti, un ping enemigo es un contacto **sin identificar**: sabes que hay alguien, no quién.
- Solo **suena el tuyo**. El del enemigo se ve en pantalla pero no suena, para no saturar la batalla.
- Tu nave que hizo ping queda señalada como **delatada** 10 s. La misma nave espera **10 s** entre pings *(ajustable)*.
- En [Armchair](dificultad.md) tu ping no te delata; los enemigos se oyen en todas las dificultades.

### La roca amortigua el sonar

Depende de la [dificultad](dificultad.md), igual para los dos bandos:

- En los **dos niveles más fáciles** el sonar pasivo **atraviesa la roca**: 1.500 m siempre, y un ping se oye a 2.200 m.
- En el **más difícil**, el sonido la atraviesa, pero desde que toca la roca avanza **a mitad de velocidad**, así que cada metro que queda detrás cuenta doble. Con una pared a 100 m, la escucha pasiva llega a 800 m en vez de 1.500; con una a 500 m, a 1.000. Un ping se oye con la misma regla sobre sus 2.200 m. La roca da escondite a quien embosca, más cuanto más cerca está de quien escucha.
- **La onda del barrido se dibuja igual:** al tocar la roca, ese trozo del círculo se queda atrás y enseña hasta dónde oyes. Los pings aún se dibujan redondos.
- **Se ve en pantalla** *(en prueba)*: en el nivel más difícil, una nave que se oye a través de la roca lleva el recuadro con **trazo discontinuo** y «tras la roca» en su información; en el minimapa, el aro partido. Cuenta la nave tuya que mejor la oye: si la tapa una pared, sale la marca. Los pings y los torpedos enemigos no la llevan.
- Un **ping no revela lo que hay detrás de la roca** en ninguna dificultad.
- Si se abre una brecha en la pared (ver [Armas](../tecnologia/armas.md#reglas-comunes)), el sonar pasa por ella.

## Luz

- La oscuridad domina el mundo. La tecnología solo aporta puntos de luz.
- Las naves con luz propia **se ven menos cuanto más lejos están**.
- Las gemas brillan más cuanto más trabajan.
- Los disparos, impactos y bengalas iluminan un momento; también los fogonazos pequeños de la antiproximidad, que alumbran el agua alrededor de la boca y abren la niebla. Los torpedos no iluminan su trayectoria.
- **La luz de los ataques alumbra de verdad lo que tiene cerca:** cascos, agua y roca. Cada explosión, impacto y salva de torreta enciende un foco un instante sobre la nave que dispara o recibe, y la delata; la antiproximidad, que dispara muy seguido, solo enciende una luz corta que alumbra el casco junto a la boca, y es de las primeras que se apagan si no caben todas. La boca del Crisol se enciende en naranja mientras carga el Aliento y, al disparar, se apaga poco a poco (no de golpe); el rayo deja una línea tenue que brilla a su paso. Esta luz es solo para el ojo: no abre más niebla de la que ya abre cada disparo. *(En prueba; las luces comparten un presupuesto según la pantalla que ocupan y, si no caben todas, se quedan las que más alumbran. El nivel de calidad cambia cuántas se dibujan, nunca quién ve a quién.)*
- **Línea sin círculos de luz** *(en prueba)*: en combate, sin el realce de lo que ves, ni la luz de lectura sobre las naves. Queda una luz general tenue y verde azulada en el fondo marino, para adivinar el relieve; lo demás lo alumbran las gemas, los motores, los disparos, las explosiones, las bengalas y el Aliento. Quién ve a quién no cambia: lo que no ves sigue oculto. Ver [Dificultad](dificultad.md).
- **Mismo fondo en las tres dificultades:** en Armchair y Staff lo que ven tus naves ya no se aclara. El fondo marino lleva la misma luz tenue y verde azulada que en Línea. Se mantienen la zona de visión con su borde, la penumbra de lo que no ves y la luz de lectura sobre las naves a la vista.

Lo que el jugador ve depende de la [dificultad](dificultad.md). En Armchair el relieve no tapa la vista, pero sí los disparos: se puede ver una nave tras una pared sin poder dispararle. En Staff tapan la vista el relieve y también los cascos que no son aliados: una nave enemiga deja detrás la misma sombra que un muro, y otra puede esconderse en ella. Las naves aliadas y los pecios no tapan, y la IA enemiga ve con la misma regla.
