# Batallas

**Estado: Canon**

Las batallas en tiempo real: uno de los dos momentos del juego (el otro es el **tablero**, ver [Campaña](campana.md)). Todo lo que la biblia dice de naves en combate (armas, escudos, movimiento, sonar) pertenece a este momento.

## Duración

- **Duración objetivo: entre 10 y 15 minutos de media.** Los tiempos de armas (calor, recargas, el Aliento de Batis) se ajustan a esa duración.

## Plano de batalla

- La batalla transcurre en un **plano**: las naves **no cambian de profundidad**. A Mariano le gustaría que pudieran, pero se descarta.
- Aun así, **las explosiones son esferas**: el daño de área alcanza también por debajo, y las minas flotan un poco por debajo del plano. Ver [zonas del casco](../tecnologia/naves.md#zonas-del-casco).
- Para compensar esa falta, los **mapas de batalla tienen que ser interesantes**: el terreno del abismo (trincheras, chimeneas, fumarolas, zonas muertas, restos de titanes) es lo que da variedad táctica. Ver [El Abismo](../mundo/abismo.md).
- La roca **para los disparos y amortigua el sonar**, y los impactos fuertes la **muerden** hasta abrir brechas (ver [Armas](../tecnologia/armas.md#reglas-comunes)).
- Ver también [Sonar y visión](sonar-y-vision.md) y [Naves](../tecnologia/naves.md#movimiento).

## Movimiento y formaciones

**Estado: En prueba** (escena `escenas/prueba_movimiento.tscn`)

- Las naves solo avanzan por la proa: giran, aceleran y frenan con los valores de su chasis. Tienen **marcha atrás lenta** (30 % de la velocidad), para retroceder poco o despegarse de la roca.
- **Marchas:** un clic manda en **sigilo** (la mitad de la velocidad máxima): el sonar pasivo enemigo no la oye moverse, pero disparar la delata y, si viene de más rápido, se la oye hasta que frena. Doble clic manda a **toda máquina**.
- **Sobremarcha:** +30 % sobre toda máquina durante **20 s** como mucho. Después el motor se recalienta y no se puede volver a pedir hasta que se enfría del todo (otros 20 s). Se puede apagar antes y el calor baja poco a poco. En formación, si una nave se recalienta, la sobremarcha se apaga para todo el grupo.
- **Formaciones:** Escolta (X), Cuña, Línea, Columna y Despliegue. Los puestos se reparten **del más grande al más chico**: el puesto 1 es para la nave de más tonelaje. En la Escolta el 1 va en el centro y los demás en las diagonales; en la Cuña, el 1 en la punta.
- La formación marcha a la velocidad de la nave más lenta y espera a que todas estén en su puesto antes de salir.
- **Rutas según el tamaño:** antes de moverse, cada nave busca camino por donde cabe su casco; si hay un rodeo, lo toma. Si una nave no cabe por ningún camino, **se queda y se avisa**; las demás van.
- Los puestos que caen en roca se corren al hueco libre más cercano: en un paso estrecho la formación se estrecha sola.
- Al dar la orden se ve una **sombra en forma de flecha** del tamaño de cada nave donde acabará, como en Total War. Arrastrar con el botón derecho elige el frente y el ancho.

