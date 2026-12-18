# Naves

**Estado: Canon**

Las naves son máquinas industriales movidas por gemas. Una flota tiene hasta 20 submarinos.

## Tonelaje

La **clase** de una nave es su **tonelaje**: ligera, media, pesada, capital o insignia. El tonelaje da el tamaño; la **facción** da la forma. Ya no hay firmas de luz por clase. Las "cinco clases" del concepto original (Vigía, Arponero, Silente, Bombarda, Arca) quedan como ideas de rol, no como clases.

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

Las **mejoras de casco** no ocupan hueco: blindaje y coraza de titán. El escudo solo se mejora con el amplificador de la utilidad trasera.

Ver [Gemas](../mundo/gemas.md#núcleo-y-gemas-focales).

## Movimiento

**Principio de diseño:** el combate es **ágil**. Las maniobras no tienen por qué ser rápidas, pero siempre debe haber **tiempo de reacción para salir de situaciones apretadas**. La referencia es moverse unas 5 veces más rápido que World of Warships en proporción al alcance, y es a propósito. Solo la nave insignia es lenta de verdad.

- La velocidad depende del motor que lleve el diseño (ver energía arriba). Los valores de cada chasis, con su motor por defecto, están en su facción.
- Los torpedos van a **60 m/s**: tardan unos 8 s en recorrer sus 500 m, tiempo para oírlos y esquivarlos.
- **Torpedos:** son el arma arriesgada para romper escudos de cerca. Una salva puede tumbar el escudo de una nave media, pero hay que acercarse a menos de 500 m, se oyen llegar, se esquivan y la antiproximidad los derriba. **Recarga base: 20 s por tubo** (ajustable).

## Escudos

- **Todas las naves llevan escudo de serie.** No ocupa hueco y no aparece en la barra de energía. Solo se mejora con el amplificador de escudo de la utilidad trasera.
- Funciona **independiente del núcleo**: ni un núcleo dañado ni el apagón del Aliento de Batis lo afectan.
- Su reserva es **igual a la potencia del núcleo** de la nave.
- El escudo tiene **reserva propia**, que se recarga **en el tablero (el mapa general), entre batallas**. Dentro de una batalla no se recarga.
- Mientras le queda reserva, **para el 100 % del daño** de láseres, rayos y flak, y ningún golpe afecta a los módulos. Al llegar a cero **cae y no vuelve** en esa batalla, y **el daño que sobra del golpe que lo tumba pasa al casco**. Los torpedos no tienen multiplicador: el escudo los para como cualquier otro daño, pero hacen mucho daño. Con el módulo de **torpedos perforantes**, cada torpedo tiene un 30 % de atravesar el escudo y reparte su daño mitad al escudo y mitad al casco, que puede dañar módulos.
- Un escudo activo **vibra y hace ruido**: protege pero delata. Se puede **apagar para esconderse**.
- Encenderlo es **instantáneo**, pero delata la nave **y su tonelaje** por la firma de ruido del núcleo. Si una nave va sin escudo y la golpean, el escudo se enciende solo al instante, pero ese primer golpe llega sin escudo y puede dañar módulos.
- Objetivo de diseño: tiempo para matar alto con escudos y bajo sin ellos.
- **Casco base = un tercio del escudo** (valor ajustable). Así el tiempo para matar es alto con escudo y bajo sin él. Los valores de cada chasis están en su facción (ver [la Forja de Batis](../facciones/forja-de-batis.md#vida-y-daño-base-ajustables-para-el-balance)).

## Efectos sobre los módulos

Cuando el escudo cae, cada golpe afecta a ciertos módulos según el tipo de ataque:

| Ataque | Efectos |
| --- | --- |
| Fuego | Motor con más probabilidad de estallar; armas que se sobrecalientan y disparan más lento; incendio interno en el casco |
| Hielo | Propulsión lenta hasta quitar la escarcha; torretas que giran más lento; blindaje agrietado |
| Electricidad | Sensores ciegos un rato; comunicaciones cortadas; gemas desafinadas; daño al núcleo |

Los efectos propios de cada facción están activos en todas las dificultades. Los efectos de estado genéricos solo en dificultades altas.

## El Arca

El **Arca** es la **nave insignia** de una flota: la más imponente y la del mejor arma. La de la Forja es el **Crisol**.

**Aparcado:** la idea de que el Arca coordina la flota y que perderla la desordena. Qué es "coordinar" no está definido por ahora.

## Modo silencio

Baja la salida del núcleo: menos potencia, menos ruido, gemas atenuadas.

Es una regla general, pero **no todas las facciones lo tienen**: la Forja de Batis no tiene modo silencio (ver [la Forja](../facciones/forja-de-batis.md#armas-y-mecánicas)).
