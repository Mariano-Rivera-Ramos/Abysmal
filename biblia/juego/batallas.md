# Batallas

**Estado: Canon**

Las batallas en tiempo real: uno de los dos momentos del juego (el otro es el **tablero**, ver [Campaña](campana.md)). Todo lo que la biblia dice de naves en combate (armas, casco, movimiento, sonar) pertenece a este momento.

## Duración

- **Duración objetivo: entre 10 y 15 minutos de media.** Los tiempos de armas (calor, recargas, el Aliento de Batis) se ajustan a esa duración.

## Final de la batalla

**Estado: En prueba** (escenas `escenas/prueba_ui_batalla.tscn`, `escenas/batalla_defensa.tscn`, `escenas/batalla_escaramuza.tscn` y `escenas/prueba_ia.tscn`)

- **Las batallas son por objetivos, no por recursos.** Los recursos se consiguen en la [campaña](campana.md). Por ahora hay uno; los demás están *(pendientes)*.
- El objetivo es **destruir el Arca enemiga** (el Crisol): al hundirla se gana, aunque queden otras naves a flote. En la prueba de la IA se gana al destruir la flota entera.
- Por ahora se pierde al quedarse sin naves. Si las últimas de los dos bandos caen a la vez, es victoria *(propuesta)*.
- Al terminar sale el resultado, con las naves perdidas y el tiempo; se puede repetir la batalla o seguir mirando el mapa.

## Escaramuza

**Estado: En prueba** (escenas `escenas/escaramuza.tscn` y `escenas/batalla_escaramuza.tscn`)

