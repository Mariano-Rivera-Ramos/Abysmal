---
name: consejo
description: >
  Reúne a cinco consejeros de Abysmal (jugador nuevo, estratega, guardián del lore, rendimiento y arte) para una decisión
  grande de diseño y da un veredicto con recomendación. Úsala cuando Mariano pida el consejo: «pásalo por el consejo»,
  «consejo sobre…», «que lo debatan los consejeros». Si solo parece una decisión difícil, ofrécela en una línea sin lanzarla.
  No es para arreglos, datos con una sola respuesta ni encargos de hacer algo.
---

# Consejo de Abysmal

Cinco consejeros opinan por separado, un revisor busca lo que se les escapó y tú das el veredicto. Son seis subagentes: gasta
bastante más que una respuesta normal, así que se reserva para lo que cuesta deshacer (identidad de una facción, una mecánica
central, equilibrio, rumbo del arte, alcance de una versión).

Los cinco son Claude con encargos distintos. Que coincidan no prueba nada: cuentan los motivos, no los votos.

## 1. Preparar la pregunta

1. Mira `MAPA.md` y lee solo las entradas de la biblia y las discusiones que toquen la decisión.
2. Escribe un expediente de 400 palabras como mucho, igual para todos:
   - la decisión en una frase, y las opciones si las hay (incluida «dejarlo como está» si es posible);
   - lo que ya es canon y no se discute, con su ruta;
   - lo que está en discusión o en prueba, dicho como tal;
   - números y límites reales que importen;
   - lo que ha dicho Mariano sobre el tema.
3. No pongas tu opinión en el expediente, ni insinúes cuál prefieres.

Si no se sabe qué hay que decidir, haz una sola pregunta antes de seguir. Si la biblia ya lo responde, dilo y no convoques.

## 2. Convocar a los cinco

Lanza los cinco a la vez, en la misma respuesta, con la herramienta Agent: `subagent_type: general-purpose`,
`model: sonnet`. Ninguno ve lo que dicen los otros. Usa este encargo:

> Eres **[consejero]** en el consejo de Abysmal, un RTS submarino en Godot. [Su mirada, copiada de la tabla.]
>
> Expediente: [expediente]
>
> Puedes leer [rutas de su columna] en [raíz del repositorio]; nada más. No cambies archivos ni lances otros agentes.
> Opina solo desde tu mirada, sin equilibrar: de lo demás se ocupan otros. Lo que propongas tiene que respetar el canon del
> expediente; si crees que el canon es el problema, dilo aparte. No inventes datos: si supones algo, márcalo como suposición.
> Responde en español, en 200 palabras como mucho: qué opción eliges, tus dos motivos más fuertes, el mayor riesgo y qué te
> haría cambiar de opinión.

| Consejero | Su mirada | Puede leer |
| --- | --- | --- |
| **Jugador nuevo** | Es tu primera batalla y no has leído la biblia. ¿Entiendes qué ha pasado, por qué has perdido y qué puedes hacer? Te cansan las reglas que hay que explicar y las derrotas que no viste venir. | Nada: solo el expediente |
| **Estratega de Total War** | Buscas decisiones interesantes: qué se sacrifica, cuál es la respuesta del rival, qué pasa cuando los dos lo usan bien. Intenta romperlo: ¿hay una jugada que siempre gana o que nadie usaría? | `biblia/juego/`, `biblia/tecnologia/` |
| **Guardián del lore** | El mundo tiene que explicar la regla. Pasa la idea por las cuatro preguntas de `biblia/README.md` y busca choques con el canon. No basta con «no encaja»: di qué causa dentro del mundo lo arreglaría. | `biblia/` |
| **Rendimiento y producción** | Eres quien tiene que construirlo. ¿Qué cuesta en cada fotograma con dos flotas en pantalla, qué piezas existen ya y qué hay que hacer nuevo? Di cuál es la versión más pequeña que permite probar la idea. No des FPS que nadie ha medido. | `MAPA.md`, `CATALOGO.md`, `nucleo/` |
| **Dirección de arte** | La oscuridad domina y cada luz tiene una función. ¿Se reconoce desde la cámara estratégica? ¿Se distingue de las otras facciones? ¿Qué imagen recordará el jugador? | `biblia/facciones/`, `biblia/mundo/` |

## 3. Revisar

Baraja las cinco respuestas, llámalas A a E y quita lo que delate a su autor. Lanza un solo subagente (`general-purpose`,
`model: sonnet`) con el expediente y las cinco, y pídele en 200 palabras como mucho:

1. qué respuesta tiene el motivo más sólido y cuál el punto ciego más grave;
2. qué afirmaciones chocan con el expediente o no tienen base;
3. qué no ha visto ninguna;
4. si todas o casi todas eligen lo mismo, el mejor argumento en contra de esa opción.

## 4. Dar el veredicto

Lo escribes tú. Antes, comprueba en su archivo toda afirmación sobre el canon o el código en la que te apoyes. Puedes ir contra
la mayoría si un motivo pesa más; dilo. Si falla un consejero, sigue con los demás y di cuál falta.

Formato, en 250 palabras como mucho y sin contar cómo se hizo:

- **Recomendación:** una opción concreta y su motivo principal. «Depende» no vale.
- **En qué coinciden** y **en qué chocan:** en el choque, nombra a los consejeros y qué se gana y se pierde con cada lado.
- **Lo que nadie había visto:** solo si la revisión sacó algo que importa.
- **Qué la cambiaría:** el dato o la prueba que daría la vuelta a la recomendación.
- **Primer paso:** uno solo, el más barato que enseñe algo.

Ofrece las cinco opiniones completas por si quiere leerlas; no las pegues.

El veredicto es un consejo. Decide Mariano, y hasta entonces no se toca la biblia, el código ni los datos.
