# Mapa sinóptico de Abysmal

Índice compacto de dónde vive cada cosa. **Léelo antes de buscar o leer archivos**: ve directo a la ruta que toca en vez de
explorar el repositorio. Versión visual (misma información): https://claude.ai/artifact/WTKRnfoaZs9v3JeRu4pZxD

- **Estados:** `canon` decidido · `disc` en discusión · `prueba` en código o en prueba · `aparcado` en espera para después · `ref` referencia.
- **Fuentes:** rutas sin prefijo = repositorio. `PF:` = archivos del proyecto (`/mnt/project-files/`), son borradores:
  lo aprobado pasa a la biblia. Si dos fuentes se contradicen, manda la biblia.
- Todo elemento nuevo responde cuatro preguntas: qué gema usa, qué ruido hace, qué luz emite y cómo se reconoce desde la
  cámara estratégica.

## Mundo

| Tema | Estado | Qué hay | Dónde |
| --- | --- | --- | --- |
| El Abismo | canon | Trincheras sin techo de roca, Límite de Presión, fumarolas, chimeneas, simas, llanuras, chasmos | `biblia/mundo/abismo.md` |
| Ecología | canon | Fumarolas → tapetes → krill y fauna → depredadores → titanes; zonas muertas | `biblia/mundo/ecologia.md` |
| Gemas | canon | Grados, Ley de Resonancia, núcleo y focales, afinación, estados | `biblia/mundo/gemas.md` · `nucleo/gemas/` · `datos/gemas/` · `datos/estados_gema/` · `datos/afinaciones/` · `escenas/vitrina_gemas.tscn` |
| Dioses | canon | Dioses lovecraftianos; Batis (fuego) | `biblia/mundo/dioses.md` |
| Ambiente visual | prueba | Atmósfera por zonas y relieve de mapas | `nucleo/ambiente/LEEME.md` · `datos/atmosferas/` · `datos/terreno/` · tallas del mapa: `nucleo/ambiente/formacion.gd` (alrededor de un punto) y `talla_curva.gd` (siguiendo una curva) · `escenas/vitrina_ambiente.tscn` · `escenas/mapas/` · PF: `ambiente/capturas/` |

## Bestiario

| Tema | Estado | Qué hay | Dónde |
| --- | --- | --- | --- |
| Titanes | canon | Ciclo del cadáver, coraza y gemas de titán, filtrador y carroñeros | `biblia/bestiario/titanes.md` |
| Filtrador y tipos de titán | disc | ¿Se espanta con ruido o luz? Dioses según facción | PF: `bestiario/titanes-discusion.txt` |
| Enjambre | canon | 3 a 5 tipos, nidos, migraciones, oleadas (criaturas pendientes) | `biblia/bestiario/enjambre.md` |

## Facciones

| Tema | Estado | Qué hay | Dónde |
| --- | --- | --- | --- |
| Resumen y reglas comunes | canon | Misma gema, tres afinaciones; ritmo de luz; torpedos iguales | `biblia/facciones/README.md` |
| La Forja de Batis | canon | Fuego/carmesí: Ascua, Martillo, Crisol (Arca), torretas de bola, antiproximidad, purga, Aliento | `biblia/facciones/forja-de-batis.md` · PF: `facciones/facciones-discusion.txt` (sección 4), `facciones/forja-combate-discusion.txt` |
| Revisiones del guardián | ref | Choques de coherencia y soluciones | PF: `facciones/revision-guardian-2.md`, `-3.md`, `-4.md` |
| Hielo | disc | Flak que congela, fumarolas muertas, gemas fósiles | `biblia/facciones/hielo.md` · PF: `facciones/facciones-discusion.txt` |
| Electricidad | disc | Ámbar, rayos a 750 m, casi muda, ciega sensores | `biblia/facciones/electricidad.md` · PF: `facciones/facciones-discusion.txt` |
| Orden del Titán | canon | Nómadas no jugables sobre cadáveres de titán | `biblia/facciones/orden-del-titan.md` |

## Civilización