- Batallas rápidas contra la IA, fuera de la campaña: se eligen **tu flota, la enemiga, el mapa y la dificultad**. Cada bando puede ser de la [Forja](../facciones/forja-de-batis.md) o del [Coro de Hadal](../facciones/hielo.md), también los dos del mismo.
- Por ahora, cada bando lleva **el Arca de su facción y hasta 6 naves más** (medias y ligeras). Primero se pasa por el [astillero](../tecnologia/naves.md#núcleo-módulos-y-huecos) a elegir tu facción y los módulos de tus naves, y después se eligen las flotas, la facción enemiga y el mapa. Por ahora los módulos se eligen **por clase**: los de los Martillos valen para todos tus Martillos. Las naves del enemigo llevan los de serie *(propuesta)*.
- El mapa se genera al azar y es **igual para los dos bandos**, como en StarCraft, para que el terreno no dé ventaja: girado media vuelta o en espejo. Cada mapa tiene un número y se puede repetir.
- Todos tienen una salida protegida por crestas para cada bando, **dos rutas o más** por las que cabe un Crisol y una fumarola por bando. Las fumarolas son decorado: en las batallas no se extraen recursos.
- **Color:** cada facción lleva el suyo en las gemas. Si los dos bandos son de la misma, el enemigo lleva el del elemento contrario (zafiro contra la Forja, carmesí contra Hadal), para distinguir las flotas *(propuesta)*.
- El enemigo sale a por ti con la [IA estándar](#ia-estándar). Se gana y se pierde como en las demás batallas.

## Plano de batalla

- La batalla transcurre en un **plano**: las naves **no cambian de profundidad**. A Mariano le gustaría que pudieran, pero se descarta.
- Aun así, **las explosiones son esferas**: el daño de área alcanza también por debajo, y las minas flotan un poco por debajo del plano. Ver [zonas del casco](../tecnologia/naves.md#zonas-del-casco).
- Para compensar esa falta, los **mapas de batalla tienen que ser interesantes**: el terreno del abismo (trincheras, chimeneas, fumarolas, zonas muertas, restos de titanes) es lo que da variedad táctica. Ver [El Abismo](../mundo/abismo.md).
- La roca **para los disparos y, en el nivel más difícil, amortigua el sonar**, y los impactos fuertes la **muerden** hasta abrir brechas (ver [Armas](../tecnologia/armas.md#reglas-comunes)).
- Ver también [Sonar y visión](sonar-y-vision.md) y [Naves](../tecnologia/naves.md#movimiento).

## Movimiento y formaciones

**Estado: En prueba** (escena `escenas/prueba_movimiento.tscn`)

- Las naves se mueven de proa o de popa, sin derrapar: giran, aceleran y frenan con los valores de su chasis.
- **La marcha atrás vale lo mismo que avanzar:** es igual de rápida, y cada nave va de proa o de popa según lo que le pida **menos giro**. Si el destino queda detrás, retrocede sin dar la vuelta y sigue mirando hacia donde miraba; la formación entera hace lo mismo. Si al arrastrar se pide que acabe mirando hacia otro lado, ese giro también cuenta. En una ruta puede cambiar de sentido en un recodo cerrado, como quien maniobra.
- **Marchas:** un clic manda en **sigilo** (la mitad de la velocidad máxima): el sonar pasivo enemigo no la oye moverse, pero disparar la delata y, si viene de más rápido, se la oye hasta que frena. Doble clic manda a **toda máquina**.
- **Sobremarcha:** +30 % sobre toda máquina durante **20 s** como mucho. Después el motor se recalienta y no se puede volver a pedir hasta que se enfría del todo (otros 20 s). Se puede apagar antes y el calor baja poco a poco. En formación, si una nave se recalienta, la sobremarcha se apaga para todo el grupo.
- **Formaciones:** Escolta (X), Cuña, Línea, Columna y Despliegue. Los puestos se reparten **del más grande al más chico**: el puesto 1 es para la nave de más tonelaje. En la Escolta el 1 va en el centro y los demás en las diagonales; en la Cuña, el 1 en la punta.
- **Se arma alrededor de la más grande:** al elegir una formación con la flota parada, la nave de más tonelaje no se mueve y las demás van a su puesto. Entre naves iguales, cada una toma el que le queda más a mano.
- **Espacio según el tamaño:** los puestos nunca quedan tan juntos que las naves se estorben; con un Crisol se abren más que con solo Ascuas. Un arrastre corto estrecha hasta ese mínimo, y elegir una formación nueva la vuelve a abrir.
- **Se forma de camino:** al recibir una orden, cada nave va ya hacia su sitio final y toma su puesto mientras avanza. Ninguna se aleja del destino para formarse antes: la que va por delante afloja hasta que la formación la alcanza, y la que está a un lado se acerca en diagonal. Entre naves iguales, cada una toma el puesto de llegada que le queda más a mano. Si acaban mirando hacia otro lado, la formación empieza a girar antes de llegar.
- **La más grande es la líder:** va en el centro y la formación gira con ella. En un recodo no se detiene: afloja lo que afloja la líder al girar, y las demás giran cada una por su cuenta, cortan camino y aceleran o frenan según lo lejos que estén de su puesto. Tras un giro cerrado la formación va suelta unos segundos y se rehace en marcha. En una **media vuelta en el sitio** los puestos giran en dos tiempos, para que las naves no crucen todas a la vez por el centro. Si la líder se hunde o sale del grupo, su hueco sigue en el centro y la formación gira al paso que aguantan las de fuera.
- **En la media vuelta se rehace:** si la orden cambia el rumbo de la formación **más de 90°**, cada nave toma el puesto que le queda más cerca, **sea del tamaño que sea**, y la formación puede quedar en espejo. La líder sigue en el centro. Así, en Línea o en Columna, cada nave gira casi en su sitio. Al elegir formación vuelven a repartirse por tamaño; si falta una nave, su hueco no se cierra.
- La formación marcha a la velocidad de la nave más lenta. Va más despacio si alguna se queda muy atrás, sin llegar a pararse, salvo por las rápidas, que la alcanzan en marcha: el Crisol no se detiene por sus Ascuas ni por sus Martillos.
- **Las grandes tienen paso:** el Crisol no frena ni se desvía por las naves más pequeñas de su bando. Ellas lo rodean y se quitan de su camino, y si estaban paradas vuelven después a su sitio. Entre naves iguales en formación, pasa la de puesto más bajo.
- **Sacar una nave de la formación:** si se manda una nave por su cuenta (o se hunde), **las demás no se mueven por ello**: conservan su puesto, su orden y su cola, y queda el hueco. El hueco se cierra al volver a elegir formación o separación.
- **Rutas según el tamaño:** antes de moverse, cada nave busca camino por donde cabe su casco; si hay un rodeo, lo toma. Si una nave no cabe por ningún camino, **se queda y se avisa**; las demás van.
- Los puestos que caen en roca se corren al hueco libre más cercano: en un paso estrecho la formación se estrecha sola.
- Al dar la orden se ve una **sombra en forma de flecha** del tamaño de cada nave donde acabará, como en Total War. Arrastrar con el botón derecho elige hacia dónde miran al llegar:
  - **Varias naves:** el arrastre traza el frente y su largo es el ancho. De izquierda a derecha miran hacia el fondo de la pantalla; de derecha a izquierda, hacia la cámara. Cuenta solo el sentido del arrastre, no dónde esté la flota, así que se puede apuntar a cualquier lado.
  - **Una sola nave:** va a donde empieza el arrastre y su proa mira hacia el cursor. Si el arrastre empieza sobre ella, gira sin moverse del sitio.

## IA estándar

**Estado: En prueba** (escena `escenas/prueba_ia.tscn`)

Es la IA con la que pelean las **guarniciones** y las **flotas sin almirante**. No tiene nombre ni personalidad: hace lo razonable, como el rival de dificultad media de Age of Empires. Los almirantes vendrán después, encima de ella.

- **No hace trampas:** solo sabe lo que oyen y ven sus naves, con las reglas de [Sonar y visión](sonar-y-vision.md). En sigilo no te oye moverte; a toda máquina sí, y disparar te delata.
- **Cuatro estados:** en su **puesto** (patrulla o espera), **investiga** (sabe de alguien, pero no lo tiene a tiro), **ataca** (se planta a distancia de combate, con línea libre de roca, y dispara) y **busca** (mira donde te oyó por última vez y alrededor, 45 s como mucho). Si no te encuentra, vuelve a su puesto.
- **Flota o guarnición:** la flota persigue sin límite. La guarnición solo sale a por lo que se acerca a lo que defiende, y vuelve.
- Cada nave dispara al blanco del grupo y, si no llega, al más cercano. Lanza torpedos si tiene la proa hacia el blanco y no hay una nave suya por medio; las que disparan [en ángulo](../tecnologia/armas.md#reglas-comunes) se ponen de proa un momento para soltarlos.
- **Grupos que esperan** (escena `escenas/prueba_ui_batalla.tscn`): un grupo puede empezar quieto y sin disparar. En cuanto disparan a una de sus naves, aunque fallen, **pelea el grupo entero**; los demás siguen esperando.
- **Flota que ataca** (escena `escenas/batalla_defensa.tscn`): sabe qué posición defiendes y va hacia ella en formación, con su Crisol dentro. A tus naves solo las persigue si las oye o las ve; si no encuentra a nadie, patrulla alrededor.
- **Todavía no hace:** retirarse por daño (las naves ya se hunden, pero pelean hasta el final), ir en sigilo, usar la superarma de su Arca (Aliento o Apagavelas) ni las bengalas, ni decidir cuándo hacer ping (si una nave suya lo hace, o si oye uno tuyo, sí lo aprovecha).

## Interfaz de batalla

**Estado: En prueba** (escena `escenas/prueba_ui_batalla.tscn`)

De los cuatro bocetos (Mando clásico, Sala de sonar, Oscuridad primero y Por grupos) se prueba el **Mando clásico**, como en Total War:

- **Medidor de sonar de la flota**, arriba a la izquierda, con lo que el enemigo puede captar de ella y qué nave la delata. Tres escalones: **Oculta** (quieta o en sigilo), **En el sonar** (toda máquina o sobremarcha) y **Delatada** (disparó en el último barrido, lanzó torpedos, hizo ping hace menos de 10 s o carga el Aliento). Solo resume lo que el sonar y la vista enemigos pueden captar de tu flota según las reglas de [Sonar y visión](sonar-y-vision.md). No añade reglas ni cambia quién detecta a quién.
- **Reloj de la batalla** y estado del Arca enemiga, arriba en el centro.
- **Pausa** (`Esc`): seguir, repetir, salir y el **volumen** general, que se guarda entre partidas.
- **Ayuda**, un botón pequeño arriba a la derecha: pausa la batalla y abre el [glosario](#glosario-del-juego). Al cerrarlo, la batalla sigue donde estaba.
- **Minimapa con el barrido del sonar**, abajo a la izquierda: contactos con los mismos colores que en el mapa (aro azul sin identificar, punto naranja identificado, triángulo rojo de torpedo) y el recuadro de lo que ve la cámara.
- **Una tarjeta por nave**, abajo en el centro: casco, calor del motor, torpedos listos y un punto con su escalón de sonar; pestañas por grupo.
- **Órdenes**, abajo a la derecha: formaciones, marchas (sigilo, toda máquina, sobremarcha) y armas (fuego, torpedos, Aliento, purga, bengala) y [ping](sonar-y-vision.md#pasivo-y-activo). El panel se arrastra por su cabecera y se pliega para dejar ver el mapa.
- **Ratón:** el izquierdo elige naves y, apuntando bengalas, pone cada zona; el derecho da órdenes y, apuntando, quita la última zona. Con los dos a la vez se arrastra el mapa, igual que con `WASD` o las flechas.
- **Aliento sin naves elegidas** (botón o `E`): cada pulsación pasa a la siguiente de tus Arcas, le centra la cámara y enseña el camino de su superarma hacia el cursor, hasta la roca o la nave a la vista que lo pararía. El clic izquierdo dispara a ese punto (sobre un enemigo a la vista, la proa lo sigue); el derecho sale o, si esa Arca está cargando, cancela la carga. El trazo no delata enemigos ocultos.
- **Cámara:** `F` va a las naves elegidas y, sin ninguna elegida, a tu Arca (si no llevas, a tu nave más grande). `Retroceso` dos veces vuelve a la vista del principio, sobre tu flota.
- La batalla se juzga en **Línea sin círculos de luz**: alumbran gemas, motores, fogonazos y explosiones, sobre una luz general tenue y verde azulada en el fondo marino.

Pendiente de decidir: si se suman piezas de los otros bocetos (el telégrafo de máquinas y el reloj de aguja de la Sala de sonar, el resplandor de bordes de Oscuridad primero, al quedar delatado).

## Glosario del juego

**Estado: En prueba** (escena `escenas/glosario.tscn`)

Una pantalla que explica cómo funciona el juego. Se entra desde el título o, en plena batalla, con el botón **Ayuda**, que la pausa.

- **Tres partes:** a la izquierda, los temas y subtemas; en el centro, el texto; a la derecha, una **práctica** con naves de verdad, con los dibujos que se pulsan justo encima y la ficha de lo pulsado debajo. Así se ve moverse a las naves al elegir una formación.
- **En la práctica mandas tú**, con los mismos controles que en batalla: mover en sigilo o a toda máquina, trazar el frente, elegir una nave o varias con el recuadro, mandarlas aparte y cambiar de formación. No hay enemigos ni roca.
- **La cámara se maneja igual que en batalla:** teclas, arrastrar con los dos botones, zoom, giro e ir a lo elegido.
- La práctica lleva siempre **las mismas cuatro naves** (un Martillo y tres Ascuas). En Formaciones, para que al cambiar de formación se las vea moverse de un puesto a otro.
- En los dibujos de Formaciones, cada nave es una punta de flecha, más grande cuanto mayor es su tonelaje.

Ya están **Movimiento**, que enseña a mover la cámara y es lo primero que se abre, y **Formaciones**. Sonar, Armas y Naves vienen después.
