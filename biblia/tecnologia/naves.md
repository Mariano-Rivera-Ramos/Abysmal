# Naves

**Estado: Canon**

Las naves son máquinas industriales movidas por gemas. Una flota tiene hasta 20 submarinos.

## Tonelaje y plantillas

La **clase** de una nave es su **tonelaje**: ligera, media, pesada, capital o insignia. El tonelaje da el tamaño; la **facción** da la forma. Ya no hay firmas de luz por clase.

Cada facción tiene **cinco plantillas** de casco, **una por tonelaje**. La plantilla fija el tamaño, el núcleo (la energía), los huecos, el blindaje base y la velocidad base. **El rol lo dan los módulos** que se montan en ella: un mismo casco sirve de explorador, de cazador o de emboscador según su equipo.

| Plantilla | Papel natural | En la Forja |
| --- | --- | --- |
| Ligera | Exploración, caza, emboscada | Ascua |
| Media | Línea | Martillo |
| Pesada | Artillería, rompe-escudos | *Yunque (propuesta, nombre provisional)* |
| Capital | Acorazado, ancla de la línea | *Horno (propuesta, nombre provisional)* |
| Insignia | El Arca: superarma | Crisol |

- **Arca:** como máximo **una por flota** (ver [El Arca](#el-arca)).
- Se empieza con las plantillas ligera, media e insignia; la **pesada y la capital se desbloquean investigando** en la rama del casco *(propuesta)*.
- **Diseños de fábrica:** las "cinco clases" del concepto original pasan a ser combinaciones ya montadas que el juego ofrece; el jugador puede guardar las suyas en el astillero.

| Diseño de fábrica | Plantilla | Módulos que lo definen *(propuesta)* |
| --- | --- | --- |
| Vigía | Ligera | Sonar de largo alcance, gema-faro, motor ligero |
| Arponero | Ligera o media | Torpedos guiados por sonar, minas en la popa, sonar fino |
| Silente | Ligera o media | Motor silencioso (más velocidad de sigilo), tubos de torpedos, amortiguadores |
| Bombarda | Pesada | Torretas de largo alcance en todos los huecos, motor mínimo |
| Arca | Insignia | La superarma de la facción, fija |

## Núcleo, módulos y huecos

- Cada nave tiene un **núcleo** (su gema corazón). Su tamaño fija el tonelaje y el presupuesto de módulos.
- Cada módulo canaliza la energía del núcleo con su **gema focal**.
- **La energía cuenta al diseñar la nave.** Cada módulo, motor incluido, consume una parte fija de la potencia del núcleo. Un motor más grande gasta más y da más velocidad: si metes más armas, te toca bajar de motor.
- **En batalla no se gestiona energía.** Si se daña una gema focal, cae ese módulo. Si se daña el núcleo y pierde potencia, el jugador puede desactivar secciones para mantener el resto.

Cada **chasis** tiene **huecos fijos**, de seis tipos:

| Hueco | Dónde | Qué módulos acepta |
| --- | --- | --- |
| Torreta | Lomo o costados | Armas principales en torretas giratorias |
| Defensa | Costados | Armas cortas comunes: antiproximidad, defensa puntual, antitorpedo |
| Motor | Popa | Propulsión |
| Sensor | Variable | Sonar y sensores |
| Utilidad delantera | Proa | Torpedos (los torpedos **solo** van aquí, en tubos fijos), torpedos guiados por sonar, torpedos perforantes, bengalas... |
| Utilidad trasera | Popa | Minas, antenas, señuelos, amplificador de escudo, refuerzo de motor... |

La utilidad delantera es para módulos **ofensivos** y la trasera para módulos **pasivos**.

**Los huecos no cambian con la investigación**: salen de los anclajes del modelo. Lo que se investiga es qué se puede montar en ellos.

### Requisitos de un módulo

Cada módulo tiene cuatro requisitos:

1. **Hueco:** el tipo de hueco donde va.
2. **Tonelaje mínimo:** por ejemplo, una torreta triple no cabe en una ligera. Sustituye a los tamaños de hueco.
3. **Investigación:** el nodo del árbol que lo desbloquea (ver [Investigación](../civilizacion/investigacion.md)).
4. **Energía:** la parte de la potencia del núcleo que consume.

Cada familia de módulos tiene **tres niveles (I, II y III)**. El nivel II pide el I investigado, y el III puede pedir además un edificio. Investigar un nivel nuevo no cambia las naves solas: se reequipan en el astillero, con su coste y su tiempo.

Las **mejoras de casco** no ocupan hueco: blindaje y coraza de titán (ver [Blindaje](#blindaje)). El escudo solo se mejora con el amplificador de la utilidad trasera.

Ver [Gemas](../mundo/gemas.md#núcleo-y-gemas-focales).

## Movimiento

**Principio de diseño:** el combate es **ágil**. Las maniobras no tienen por qué ser rápidas, pero siempre debe haber **tiempo de reacción para salir de situaciones apretadas**. La referencia es moverse unas 5 veces más rápido que World of Warships en proporción al alcance, y es a propósito. Solo la nave insignia es lenta de verdad.

- La velocidad depende del motor que lleve el diseño (ver energía arriba). Los valores de cada chasis, con su motor por defecto, están en su facción.
- Los torpedos van a **60 m/s**: tardan unos 8 s en recorrer sus 500 m, tiempo para oírlos y esquivarlos.
- **Torpedos:** son el arma arriesgada para romper escudos de cerca. Una salva puede tumbar el escudo de una nave media, pero hay que acercarse a menos de 500 m, se oyen llegar, se esquivan y la antiproximidad los derriba. **Recarga base: 20 s por tubo** (ajustable).

## Escudos

- **Todas las naves llevan escudo de serie.** No ocupa hueco y no aparece en la barra de energía. Solo se mejora con el amplificador de escudo de la utilidad trasera.
- Funciona **independiente del núcleo**: ni un núcleo dañado ni el apagón del Aliento de Batis lo afectan.
- Su reserva es **el doble de la vida del casco** (valor ajustable), que sale de la potencia del núcleo de la nave.
- El escudo tiene **reserva propia**, que se recarga **en el tablero (el mapa general), entre batallas**. Dentro de una batalla no se recarga.
- Mientras le queda reserva, **para el 100 % del daño** de láseres, rayos y flak, y ningún golpe afecta a los módulos. Al llegar a cero **cae y no vuelve** en esa batalla, y **el daño que sobra del golpe que lo tumba pasa al casco**. Los torpedos no tienen multiplicador: el escudo los para como cualquier otro daño, pero hacen mucho daño. Con el módulo de **torpedos perforantes**, cada torpedo tiene un 30 % de atravesar el escudo y reparte su daño mitad al escudo y mitad al casco (en dificultad alta, esa mitad puede dañar módulos).
- Un escudo activo **vibra y hace ruido**: protege pero delata. Se puede **apagar para esconderse**.
- Encenderlo es **instantáneo**, pero delata la nave **y su tonelaje** por la firma de ruido del núcleo. Si una nave va sin escudo y la golpean, el escudo se enciende solo al instante, pero ese primer golpe llega sin escudo al casco (en dificultad alta, puede dañar módulos).
- Objetivo de diseño: tiempo para matar alto con escudos y bajo sin ellos.
- **Casco base = un tercio de la potencia del núcleo** (valor ajustable). Los valores de cada chasis están en su facción (ver [la Forja de Batis](../facciones/forja-de-batis.md#vida-y-daño-base-ajustables-para-el-balance)).

## Daño al casco

Todo esto ocurre **cuando el escudo ya cayó**. Mientras hay escudo, ningún golpe llega al casco ni a los módulos, con dos excepciones que siguen estas mismas reglas: el torpedo perforante que atraviesa el escudo y el primer golpe a una nave que iba con el escudo apagado (ver [Escudos](#escudos)).

### Zonas del casco

Cada chasis se divide en **zonas**: partes físicas del modelo, marcadas como cajas de impacto en Blender. Un disparo cae en la zona que de verdad toca, así que el ángulo desde el que llega importa sin necesidad de una regla aparte. Cada facción define las zonas de sus chasis; la de la Forja está en [su entrada](../facciones/forja-de-batis.md#zonas-del-casco).

- Cada zona tiene **su propio blindaje** y contiene **los módulos que van montados en ella**.
- La **vida del casco es una sola**: las zonas no tienen vida propia, solo deciden qué blindaje se aplica y qué módulos pueden romperse.
- Las naves se mueven en un plano (ver [Batallas](../juego/batallas.md#plano-de-batalla)), pero **las explosiones son esferas**. Por eso existe la zona de **vientre**, con poco blindaje y sin módulos propios: solo la alcanza el **daño de área desde abajo**; los disparos directos nunca.
- **Regla del daño de área:** se aplica a la zona que mira al centro de la explosión. El vientre recibe el golpe solo cuando ese centro está **por debajo del plano**: las minas siempre (flotan un poco por debajo), y el Aliento, el flak o un impacto solo si estallan bajo la nave.
- La **ciudadela** está dentro del casco, con el **puente de mando** y el **núcleo**. No tiene superficie propia: solo la alcanzan los golpes que llegan cuando el casco está **por debajo de la mitad**, o el ataque eléctrico, que daña el núcleo. El mando no está expuesto.

### Capas según la dificultad

Siguiendo la [dificultad por sistemas](../juego/dificultad.md), el daño tiene tres capas; cada una se suma a la anterior.

| Dificultad | Qué se activa |
| --- | --- |
| Baja | **Casco en bloque**: escudo y luego casco, sin zonas ni blindaje. Los efectos de facción siguen activos, pero afectan a la nave entera (por ejemplo, el fuego calienta todas las armas y el motor puede fallar un momento, sin romperse). |
| Media | **Zonas**: cada zona aplica su blindaje y los efectos de facción caen en la zona golpeada (un golpe de fuego en popa afecta al motor; uno en la proa, a la torreta de esa zona). |
| Alta | **Daño a módulos**: además, cada golpe puede alcanzar un módulo de su zona, con más probabilidad cuanto más fuerte es el golpe (los torpedos, sobre todo). El núcleo se puede dañar de forma permanente. |

### Estado de un módulo (dificultad alta)

El módulo sigue los [estados de su gema focal](../mundo/gemas.md#estados-de-una-gema):

- **Funcionando.**
- **Dañado:** su gema focal pasa a *dañada*. Rinde peor y hace ruido errático que delata la nave.
- **Destruido:** la gema focal se rompe y el módulo cae para el resto de la batalla.

Si se daña el **núcleo**, la nave pierde potencia y el jugador decide qué secciones apagar para mantener el resto (ver [Núcleo, módulos y huecos](#núcleo-módulos-y-huecos)).

### Hundimiento

**Estado: En prueba** (`nucleo/combate/hundimiento.gd`)

Cuando se acaban el escudo y el casco, la nave **se hunde y se queda en el fondo**:

- **Revienta por dentro:** un estallido grande y varios más pequeños a lo largo del casco, del color de su afinación. Sus gemas parpadean y se apagan una a una.
- **Cae** con la inercia que llevaba, metiendo la proa o la popa, con burbujas y un fuego interior. Ese fuego es luz como cualquier otra: **alumbra y abre la niebla** alrededor mientras dura.
- **Se posa** siguiendo la pendiente del suelo, algo escorada, y levanta una nube de sedimento. A los pocos segundos el fuego se apaga y queda un **pecio oscuro** el resto de la batalla.
- Desde que empieza a caer **ya no cuenta**: no se la puede elegir, detectar ni atacar, y las demás conservan su puesto. El pecio es decorado: no tapa disparos ni estorba el paso.

### Reparación

- **En la fase de batalla nada se repara**: ni el casco, ni los módulos, ni el escudo. Solo los incendios se apagan solos con el tiempo.
- Todo se arregla **en el tablero**, entre batallas. Así cada batalla desgasta de verdad.
- El daño que la nave lleve al tablero tiene efecto allí. Por ejemplo, una nave con la torre dañada (sensores y comunicaciones) recibe peor las órdenes en el tablero; en batalla eso no cambia nada.

## Blindaje

- El blindaje reduce **un porcentaje del daño** que llega al casco; el escudo no lleva blindaje. Solo existe en dificultad media y alta (Comandante y Abisal), y cada zona tiene el suyo. **En prueba**, igual en las tres naves de la Forja: **50 % en proa, 20 % en costados, 10 % en popa y torre, 5 % en el vientre** (`CascoDef`, grupo Blindaje).
- **Se paga con lentitud y ruido:** más blindaje pesa más, la nave acelera y gira peor, y su motor trabaja más y hace más ruido.
- La **coraza de titán** es una mejora de blindaje pesado (ver [Economía](../civilizacion/economia.md)). Pesa lo mismo que el blindaje normal (la misma lentitud y el mismo ruido), pero es más resistente: da **más vida al casco** y **resiste algunos efectos de estado genéricos**. *(Cuáles efectos y cuánta vida: pendiente.)*

## Efectos sobre los módulos

Cuando el escudo cae, cada golpe afecta a ciertos módulos según el tipo de ataque (en dificultad baja, a la nave entera; desde la media, a la zona golpeada):

| Ataque | Efectos |
| --- | --- |
| Fuego | Motor con más probabilidad de estallar (en dificultad baja y media el motor solo falla un momento, sin romperse; en la alta puede destruirse y estallar); armas que se sobrecalientan y disparan más lento; incendio interno en el casco |
| Hielo | Propulsión lenta hasta quitar la escarcha; torretas que giran más lento; blindaje agrietado |
| Electricidad | Sensores ciegos un rato; comunicaciones cortadas; gemas desafinadas; daño al núcleo *(pendiente: qué hace en dificultad baja y media se decide al diseñar la facción de la electricidad)* |

Los efectos propios de cada facción están activos en todas las dificultades. Los efectos de estado genéricos solo en dificultades altas.

## El Arca

El **Arca** es la **nave insignia** de una flota, el buque insignia de la armada: la más imponente y la del mejor arma. Es la plantilla de tonelaje insignia, va **una como máximo por flota** y su hueco de utilidad delantera está reservado a la superarma de su facción. La de la Forja es el **Crisol**.

**Aparcado:** la idea de que el Arca coordina la flota y que perderla la desordena. Qué es "coordinar" no está definido por ahora.

## Modo silencio

Baja la salida del núcleo: menos potencia, menos ruido, gemas atenuadas.

Es una regla general, pero **no todas las facciones lo tienen**: la Forja de Batis no tiene modo silencio (ver [la Forja](../facciones/forja-de-batis.md#armas-y-mecánicas)).
