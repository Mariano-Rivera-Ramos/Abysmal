# El Coro de Hadal

**Estado: En discusión.** Es la facción del hielo. Lo de "ya decidido" es firme; el resto se discute en `facciones/facciones-discusion.txt` de los archivos del proyecto.

Lo que ya está decidido:

- Se llama **el Coro de Hadal**: su "coro" es el silencio.
- Su elemento es el **hielo** y su color, el **índigo**.
- Su arma principal es el **[flak](#flak)**, una carga que explota y congela; su área y su fuerza bajan con la distancia.
- Viven en **fumarolas muertas**. Descienden de los habitantes de fumarolas que se apagaron por movimientos geotérmicos y que se adaptaron.
- **No** recuperan energía robando calor en combate.
- Su ataque en la propulsión deja la nave lenta hasta quitar la escarcha.
- La Forja cree que Batis los abandonó.
- **Recarga de sus gemas** (en el tablero, nunca en batalla):
  - Ciudad: gemas fósiles que se cargan en pozos geotérmicos y campos de escarcha; cada una tarda varios turnos.
  - Flota: atracada en ciudad propia (rápido), anclada sobre una fumarola apagada (lento) o al ganar una batalla, según el tamaño de la flota vencida.
  - Solo la **gema devoradora** puede devorar una fumarola viva. Se construye en la ciudad, la lleva el Arca y se planta en la fumarola; si el Arca cae en el camino, se pierde.

- Su superarma es la **[Apagavelas](#apagavelas)**: no destruye, deja sin energía.

En discusión: su mitología y el resto de su economía.

## Naves

| Nave | Tonelaje | Torretas | Tubos | Antiproximidad |
| --- | --- | --- | --- | --- |
| **Vigilia** | Ligera | 2 medianas | 2 | 4 |
| **Sepulcro** | Media | 2 dobles | 2 | 4 |
| **Tenebrario** (Arca) | Insignia | 2 dobles pesadas y la [Apagavelas](#apagavelas) a proa | — | 10 |

Casco y velocidad, en prueba, son los de Ascua, Martillo y Crisol. Cada tubo del Tenebrario se compara con uno del Crisol; el Crisol lleva más tubos (cinco frente a cuatro) y por eso tiene más ataque.

**Módulos en el astillero** *(propuesta)*: de momento Hadal solo monta los que no son propios de la Forja: torpedos guiados y perforantes, antiproximidad de doble cañón, motores, refuerzo de motor, refuerzo de casco y un sonar de serie. Son los mismos, con los mismos [números](forja-de-batis.md#módulos). Suya, de momento, solo es la [Apagavelas](#apagavelas), en el Tenebrario.

## Flak

**En prueba, números propuestos y ajustables.** La torreta lanza una gema vaciada que lleva **espoleta de tiempo**: se rompe al llegar a la distancia del blanco y se traga el calor de una zona. De lejos llega medio llena: estalla en la mitad de radio y pega un 60 % menos.

| Torreta | Golpe directo, por disparo | Radio de cerca / a 475 m / a 950 m | Cadencia |
| --- | --- | --- | --- |
| Mediana | 4,2 | 12 / 9 / 6 m | cada 3 s |
| Doble | 5 | 18 / 13,5 / 9 m | cada 3,5 s |
| Doble pesada | 7 | 24 / 18 / 12 m | cada 4 s |

- **Explosiones cronometradas**, como el flak antiaéreo de la Segunda Guerra Mundial. Los disparos estallan en el agua justo delante del casco, aunque no toquen nada, y también los que pasan de largo. Si antes topan con un casco, estallan ahí.
- **Todo estalla a la vez.** Los cañones de una nave tiran juntos, no escalonados como en la Forja: las torretas se esperan, y la que está más cerca del blanco sale un poco después. La espoleta falla hasta 0,03 s, unos 11 m (0,02 s la mediana, que tiene menos radio), y eso reparte la nube.
- **Papel:** frente al láser, pega menos de cerca y más seguro de lejos y contra naves pequeñas, porque no necesita acertar.
- El golpe directo pega **un 40 % más que el láser de la Forja del mismo tamaño** (la doble, un 25 %), pero casi ningún disparo llega a tocar el casco. Las naves de alrededor reciben una parte, del 100 % junto al estallido al 25 % en el borde.
- En vuelo se ve **igual que el láser de la Forja del mismo tamaño**, con su trazo de burbujas, pero en índigo.
- La caída es suave: a media distancia (475 m) conserva el 75 % del radio y el 70 % del daño; a 950 m, el 50 % y el 40 %.
- Si falla y da en la roca o en el suelo, estalla allí y alcanza a quien esté cerca.
- Con fuego amigo (desde Staff), también daña a las naves propias.
- El estallido es una **implosión**: el calor de alrededor cae en espiral hacia un círculo con el borde de escarcha, que se rellena girando de fuera hacia dentro, primero índigo y detrás negro; al llenarse se desploma hasta un punto y salta en chispas con un estallido pequeño y muy brillante, que alumbra como un impacto de la Forja y deja una nube de nieve y copos. Se ve **hasta donde daña** (la tabla de arriba).
- Las naves alcanzadas se cubren de escarcha blanca, que se quita sola en unos 33 s.
- La [escarcha](../tecnologia/naves.md#escarcha) que frena está **en espera**: por ahora solo se ve.

## Apagavelas

**En prueba, números propuestos y ajustables.** La superarma fija de proa del Tenebrario: un pulso que **apaga las naves que atraviesa**. No hace daño ni estalla.

| Carga | Espera | Alcance | Velocidad | Radio del anillo, al salir / a 1.800 m | Apagón, de cerca / a 1.800 m |
| --- | --- | --- | --- | --- | --- |
| 15 s | 60 s | 1.800 m | 600 m/s | 20 / 120 m | 5 / 2,5 s |

- **Sin energía**, una nave no dispara, no lanza torpedos, no lanza bengalas, no hace ping, no se defiende de torpedos y no gobierna: sigue por inercia y se va parando. Si estaba cargando su propia superarma, pierde la carga. Después sus gemas parpadean y vuelven.
- Atraviesa todas las naves; solo la **roca** la para, y protege a quien está detrás. Los torpedos que cruza se pierden sin estallar.
- Con fuego amigo (desde Staff) también apaga a las naves propias.
- El Tenebrario **no se queda a oscuras** al disparar, al contrario que el Crisol: bebe la energía de los demás en vez de gastar la suya.
- **Gema:** la gema de titán de su núcleo.
- **Sonar:** lo capta mientras carga, como al Aliento de Batis. La carga se cancela sin coste.
- **Luz:** casi ninguna. Mientras carga, sus faroles se apagan uno a uno, de popa a proa, y la luz se junta en la boca. El pulso solo brilla en el borde, índigo.
- **Desde la cámara estratégica:** un aro índigo con el centro negro que se ensancha, y las luces del enemigo que se apagan a su paso.
