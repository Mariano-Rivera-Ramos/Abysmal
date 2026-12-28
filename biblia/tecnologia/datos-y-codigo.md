# Estado del código frente a la biblia

**Estado: Referencia técnica.** Qué parte de la biblia ya está en el proyecto de Godot y qué falta.

| Tema de la biblia | En el código | Falta |
| --- | --- | --- |
| Gemas, estados, Ley de Resonancia (luz, eco) | `GemaDef`, `EstadoGemaDef`, shader de gema | Grado "gema fósil" |
| Afinación y elemento | `Afinacion` (fuego, hielo) | Elemento electricidad |
| Núcleo y gemas focales | Cada módulo saca la potencia de su propia gema; `CascoDef.potencia_nucleo` y `ModuloDef.energia` (presupuesto de energía en el astillero) | "NUCLEO" deja de ser grado exclusivo del Arca |
| Plantillas y requisitos de módulos | `ModuloDef` (nivel, tonelaje mínimo, investigación, energía, efecto), `CatalogoModulos`, `Tipos.Hueco`; escena `escenas/astillero.tscn`; los módulos de cada clase del jugador en `FlotaJugador` y sus efectos en batalla con `DisenoNave.mejora` | Minas, señuelo, tubo de bengalas y gema-faro (`ModuloDef.pendiente`); plantillas pesada y capital; anclajes de utilidad trasera en los modelos; árbol de investigación real en lugar del nivel I-III |
| Tonelaje | `Tipos.Tonelaje` | — |
| Armas y caída con la distancia | `ArmaDef` (con andanadas escalonadas, purga y derribo de torpedos), `ProyectilDef`, `AlientoDef`, `ApagavelasDef`, curvas de caída, fogonazo fijo. Armas de la Forja en `datos/armas/forja/` y en escena con `ArmamentoNave` (polígono de tiro); arcos de tiro en pantalla con `ArcosTiro` | Calor que sube con el fuego y sobrecarga, efectos del fuego sobre los módulos, minas |
| Niebla de guerra por nivel (clásica, línea de visión, casi nula); las luces de las armas y las bengalas la abren | `SistemaVision`, shader `niebla`, `MarcasContacto`, `Bengala`; escena `escenas/prueba_niebla.tscn` | — |
| Rejilla de vecinos para todo lo que se mueve (naves, torpedos, minas, drones, criaturas, enjambre, titanes) | `RejillaEspacial`: impactos, antiproximidad, Aliento y sonar ya la usan | Criaturas, minas y drones aún no existen; colisiones entre naves |
| Daño al casco | Vida única del casco y hundimiento al agotarla (`Hundimiento`); blindaje por zona golpeada en Staff y Línea (`ArmamentoNave.blindaje_en`) | Peso del blindaje, efectos de facción por zona, estados de módulo, ciudadela, capas por dificultad |
| Dificultad por sistemas | `PerfilDificultad` (incluye los parámetros de visión y el realce de lectura) | Quitar `penalizacion_sin_arca` (coordinación aparcada); población y suministros |
| Sonar | Barrido y contactos en `SistemaVision`; ping de los dos bandos en `PingSonar` (alcance en `CascoDef.alcance_ping`); la IA, en `OidosBando`; el tuyo suena (`Sonidos`) | Eco distinto según las gemas |
| Batallas: final e IA estándar | Victoria al hundir el Arca enemiga y derrota sin naves (`escenas/prueba_ui_batalla.gd`); `IaFlota` y `OidosBando`, con grupos que esperan hasta que los atacan | Otros objetivos de batalla; retirada, sigilo, Aliento, bengalas y decidir cuándo hacer ping en la IA; almirantes |
| Facciones, ciudades, economía, población, investigación | — | `FaccionDef`, `CiudadDef` con huecos, recursos, tripulación, tecnologías |
| Coro de Hadal | Vigilia, Sepulcro y Tenebrario; flak en área (`ArmaDef.dano_en_borde`) | Escarcha (en espera), blindaje agrietado, superarma, módulos |
| Forja de Batis | Ascua, Martillo y Crisol con sus armas de serie | Calor, efectos sobre módulos |
