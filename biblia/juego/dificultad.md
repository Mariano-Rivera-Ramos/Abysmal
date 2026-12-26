# Dificultad por sistemas

**Estado: Canon**

La dificultad **no cambia estadísticas: activa sistemas**. Cada nivel suma una capa de reglas, así el jugador aprende el juego poco a poco, y el modo más difícil es el juego completo, no uno inflado.

Cada nivel es un **rango de almirante** (*Admiral – Select Rank*). Van del más fácil al más difícil, del sillón a la primera línea:

| Nivel | Visión | Qué ve el jugador |
| --- | --- | --- |
| **Armchair** (el más fácil) | Niebla de guerra clásica, como Age of Empires II | Cada unidad ve en un radio amplio (700 m); el relieve no tapa y lo explorado queda en el mapa |
| **Staff** *(nombre provisional)* (intermedio) | Línea de visión, como Company of Heroes 3 | Se ve menos lejos (354 m por nave) y tapan la vista las paredes de las trincheras, el relieve y las naves que no son aliadas |
| **Línea** (el más difícil) | Visión casi nula | Solo el sonar, las bengalas, los disparos y la luz propia de las naves (menos cuanto más lejos). *En prueba:* sin círculos de luz alrededor de lo que ves, solo la luz del mundo y una luz general tenue y verde azulada (ver [Sonar y visión](sonar-y-vision.md#luz)) |

## Elegir rango

**Estado: En prueba** (escena `escenas/seleccion_rango.tscn`)

La primera vez que se juega, en escaramuza o en un escenario, se pasa antes por esta pantalla. El rango queda guardado y no se vuelve a preguntar; se cambia con **Dificultad**, en el título, en la pantalla de la escaramuza o con los botones de la batalla. Es una columna por rango, con sus reglas y una práctica como la del glosario, con la luz de ese rango, donde se ve en bucle cuándo ataca el enemigo: en Armchair, al entrar en su alcance (un aro); en Staff, si te ve o te oye (en sigilo no); en Línea rastrea y va a por ti. Tus naves se pueden mandar. Lo que el juego aún no cumple sale como «pronto». El editor tiene los mismos rangos, aparte, en su propia pantalla.

| Rango | Daño | Armadura | Visión | Cuándo ataca el enemigo |
| --- | --- | --- | --- | --- |
| Armchair | Simplificado *(pendiente)* | Simplificada | Alta | Al entrar en alcance *(pendiente)* |
| Staff | Por distancia | Por zona | Media + campo de visión | En cuanto sabe de ti *(pendiente)* |
| Línea | Por distancia | Por zona, modular *(pendiente)* | Sin visión + campo de visión | Busca y destruye *(pendiente)* |

Hoy el daño baja con la distancia en los tres rangos y la [IA estándar](batallas.md#ia-estándar) se comporta igual en todos.

## Otros sistemas

Otros sistemas que escalan igual:

| Sistema | Nivel bajo | Niveles altos |
| --- | --- | --- |
| Identificación de contactos | Inmediata | Progresiva, por eco de resonancia |
| Sonar activo | Sin coste | El ping delata tu posición |
| Sonar tras la roca *(en prueba)* | La atraviesa, también en el medio | Solo en el más difícil: tras ella la onda va a mitad de velocidad y llega menos lejos, y marca lo que está tras la roca (ver [Sonar y visión](sonar-y-vision.md#la-roca-amortigua-el-sonar)) |
| Gemas | Sin sobrecarga ni daño | Riesgo real |
| Criaturas | Pasivas | Las que cazan por sonido van hacia lo que capta el sonar |
| Fuego amigo | No | Desde dificultad media (por ejemplo, el Aliento de Batis daña a las naves propias). Las torretas no disparan con una nave propia en la trayectoria en ninguna dificultad |
| Daño al casco | Casco en bloque, sin zonas ni blindaje | Media: zonas con su blindaje. Alta: además, daño a módulos y al núcleo (ver [Naves](../tecnologia/naves.md#daño-al-casco)) |
| Efectos de estado genéricos | No | Sí (los propios de cada facción, siempre) |
| Población | No se gestiona; todo tarda X turnos | Se gestiona por niveles |
| Suministros | Sin límite | Hay que llevarlos |

**Aparcado:** el sistema "coordinación del Arca" que figuraba aquí.
