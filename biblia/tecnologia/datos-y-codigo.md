# Estado del código frente a la biblia

**Estado: Referencia técnica.** Qué parte de la biblia ya está en el proyecto de Godot y qué falta.

| Tema de la biblia | En el código | Falta |
| --- | --- | --- |
| Gemas, estados, Ley de Resonancia (ruido, luz, eco) | `GemaDef`, `EstadoGemaDef`, shader de gema | Grado "gema fósil" |
| Afinación y elemento | `Afinacion` (fuego, hielo) | Elemento electricidad; color del hielo |
| Núcleo y gemas focales | Cada módulo saca la potencia de su propia gema; `CascoDef.potencia_nucleo` y `ModuloDef.energia` (presupuesto de energía en el astillero) | Que la energía del diseño cambie la velocidad en batalla; "NUCLEO" deja de ser grado exclusivo del Arca |
| Plantillas y requisitos de módulos | `ModuloDef` (nivel, tonelaje mínimo, investigación, energía, efecto), `CatalogoModulos`, `Tipos.Hueco`; escena `escenas/astillero.tscn` | Efectos reales de los módulos nuevos en batalla (por ahora solo texto); plantillas pesada y capital; anclajes de utilidad trasera en los modelos; árbol de investigación real en lugar del nivel I-III |
| Tonelaje | `Tipos.Tonelaje` | — |
| Armas y caída con la distancia | `ArmaDef` (con andanadas escalonadas, purga y derribo de torpedos), `ProyectilDef`, `AlientoDef`, curvas de caída, fogonazo fijo. Armas de la Forja en `datos/armas/forja/` y en escena con `ArmamentoNave` (polígono de tiro); arcos de tiro en pantalla con `ArcosTiro` | Calor que sube con el fuego y sobrecarga, efectos del fuego sobre los módulos, escudo, sonido, minas |
| Escudos | La reserva (potencia del núcleo) se gasta antes que el casco: `ArmamentoNave.escudo_max`, `casco_max`, `recibir_dano` | Que se vea, se apague y haga ruido al estar activo |
| Niebla de guerra por nivel (clásica, línea de visión, casi nula); las luces de las armas y las bengalas la abren | `SistemaVision`, shader `niebla`, `MarcasContacto`, `Bengala`; escena `escenas/prueba_niebla.tscn` | Modo silencio que atenúa la luz propia |
| Rejilla de vecinos para todo lo que se mueve (naves, torpedos, minas, drones, criaturas, enjambre, titanes) | `RejillaEspacial`: impactos, antiproximidad, Aliento y ruido ya la usan | Criaturas, minas y drones aún no existen; colisiones entre naves |
| Daño al casco | Vida única del casco y hundimiento al agotarla (`Hundimiento`); blindaje por zona golpeada en Comandante y Abisal (`ArmamentoNave.blindaje_en`) | Peso y ruido del blindaje, efectos de facción por zona, estados de módulo, ciudadela, capas por dificultad |
| Dificultad por sistemas | `PerfilDificultad` (incluye los parámetros de visión y el realce de lectura) | Quitar `penalizacion_sin_arca` (coordinación aparcada); población y suministros |
| Sonar | Barrido y contactos en `SistemaVision`; ping de los dos bandos en `PingSonar` (alcance en `CascoDef.alcance_ping`); la IA, en `OidosBando` | Que el módulo de sonar montado cambie los alcances; eco distinto según las gemas; sonido |
| Batallas: final e IA estándar | Victoria al hundir el Arca enemiga y derrota sin naves (`escenas/prueba_ui_batalla.gd`); `IaFlota` y `OidosBando`, con grupos que esperan hasta que los atacan | Otros objetivos de batalla; retirada, sigilo, Aliento, bengalas y decidir cuándo hacer ping en la IA; almirantes |
| Facciones, ciudades, economía, población, investigación | — | `FaccionDef`, `CiudadDef` con huecos, recursos, tripulación, tecnologías |
| Forja de Batis | Ascua, Martillo y Crisol con sus armas de serie | Escudo, calor, efectos sobre módulos |