| Tema | Estado | Qué hay | Dónde |
| --- | --- | --- | --- |
| Ciudades | canon | Cavernas junto a fumarolas, huecos de edificios, asedio por turnos | `biblia/civilizacion/ciudades.md` |
| Economía y población | canon | Alimento, construcción, energía; recursos especiales | `biblia/civilizacion/economia.md` |
| Investigación | canon | Árbol visible, revelaciones, veteranía | `biblia/civilizacion/investigacion.md` |

## Tecnología

| Tema | Estado | Qué hay | Dónde |
| --- | --- | --- | --- |
| Naves | canon | Cinco plantillas (una por tonelaje) y diseños de fábrica, núcleo, módulos con requisitos y niveles I-III, escudos, zonas del casco, Arca, modo silencio | `biblia/tecnologia/naves.md` · `nucleo/naves/` · `datos/cascos/` · `datos/modulos/` |
| Armas | canon | Caída con la distancia, disparos en parábola que caen al suelo si fallan, tiro adelantado a blancos en movimiento (`ArmaDef.punto_adelantado`), una andanada escalonada por ciclo (un disparo por cañón, `ArmaDef.disparos_por_andanada`), no disparan con aliados en la trayectoria, torretas con arcos (y su arco en pantalla), torpedos de proa, bengalas con una brasa que cae parpadeando (`nucleo/combate/bengala.gd`, `brasa_bengala.gd`), estelas con color de bando | `biblia/tecnologia/armas.md` · `nucleo/combate/` · `datos/armas/` · `datos/proyectiles/` |
| Arcos de tiro (en pantalla) | prueba | Como en Total War: con una nave elegida, el borde del abanico completo de cada torreta hasta su alcance y una flecha para el Aliento, sin torpedos ni antiproximidad; blanco hielo lo propio; con varias, solo una mancha tenue con la zona que cubren entre todas (stencil); tecla `Y`. Regla en la biblia | `biblia/tecnologia/armas.md#reglas-comunes` · `nucleo/combate/arcos_tiro.gd` · `nucleo/combate/arcos_tiro.gdshader` · `nucleo/combate/arcos_tiro_relleno.gdshader` · `escenas/poligono_tiro.gd` · `escenas/prueba_movimiento.gd` |
| Efectos de armas | prueba | Explosión (pulso de burbuja) e impacto en casco como atlas de Blender teñidos en Godot, con una capa de Effekseer encima (ver Producción); estelas tuyas cian, enemigas ámbar; generador de explosiones por recetas (golpe directo, contacto, proximidad, mina, secundaria, derribo) con tamaño, color y distancia; focos de luz visuales en explosiones, impactos, fogonazos de cañón y boca del Crisol (los reparte el gestor de luces, no abren la niebla) | `herramientas/blender/efectos_armas.py` · `nucleo/combate/foco_luz.gd` · `nucleo/combate/resplandor_haz.gdshader` (línea tenue del rayo del Aliento) · `arte/renders/sin-circulos/` · `arte/renders/aliento-luz/` · `arte/renders/fogonazos-luz/` · `arte/renders/bengala/` · `datos/efectos/` · `nucleo/combate/efecto_atlas.gdshader` · `nucleo/combate/explosion.gd` · `nucleo/combate/impacto.gd` · `nucleo/combate/generador_explosiones.gd` · `nucleo/datos/explosion_def.gd` · `datos/explosiones/` · `escenas/prueba_explosiones.tscn` · `arte/renders/efectos/` · PF: `efectos-armas/generador-explosiones/` |
| Hundimiento de naves | prueba | Al agotar escudo y casco la nave revienta, se le apagan las gemas, cae al fondo y queda como pecio. Vale para cualquier modelo. `ArmamentoNave.viva(nave)` dice si aún pelea; `ArmamentoNave.naves_hundibles` lo apaga para mediciones y el recorrido guiado; `Hundimiento.limpiar` quita los pecios | `biblia/tecnologia/naves.md#hundimiento` · `nucleo/combate/hundimiento.gd` · `nucleo/combate/armamento_nave.gd` (`recibir_dano`) · `arte/renders/hundimiento/` |
| Gestor de luces | prueba | Presupuesto de luz por pantalla ocupada: recorta alcances que no se notan, da prioridad a las luces que más alumbran, apaga poco a poco las que no caben y tiene cuatro niveles de calidad (sombras puntuales en Ultra). Solo cambia el dibujo, no la niebla ni la IA. Se usa con `GestorLuces.registrar(luz, importancia)` | `nucleo/luces/gestor_luces.gd` · `nucleo/combate/foco_luz.gd` · `herramientas/medir_iluminacion.tscn` (`--variantes=gestor`, `--fotos=`) |
| Luces de ambiente | prueba | Campos de luces vivas que laten sobre el fondo (tapetes verdes en la fumarola, gemas violeta en la sima, algo de vida azul pálido en el lado oscuro). Son decorado: no abren la niebla. Tienen reservada una cuarta parte del presupuesto del gestor de luces | `nucleo/ambiente/luces_ambiente.gd` (nodo `LucesAmbiente`) · `nucleo/ambiente/LEEME.md#luces-vivas` · `escenas/mapas/mapa_prueba.tscn` |
| Ráfagas de partículas | prueba | Burbujas, chispas y gotas de todas las explosiones e impactos en dos emisores compartidos, en vez de dos o tres por estallido. Se usa con `RafagasParticulas.soltar(nodo, EfectosArmas.chispas(...))`. Las burbujas salen despedidas, frenan y suben como las de las estelas (`EfectosArmas.subida_burbujas`). Las estelas siguen con su emisor | `nucleo/combate/rafagas.gd` · `nucleo/combate/rafagas.gdshader` · `arte/renders/burbujas-suben/` |
| Burbujas ascendentes | aparcado | Fuera de main: generador aleatorio de burbujas que suben (explosiones grandes, motores a toda potencia, delatan como el ruido). Parches listos para recuperarlo | PF: `standby/burbujas-ascendentes/` |
| Astillero | prueba | La nave en un dique seco con un recuadro por hueco, la flota abajo y una ficha con los módulos que caben (nivel I-III, tonelaje mínimo, energía); nivel de tecnología I-III en lugar de la investigación. Tema con ThemeGen y animaciones con TweenFX (MIT) | `escenas/astillero.tscn` · `escenas/astillero.gd` · `datos/astillero/catalogo_forja.tres` · `datos/modulos/forja/` · `nucleo/datos/catalogo_modulos.gd` · `herramientas/temas/` · `datos/temas/` · `addons/theme_gen/` · `addons/TweenFX/` |
| Datos y código | ref | Qué de la biblia ya está en Godot y qué falta; Resources (`GemaDef`, `CascoDef`, `ArmaDef`…) | `biblia/tecnologia/datos-y-codigo.md` · `nucleo/datos/` · `datos/` |

## Juego

| Tema | Estado | Qué hay | Dónde |
| --- | --- | --- | --- |
| Campaña y tablero | canon | Total War / Bannerlord; eventos; inicio con 5 naves | `biblia/juego/campana.md` |
| Batallas | canon | 10-15 min, plano sin profundidad | `biblia/juego/batallas.md` |
| Movimiento y formaciones | prueba | Escolta, Cuña, Línea, Columna, Despliegue; rutas por casco; cola de órdenes; marchas: clic = sigilo (el sonar pasivo no la oye), doble clic = toda máquina, `U` sobremarcha (+30 %, 20 s y se enfría); al sacar una nave las demás conservan puesto y órdenes (`GrupoFlota.quitar`) | `biblia/juego/batallas.md#movimiento-y-formaciones` · `nucleo/movimiento/` · `nucleo/espacio/` · `escenas/prueba_movimiento.tscn` |
| Sonar y visión | canon | Luz de los ataques (focos) y Abisal sin círculos en `#luz`; barrido 2 s, pasivo ~1.500 m, ping 1.000 m (se oye a 2.200 m); detrás de la roca, la mitad; no oye a las naves en sigilo (`MotorNave.en_sigilo`, `nucleo/vision/sistema_vision.gd`) | `biblia/juego/sonar-y-vision.md` |
| Órdenes de ataque | prueba | Como en Age of Empires: clic derecho sobre un enemigo (visible o su marca de sonar) lo ataca, se acercan a tiro y lo siguen; dura hasta la siguiente orden. Sin orden, cada nave dispara sola al enemigo visible más cercano a tiro. Alto el fuego (`Espacio` o botón Fuego): no disparan solas hasta levantarlo o hasta una orden de ataque (`alto_el_fuego`, `alternar_fuego`) | `escenas/prueba_ataque_arca.gd` (`atacar`, `_revisar_ataques`) · `escenas/demostracion.gd` |
| IA estándar | prueba | La de guarniciones y flotas sin almirante: máquina de cuatro estados (puesto, investiga, ataca, busca) sobre las órdenes de `GrupoFlota`; oye y ve con las reglas del jugador (`OidosBando`). Almirantes con personalidad: solo investigados, para después (https://claude.ai/artifact/FKR1KZdtYJTtH4iQuZqxYb) | `biblia/juego/batallas.md#ia-estándar` · `nucleo/ia/ia_flota.gd` · `nucleo/ia/oidos_bando.gd` · `escenas/prueba_ia.tscn` |
| Roca en combate | prueba | La roca para disparos, torpedos, rayos y daño de área; torretas sin fuego libre tras la roca; amortigua el sonar; torpedos y Aliento muerden la pared y abren brechas (relieve propio y Terrain3D) | `biblia/tecnologia/armas.md#reglas-comunes` · `nucleo/espacio/roca_batalla.gd` · `nucleo/ambiente/mapa_abismo.gd` (`morder`) · `nucleo/ambiente/puente_terrain3d.gd` (`morder`) |
| Interfaz de batalla | prueba | Boceto A "Mando clásico" (Total War): medidor de ruido de la flota (Silencio, Discreto, Ruidoso, Delatado), reloj y Arca enemiga, minimapa con barrido, tarjetas por nave (escudo, casco, calor, torpedos) y botones de órdenes; ping, escudo y silencio pendientes. Arranca en Abisal sin círculos de luz. Arriba a la derecha, botones de dificultad que reinician el escenario (`reiniciar_con_dificultad`); un Martillo enemigo patrulla cerca como blanco en movimiento (`--punteria` mide el acierto sin y con tiro adelantado). Bocetos de las cuatro opciones en PF | `biblia/juego/batallas.md#interfaz-de-batalla` · `nucleo/interfaz/hud_batalla.gd` · `escenas/prueba_ui_batalla.tscn` · `escenas/prueba_ui_batalla.gd` · PF: `ui-batalla/` |
| Niebla de guerra | prueba | Tres niveles; disparos y bengalas la abren; falta el sonar como fuente. Prueba en Abisal: tecla `O` sin círculos de luz (sin realce ni luz de lectura de las naves, y una luz general tenue y verde azulada; `SistemaVision.sin_circulos`, `Atmosfera.solo_luz_natural`, `Atmosfera.luz_general_natural`, `color_luz_natural`) | `nucleo/vision/` · `escenas/prueba_niebla.tscn` · PF: `vision/capturas/` |
| Dificultad por sistemas | canon | De fácil a difícil: Couch General (estilo AoE2), Comandante (estilo CoH3), Abisal | `biblia/juego/dificultad.md` · `datos/dificultad/` |

## Producción

| Tema | Estado | Qué hay | Dónde |
| --- | --- | --- | --- |
| Modelos 3D de la Forja | prueba | Un script de Blender por nave sobre `kit_forja.py`; escribe .blend y GLB | `herramientas/blender/` · `arte/blender/` · `modelos/forja/` · PF: `modelos/forja-plan-modelos.txt`, `modelos/forja/renders/` |
| Texturas de las naves | prueba | Shader de casco procedural (placas, remaches, suciedad) + mapa horneado en Blender por nave (R oclusión, G bordes); las tres naves de la Forja: Ascua y Martillo a 2048 px, Crisol a 4096 | `nucleo/naves/casco_forja.gdshader` · `nucleo/naves/materiales/` · `kit_forja.py` (`hornear`) · `arte/blender/ascua_horneado.png` · `arte/blender/martillo_horneado.png` · `arte/blender/crisol_horneado.png` · `arte/renders/horneado/` |
| Effekseer (partículas) | prueba | Plugin oficial EffekseerForGodot4 1.80.7 (MIT) activado. Efectos generados por código (no en el editor): explosión, fogonazo, impacto en casco y chispazo contra roca, blancos y teñidos en Godot con el color del elemento; luces de estallido con chispazo, enfriado y parpadeo. Binarios de Windows, Linux, macOS, Android y web; los de iOS se quitaron por tamaño | `addons/effekseer/` · `herramientas/effekseer/` (`LEEME.md`, `GeneradorEfekseer/`, `texturas.py`) · `datos/effekseer/` · `nucleo/combate/efectos_effekseer.gd` |
| Importador y prefijos de Blender | ref | `anc_`, `gema_`, `zona_`, `mov_`, `dmg_`, `lod1_`, `col_`, `brasa_`, `luz_`, `tobera_` | `README.md` (Convención de nombres) · `addons/abysmal_herramientas/` |
| Escenas de prueba y teclas | prueba | Vitrina (F5, escena principal), astillero, polígono de tiro, explosiones, ataque al Arca, interfaz de batalla, IA enemiga, movimiento, niebla, ambiente. Las que usan el mapa heredan de `escena_mapa.gd` (cámara, niebla, esperas y fotos) | `README.md` · `escenas/` · `escenas/escena_mapa.gd` |
| Escena de demostración | prueba | Recorrido guiado para enseñar el juego: naves y gemas, formaciones, rutas y cola, niebla y sonar, ataque al Arca; luego juego libre | `escenas/demostracion.tscn` · `escenas/demostracion.gd` · `README.md` |
| Piezas comunes de código | ref | Antes de escribir un efecto o un shader nuevo: luces, mallas sin sombra, burbujas de estallido y material de atlas en `EfectosArmas`; ruido y cuadros de cara a la cámara en `.gdshaderinc`; `MotorNave.distancia_plana`; `CascoDef.caja_de_mallas` | `nucleo/combate/efectos.gd` · `nucleo/ruido.gdshaderinc` · `nucleo/combate/cara_a_camara.gdshaderinc` · `nucleo/combate/arcos_tiro_comun.gdshaderinc` |
| Generadores de datos | ref | Scripts que crean `.tres`, mapas y texturas de ejemplo | `herramientas/generar_*.gd` · `herramientas/capturas_naves.gd` · `herramientas/medir_focos.tscn` (mide los FPS con muchas explosiones) · `herramientas/medir_iluminacion.tscn` (cuánto cuesta cada parte de la luz en batalla y cuántas luces caben) · `herramientas/medir_procesador.tscn` (reparte el tiempo de cada fotograma entre los scripts y el dibujo) · lo común: `herramientas/datos_comun.gd` (generadores), `herramientas/medidor_batalla.gd` (medidores) |
| PC y pruebas | ref | Godot 4.7.2 y Blender 5.3.1 en el PC Venator; clon en `C:\Users\maria\Godot\Abysmal` | `pruebas/ejecutar_pruebas.gd` |
| Coherencia y registro | ref | Regla de las cuatro preguntas, estados, registro con fecha, glosario | `biblia/README.md` · `biblia/registro-de-cambios.md` · `biblia/glosario.md` |
| Skills de desarrollo de juegos | ref | Paquete de terceros gamedev-skills (Apache 2.0): 82 guías para Claude (Godot, otros motores, disciplinas, géneros, publicación) y un `router` que elige entre ellas. Se instalan y actualizan con `npx skills`; no se editan a mano. Si contradicen la biblia o `CLAUDE.md`, mandan estos | `.claude/skills/` · `skills-lock.json` |
| Agente probador | ref | Prueba una rama en Venator con un modelo barato y devuelve solo los fallos: pruebas, escenas que cargan y capturas en una hoja, con topes de tiempo. Usa copias propias en `%TEMP%\abysmal_probador`, no el clon. Cómo encargárselo: `CLAUDE.md` | `.claude/agents/probador.md` · `herramientas/probador/probar.ps1` (lo común con el vigilante: `comun.ps1`) |
| Agente vigilante de rendimiento | ref | Compara en Venator los FPS de una rama con los de su base (tranquilo, batalla y 20 explosiones/s, versiones alternadas) y avisa si algo empeora. No mide si alguien usa el PC. Cómo encargárselo: `CLAUDE.md` | `.claude/agents/vigilante.md` · `herramientas/probador/medir.ps1` · `herramientas/medir_batalla.tscn` |
| Skills de iluminación de Scenario | ref | Paquete de terceros scenario-labs/skills (MIT): `scenario-godot-rendering-lighting` (iluminación, niebla, sombras, coste en GPU) y `scenario-godot-expert`, de la que depende. Sus scripts de Python abren Godot y, al usarlos, copian `addons/agentkit/` y escriben en `.agent_out/` (ambas fuera de Git). En Venator hay que apuntar la variable `GODOT` al ejecutable. No usar `isolate_user_dir` en el juego: cambia `project.godot`. Si contradicen la biblia o `CLAUDE.md`, mandan estos | `.claude/skills/scenario-godot-rendering-lighting/` · `.claude/skills/scenario-godot-expert/` · `skills-lock.json` |
| Tráiler | prueba | Prompts por plano para Higgsfield | PF: `trailer/prompts-limpios.txt` |
| Mercado de Steam | ref | Comparables, ventas y etiquetas | Solo en su hilo del proyecto |

_Actualizado el 22 de diciembre de 2026 (agente vigilante de rendimiento: `.claude/agents/vigilante.md`; piezas comunes de código: `escenas/escena_mapa.gd`, `nucleo/ambiente/talla_curva.gd`, `nucleo/ruido.gdshaderinc`, `herramientas/datos_comun.gd`, `herramientas/medidor_batalla.gd`; hundimiento de naves: `nucleo/combate/hundimiento.gd`; burbujas de explosiones que suben: `EfectosArmas.subida_burbujas`; ráfagas de partículas compartidas: `nucleo/combate/rafagas.gd`; luces de ambiente: `nucleo/ambiente/luces_ambiente.gd`; gestor de luces: `nucleo/luces/gestor_luces.gd`; medidores de iluminación y de procesador: `herramientas/medir_iluminacion.tscn`, `herramientas/medir_procesador.tscn`; IA estándar: `nucleo/ia/`, `escenas/prueba_ia.tscn`; alto el fuego que se mantiene: `escenas/prueba_ataque_arca.gd`; skills de desarrollo de juegos en `.claude/skills/`; salida de una nave sin mover a las demás: `GrupoFlota.quitar`; brasa de la bengala: `nucleo/combate/brasa_bengala.gd`; luz general tenue en Abisal: `Atmosfera.luz_general_natural`; andanada escalonada: `ArmaDef.disparos_por_andanada`, `ArmamentoNave._disparar_torreta` por cañón, daño de `datos/proyectiles/forja/`; tiro adelantado: `ArmaDef.punto_adelantado`, `ArmamentoNave.velocidad_de`, medición `--punteria` en `escenas/prueba_ui_batalla.gd`; botones de dificultad y Martillo enemigo en movimiento en `escenas/prueba_ui_batalla.gd`; luz en combate en la biblia: `biblia/juego/sonar-y-vision.md#luz`, `dificultad.md`, `armas.md`, Aliento en `forja-de-batis.md`; interfaz de batalla en la biblia, `biblia/juego/batallas.md#interfaz-de-batalla`, y en `nucleo/interfaz/`, `escenas/prueba_ui_batalla.tscn`; resplandor del rayo del Aliento `nucleo/combate/resplandor_haz.gdshader`; Abisal sin círculos de luz, tecla `O`; focos de luz de las explosiones `nucleo/combate/foco_luz.gd`; marchas sigilo y toda máquina: `GrupoFlota.SIGILO` / `TODA`, `MotorNave.marcha`; sobremarcha con calor: `MotorNave.SOBREMARCHA`, `GrupoFlota.poner_sobremarcha`; plantillas de casco por tonelaje en `biblia/tecnologia/naves.md`; escena del astillero `escenas/astillero.tscn`). Si cambias la arquitectura, la biblia o la ubicación de archivos,
actualiza este mapa (y la versión visual) en el mismo PR._
