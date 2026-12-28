# Catálogo de funciones compartidas

**Míralo antes de escribir una función.** Si ya hay una, úsala; si casi sirve, amplíala. Si vas a copiar algo que ya está en otro
archivo, pásalo a la clase de su tema (o a una nueva si ninguna encaja) y llámalo desde los dos sitios.

Generado con `python3 herramientas/guardian/catalogo.py`: no lo edites a mano. Los textos salen del comentario `##` de cada función.

## Combate y efectos

**`ArcosTiro`** · `nucleo/combate/arcos_tiro.gd`

- `mostrar(arm_: ArmamentoNave, ver: bool, detalle := true)`: Enseña u oculta los arcos de la nave de `arm_`.
- `esta_visible(arm_: ArmamentoNave) -> bool`

**`ArmamentoNave`** · `nucleo/combate/armamento_nave.gd`

- `montar(nave_: Node3D, diseno_: DisenoNave, bando_: int, afinacion_: Afinacion = null) -> ArmamentoNave`: Pone a una nave las armas de su diseño.
- `de(n: Node) -> ArmamentoNave`: El armamento de una nave, o null si no lleva.
- `viva(n) -> bool`: ¿Sigue existiendo y peleando? Sin tipo: puede llegar una nave ya borrada.
- `choque_segmento(arbol: SceneTree, a: Vector3, b: Vector3, excluir: Node3D, bando_: int, margen := 0.0, cuenta := Callable()) -> Dictionary`: La primera nave cuyo casco corta el segmento a-b, sin contar `excluir` ni, sin fuego amigo, las del mismo bando.
- `centro_global_de(n: Node3D) -> Vector3`
- `velocidad_de(n: Node3D) -> Vector3`: Velocidad (m/s) de una nave o de un torpedo, para adelantar el tiro.

**`Bengala`** · `nucleo/combate/bengala.gd`

- `lanzar(padre: Node, desde: Vector3, hacia: Vector3, def: ProyectilDef) -> Bengala`

**`BrasaBengala`** · `nucleo/combate/brasa_bengala.gd`

- `soltar(padre: Node, desde: Vector3, def: ProyectilDef) -> BrasaBengala`
- `parpadeo(t: float, semilla: float) -> float`: Brillo del parpadeo en el instante `t`, de PARPADEO_MIN a 1: destellos irregulares (dos ritmos que no encajan), sin saltos bruscos.

**`EfectosArmas`** · `nucleo/combate/efectos_armas.gd`

- `material_burbuja(tinte_agua: Color = Color.BLACK) -> ShaderMaterial`
- `color_bando(bando: int) -> Color`
- `material_aditivo(color: Color, energia: float) -> StandardMaterial3D`: Material que solo suma luz: trazos, destellos y chispas.
- `malla_atlas(ruta: String, columnas: int, filas: int, color: Color, energia_calor: float, suavizado: float, adelanto: float) -> MeshInstance3D`: Cuadro de un estallido animado con un atlas de Blender (efecto_atlas.gdshader).
- `cuadro_a_camara(material: Material, suavizado: float, adelanto: float) -> MeshInstance3D`: Cuadro que mira siempre a la cámara, para un sombreador con `suavizado` y `adelanto`.
- `malla_sin_sombra(malla: Mesh, material: Material) -> MeshInstance3D`: Malla que solo se ve: no da sombra.
- `nucleo_brillante(color: Color, energia: float) -> MeshInstance3D`: Bolita que brilla: el magnesio de la bengala y su brasa.
- `luz(color: Color, alcance: float, energia: float, atenuacion := 1.0) -> OmniLight3D`: Luz de un arma o un estallido, sin sombra: abre la niebla de guerra (SistemaVision.luz_reveladora).
- `burbujas(cantidad: int, vida: float, tamano: float, calor: Color = Color.BLACK, bando: int = -1) -> CPUParticles3D`: Emisor de burbujas en coordenadas del mundo: se quedan donde nacen y suben.
- `burbujas_estallido(cantidad: int, vida: float, tamano: float, calor: Color, explosividad: float, radio: float, radio_emision: float, empuje: Vector2, freno: Vector2) -> CPUParticles3D`: Burbujas que un estallido de `radio` metros lanza en todas direcciones de una vez.
- `subida_burbujas(tamano: float) -> Vector3`: Cómo suben, una vez frenado el empujón, las burbujas de un estallido (RafagasParticulas.soltar): aceleración mínima y máxima, y segundos que aceleran antes de seguir a velocidad constante.
- `chispas(cantidad: int, vida: float, velocidad: float, tamano: float, color: Color) -> CPUParticles3D`: Chispas o brasas que salen disparadas y se apagan enseguida.
- `copos(cantidad: int, radio: float, color: Color) -> CPUParticles3D`: Copos de escarcha que un estallido de `radio` metros deja en el agua.
- `explosion(padre: Node, pos: Vector3, radio: float, elemento_color: Color, radio_luz: float, duracion_luz: float, con_brasas: bool = true) -> ExplosionSubmarina`: Una explosión submarina en `pos`.
- `impacto(padre: Node, pos: Vector3, radio: float, color: Color, radio_luz: float, duracion_luz: float, normal: Vector3 = Vector3.UP, contra_roca: bool = false) -> Node3D`: Un disparo que da en un casco: chispazo, vapor y metal fundido.
- `destello(padre: Node, pos: Vector3, tamano: float, color: Color, alcance_luz: float, duracion: float, energia_luz: float = 4.0, luz_corta := false) -> Destello`: Un destello corto: fogonazo de cañón, chispazo, brillo de carga.
- `energia_luz(t: float, duracion: float, energia: float, semilla: float) -> float`: Luz de un estallido en el instante `t`: un chispazo blanco las primeras décimas (hasta el triple de fuerte), luego se apaga al cuadrado y parpadea como el fuego mientras queda calor.
- `color_luz(color: Color, t: float, duracion: float) -> Color`: Color de esa luz: nace casi blanca y se enfría al color del elemento en la primera mitad de su vida.
- `fogonazo(padre: Node, pos: Vector3, tamano: float, color: Color, alcance_luz: float, duracion: float, energia_luz_: float, direccion: Vector3, foco := 0.0, luz_corta := false) -> Destello`: Fogonazo de cañón: el destello de siempre más las lenguas, el chispazo en estrella y el humo de Effekseer, que salen hacia `direccion`.
- `soltar_y_borrar(emisor: GeometryInstance3D, despues: float)`: Se borra sola cuando acaba de emitir.
- `escena_de(nodo: Node) -> Node`: La batalla en curso de `nodo`, su pantallita o su escena: lo compartido que cuelga de ella se va con ella.
- `textura(ruta: String) -> Texture2D`: Textura que se queda cargada.
- `preparar()`: Carga lo que usan los estallidos al montar las naves, no en el primer disparo.
- `a_gpu(p: CPUParticles3D, zona: AABB) -> GPUParticles3D`: El mismo emisor, calculado en la GPU: con muchas explosiones a la vez, las burbujas en CPU se comían el fotograma.
- `caja(r: float) -> AABB`: Caja centrada de semilado `r`.

**`EfectosEffekseer`** · `nucleo/combate/efectos_effekseer.gd`

- `disponible() -> bool`
- `lanzar(padre: Node, nombre: String, pos: Vector3, escala: float, color: Color, adelante: Vector3 = Vector3.ZERO, arriba: Vector3 = Vector3.ZERO, velocidad: float = 1.0) -> Node3D`: Lanza el efecto `nombre` (explosion, fogonazo, impacto, chispazo_roca) en `pos`, a `escala` metros por unidad y teñido de `color`.
- `se_ve(camara: Camera3D, pos: Vector3, radio: float) -> bool`: Si una esfera de `radio` metros en `pos` entra en el encuadre y se ve de un tamaño que se distinga.

**`FocoLuz`** · `nucleo/combate/foco_luz.gd`

- `seguir(luz: OmniLight3D, energia: float, alcance: float, separar: Vector3, halo := 4.0, fijo := false) -> FocoLuz`

**`FormaCasco`** · `nucleo/combate/forma_casco.gd`

- `caja_de(nave_: Node3D) -> AABB`: Caja del casco de una nave (con armas o sin ellas), en sus coordenadas.
- `radio_de_caja(caja_: AABB) -> float`

**`GeneradorExplosiones`** · `nucleo/combate/generador_explosiones.gd`

- `detonar(padre: Node, pos: Vector3, receta_: ExplosionDef, escala_: float = 1.0, color_: Color = Color.BLACK, normal_: Vector3 = Vector3.UP, distancia_casco_: float = -1.0) -> GeneradorExplosiones`: Detona `receta` en `pos` (coordenadas del mundo) bajo `padre`.
- `receta_arma(arma: ArmaDef, tipo: ExplosionDef.Detonacion) -> ExplosionDef`: Receta para el proyectil de un arma: tamaño y luz salen del ProyectilDef; las piezas, de la forma de detonar.
- `escala_a_distancia(arma: ArmaDef, distancia: float) -> float`: Escala de una detonación a `distancia` metros del tirador: la misma caída que la luz del impacto (biblia: el ataque pierde fuerza con la distancia).

**`Hundimiento`** · `nucleo/combate/hundimiento.gd`

- `hundir(arm_: ArmamentoNave) -> Hundimiento`
- `limpiar(escena: Node, bando := -1)`: Quita de `escena` los pecios de `bando` (-1 = todos).

**`ImpactoCasco`** · `nucleo/combate/impacto_casco.gd`

- `hay_atlas() -> bool`

**`MontajeArma`** · `nucleo/combate/montaje_arma.gd`

- `dispersar(dir: Vector3, grados: float) -> Vector3`: `dir` desviada al azar hasta `grados`.

**`RafagasParticulas`** · `nucleo/combate/rafagas_particulas.gd`

- `soltar(donde: Node3D, p: CPUParticles3D, subida := Vector3.ZERO)`: Suelta la ráfaga `p` donde está `donde`, con `p.direction` en el mundo.

**`RayoAliento`** · `nucleo/combate/rayo_aliento.gd`

- `grosor_a(distancia: float, alcance: float) -> float`: Fracción del ancho que le queda al chorro a `distancia` de la boca.

**`TorretaNave`** · `nucleo/combate/torreta_nave.gd`

- `boca_local(torreta: Node3D, c: int, canones: int) -> Vector3`: Dónde acaba el cañón `c` de `canones`, en las coordenadas de la torreta.

## Sonido

**`Sonidos`** · `nucleo/sonido/sonidos.gd`

- `tocar(donde: Node3D, punto: Vector3, sonido: SonidoDef, revienta_en := -1.0)`: Toca `sonido` en `punto`, en la escena de `donde`.
- `de_explosion(radio: float) -> SonidoDef`: El sonido de una explosión de `radio` metros que no trae el suyo.

## Luces

**`GestorLuces`** · `nucleo/luces/gestor_luces.gd`

- `registrar(luz: OmniLight3D, importancia := 1.0, ambiente := false)`: Pone una luz bajo el presupuesto de pantalla.
- `instancia() -> GestorLuces`
- `alcance_util(energia: float, atenuacion: float, alcance: float, umbral: float) -> float`: Metros a los que la luz cae por debajo de `umbral`, sin pasar de `alcance`.
- `pantalla_cubierta(radio: float, distancia: float, tan_medio_fov: float, aspecto: float) -> float`: Parte de la pantalla (0 a 1) que cubre una esfera de `radio` a `distancia`.
- `repartir(valores: PackedFloat32Array, costes: PackedFloat32Array, presupuesto: float) -> PackedFloat32Array`: Reparte: de más a menos valor por coste, da el peso que cabe a cada una.

## Espacio y roca

**`RejillaEspacial`** · `nucleo/espacio/rejilla_espacial.gd`

- `entrar(n: Node3D, capa: int, radio: float = 0.0)`: Apunta `n` en la rejilla.
- `salir(n: Node3D)`: Saca `n` de la rejilla del todo.
- `contiene(n: Node3D) -> bool`
- `cantidad(capas: int = Capa.TODAS) -> int`: Cuántas cosas hay en escena, de `capas` (todas si no se dice).
- `cerca(p: Vector3, radio: float, capas: int = Capa.TODAS) -> Array[Node3D]`: Todo lo de `capas` cuyo círculo toca el círculo de radio `radio` en `p` (XZ).
- `en_segmento(a: Vector3, b: Vector3, margen: float = 0.0, capas: int = Capa.TODAS) -> Array[Node3D]`: Lo que hay en las celdas que cruza el segmento a-b (más `margen`): los candidatos para un impacto.
- `vaciar()`: Vacía la rejilla (al cambiar de escena o en las pruebas).
- `refrescar_ya()`: Fuerza a releer las posiciones aunque sea el mismo fotograma (pruebas).

**`RocaBatalla`** · `nucleo/espacio/roca_batalla.gd`

- `hay_mapa() -> bool`
- `es_roca(p: Vector3) -> bool`: ¿Hay roca en este punto?
- `corte(a: Vector3, b: Vector3, margen_inicio := 0.0, margen_fin := 0.0, paso_m := -1.0, salir_de_roca := true) -> Variant`: Primer punto de roca en el segmento a-b, o null si está libre.
- `corte_proyectil(a: Vector3, b: Vector3, recorrido: float) -> Variant`: Para proyectiles que avanzan a-b en cada fotograma tras recorrer `recorrido`.
- `altura_suelo(p: Vector3) -> float`: Altura del suelo bajo `p`, o NAN si no hay mapa (o el punto cae fuera).
- `corte_suelo(a: Vector3, b: Vector3) -> Variant`: Punto donde un proyectil que cae de `a` a `b` toca el suelo del mapa, o null si sigue en el agua.
- `morder(punto: Vector3, arma: ArmaDef) -> bool`: Un impacto muerde la roca del mapa (si el arma muerde y hay mapa).
- `libre(a: Vector3, b: Vector3, margen_inicio := 0.0, margen_fin := 0.0, paso_m := -1.0) -> bool`: ¿Línea libre de roca entre a y b?
- `distancia_sonar(desde: Vector3, hasta: Vector3, alcance: float) -> float`: Distancia de escucha equivalente: desde la roca el sonido avanza más despacio (atenuacion_sonar), así que lo que queda detrás cuenta como más lejos.
- `tapa_sonar(desde: Vector3, hasta: Vector3) -> bool`: ¿Hay roca entre quien escucha y lo que suena?
- `metros_hasta_roca(desde: Vector3, hasta: Vector3) -> float`: Metros desde `desde` hasta la primera roca en el camino a `hasta`, o INF.

## Movimiento

**`DibujoOrdenes`** · `nucleo/movimiento/dibujo_ordenes.gd`

- `material(c: Color) -> StandardMaterial3D`: Material plano que se ve a través de todo, para marcas sobre el agua.
- `aro(radio: float, grosor: float, material_: Material) -> MeshInstance3D`: Aro plano alrededor de una nave (`radio` interior y `grosor` en metros).

**`FormacionFlota`** · `nucleo/movimiento/formacion_flota.gd`

- `medidas_de(motores: Array[MotorNave]) -> PackedVector2Array`: Ancho (x) y largo (y) de cada nave, en el orden de `motores`.
- `puestos(tipo: Tipo, n: int, separacion: float, medidas := PackedVector2Array()) -> Array[Vector3]`: Puestos de `n` naves.
- `ancho(tipo: Tipo, n: int, separacion: float) -> float`: Ancho de la formación de lado a lado (m), para ajustar la separación al ancho que pide el jugador al arrastrar.
- `hueco_minimo(a: Vector2, b: Vector2) -> float`: Metros de agua que piden entre sus cascos dos naves con esas `medidas`: con menos, los motores se empujan (EsquiveNave.apartarse) y no se quedan en su puesto.
- `hueco(d: Vector3, a: Vector2, b: Vector2) -> float`: Metros de agua entre los cascos de dos naves paralelas; `d` va de una a otra en coordenadas de la formación.
- `separacion_minima(tipo: Tipo, medidas: PackedVector2Array) -> float`: La separación más corta con la que esas naves caben en sus puestos sin estorbarse: el Crisol pide mucha más que un grupo de Ascuas.
- `rumbo_arrastre(arrastre: Vector3, una_sola: bool) -> float`: Rumbo final (rotation.y) que pide un arrastre en el plano.
- `frente(tipo: Tipo, desde: Vector3, arrastre: Vector3, medidas: PackedVector2Array, separacion: float, limites: Vector2) -> Dictionary`: La formación que pide un arrastre en el agua desde `desde`: el largo del arrastre es su ancho, entre las separaciones `limites` y nunca menos de la que piden las naves por sus `medidas`, en orden de puesto.

**`GrupoFlota`** · `nucleo/movimiento/grupo_flota.gd`

- `ordenar_por_tamano(lista: Array[MotorNave]) -> Array[MotorNave]`
- `exacto(grupos: Array[GrupoFlota], naves: Array[MotorNave]) -> GrupoFlota`: El grupo de `grupos` que tiene exactamente esas naves, o null.
- `sacar(naves: Array[MotorNave], grupos: Array[GrupoFlota], fijo: GrupoFlota = null)`: Saca las naves de los `grupos` y borra los que se quedan vacíos, menos `fijo`.

**`HuecosRoca`** · `nucleo/movimiento/huecos_roca.gd`

- `ajustar(lista: Array[Vector3], en: Vector3, rumbo_: float, naves: Array[MotorNave], mapa: MapaAbismo)`: Los puestos que caen en roca se corren al hueco libre más cercano, del lado del centro de la formación y sin pisar otro puesto.
- `linea_cabe(rutas: RutasMapa, a: Vector3, b: Vector3, h: float) -> bool`: ¿Queda en toda la recta de `a` a `b` agua libre hasta `h` metros a cada lado?

**`MotorNave`** · `nucleo/movimiento/motor_nave.gd`

- `montar(nave_: Node3D, casco: CascoDef) -> MotorNave`: Pone a una nave el motor de su casco.
- `de(n: Node) -> MotorNave`: El motor de una nave, o null si no lleva.
- `distancia_plana(a: Vector3, b: Vector3) -> float`: Distancia entre dos puntos vista desde arriba (sin la altura).
- `mas_cercana(naves: Array, p: Vector3, alcance := INF) -> Node3D`: De esas naves (Node3D), la más cercana a `p` vista desde arriba, o null si ninguna está a menos de `alcance`.
- `centro_de(lista: Array[MotorNave]) -> Vector3`: Centro de esas naves por sus posiciones.
- `mas_cercana_en_pantalla(lista: Array[MotorNave], camara: Camera3D, pos: Vector2, margen: float) -> MotorNave`: La nave de `lista` que se ve más cerca de `pos` (píxeles), o null si ninguna está a menos de `margen`.
- `rumbo_de(dir: Vector3) -> float`: rotation.y que hace mirar la proa (−Z) hacia `dir`.
- `dir_de(rumbo: float) -> Vector3`: Hacia dónde mira la proa con ese rumbo (rotation.y).
- `sentido_hacia(hacia: float, rumbo_ini: float, actual: float, rumbo_fin := NAN) -> float`: De proa (1) o de popa (-1): lo que pida menos giro para ir hacia el rumbo `hacia` y quedar mirando a `rumbo_fin` (NAN = como llegue).
- `planear_sentidos(ruta: PackedVector3Array, rumbo_ini: float, actual: float, rumbo_fin := NAN) -> PackedFloat32Array`: El sentido (1 de proa, -1 de popa) de cada tramo de `ruta`, por su punto de llegada (el 0 no se usa), con el menor giro en total desde `rumbo_ini` hasta `rumbo_fin` (NAN = como llegue).

**`OrdenesAtaque`** · `nucleo/movimiento/ordenes_ataque.gd`

- `alcance_de(lista: Array[MotorNave]) -> float`: Alcance al que todas llegan con su arma principal (la torreta de más alcance de cada una).

**`RutasMapa`** · `nucleo/movimiento/rutas_mapa.gd`

- `de(mapa_: MapaAbismo) -> RutasMapa`: Las rutas de un mapa (se calculan una vez y se rehacen si el mapa se regenera).
- `largo(ruta_: PackedVector3Array) -> float`: Largo total de una ruta (m).

## Sonar y visión

**`MarcasContacto`** · `nucleo/vision/marcas_contacto.gd`

- `aro_discontinuo(lienzo: CanvasItem, centro: Vector2, radio: float, c: Color, grosor := 1.5)`: Aro partido en cuatro trazos: un contacto oído a través de la roca.

**`Percepcion`** · `nucleo/vision/percepcion.gd`

- `suena(u: Node3D, recorrido := 0.0) -> bool`: ¿La capta el sonar pasivo? Se mueve sin ir en sigilo, ha disparado en el último barrido o carga la superarma.
- `se_delata(u: Node3D) -> bool`: Ha disparado en el último barrido (torretas, antiproximidad, torpedos o superarma) o la carga.
- `se_oye_mover(u: Node3D, recorrido := 0.0) -> bool`: `recorrido`: como en suena().
- `distancia_escucha(propias: Array[Vector3], pos: Vector3, alcance: float, oidos := PackedFloat32Array()) -> float`: Distancia de escucha desde la nave propia que mejor oye `pos`.
- `escucha(propias: Array[Vector3], pos: Vector3, alcance: float, oidos := PackedFloat32Array()) -> Array`: [distancia de escucha, posición de la nave propia que mejor oye `pos`].
- `oido_de(u: Node3D) -> float`: Cuánto más lejos oye esa nave por su sonar (1 = lo normal).
- `radio_vision(u: Node3D, perfil: PerfilDificultad) -> float`: Radio de visión de esa nave.
- `luces(arbol: SceneTree, perfil: PerfilDificultad) -> Array`: Lo que alumbran ahora las luces reveladoras, para cualquier bando: [posición, radio].
- `cascos_que_tapan(unidades: Array, bando: int) -> Array[ArmamentoNave]`: Naves con casco que tapan la vista a `bando`: las que no son suyas.
- `casco_tapa(arm: ArmamentoNave, a: Vector3, b: Vector3) -> bool`: ¿El casco corta en planta la línea a-b? No tapa a quien está dentro de él.

**`PingSonar`** · `nucleo/vision/ping_sonar.gd`

- `lanzar(nave: Node3D) -> PingSonar`: La nave hace ping.
- `puede(nave: Node3D) -> bool`
- `alcance_de(nave: Node3D) -> float`
- `ultimo_de(nave: Node3D) -> PingSonar`: El ping que esa nave lanzó hace menos de ESPERA segundos, o null.
- `espera_de(nave: Node3D) -> float`

**`SistemaVision`** · `nucleo/vision/sistema_vision.gd`

- `registrar(nodo: Node3D, bando: int, radio := -1.0, capa: int = RejillaEspacial.Capa.NAVE, tamano := 10.0)`: `capa` y `tamano` la apuntan en la rejilla de vecinos, para que los disparos la encuentren.
- `luz_reveladora(luz: Light3D) -> Light3D`: Una luz que abre la niebla mientras brilla (fogonazo, impacto, bengala...).
- `destello_revelador(pos: Vector3, alcance_luz: float, segundos := 0.3)`: Un destello abre la niebla con toda su fuerza durante al menos `segundos`, aunque su luz se apague antes.
- `destellos_vivos() -> Array`: Los destellos que aún alumbran; los caducados se tiran.
- `bando_de(n: Node) -> int`
- `tamano_punto_gema(medidas: Vector3, distancia: float) -> float`: Diámetro (m) del punto de luz de una gema que mide `medidas`, visto a `distancia` de la cámara: algo menor que la gema y nunca menos de unos píxeles, para que se lea desde la cámara estratégica.
- `bando_torpedo(n: Node) -> int`

## Naves

**`FabricaNaves`** · `nucleo/naves/fabrica_naves.gd`

- `crear(padre: Node, diseno: DisenoNave, bando: int, pos := Vector3.ZERO, rumbo := 0.0, nombre := "", afinacion: Afinacion = null) -> ArmamentoNave`: La nave, hija de `padre` y con la proa a `rumbo` (rotation.y).

**`FlotaJugador`** · `nucleo/naves/flota_jugador.gd`

- `fabrica(id: StringName) -> Array[DisenoNave]`: Diseños de serie de una facción, del más grande al más chico.
- `naves() -> Array[DisenoNave]`: Las naves del jugador en la facción elegida, del más grande al más chico.
- `equipar(disenos: Array[DisenoNave], de_fabrica := false) -> Array[DisenoNave]`: Cambia cada diseño de fábrica por el del jugador para esa clase, o lo deja con los módulos de serie con `de_fabrica`.
- `restaurar(d: DisenoNave)`: Devuelve una nave del jugador a sus módulos de serie y guarda.
- `guardar()`
- `faccion_de(casco: CascoDef) -> FaccionDef`: La facción que tiene ese casco entre sus naves de serie, o null.
- `cambia_el_canon(casco: CascoDef, id: String, m: ModuloDef) -> bool`: En los huecos de torreta se elige la munición, no el cañón: siempre es del tamaño y con los cañones del de serie.

**`HuecoNave`** · `nucleo/naves/hueco_nave.gd`

- `puede_ir_vacio(tipo_hueco: int) -> bool`: Los demás llevan siempre algo: sin ellos la nave no se mueve, no ve o no pelea.
- `de_casco(casco: CascoDef, caja: AABB) -> Array[HuecoNave]`: Los del casco, con sus anclajes agrupados como en la tabla de la biblia.

**`LucesNave`** · `nucleo/naves/luces_nave.gd`

- `fijar(raiz: Node, grupo: StringName, factor: float) -> int`: Pone el brillo de un grupo a `factor` veces su valor original (0 = apagado).
- `buscar(raiz: Node, grupo: StringName) -> Array[MeshInstance3D]`: Todas las mallas del grupo bajo `raiz`.

## Gemas

**`AplicadorGemas`** · `nucleo/gemas/aplicador_gemas.gd`

- `buscar_gemas(raiz: Node) -> Array[MeshInstance3D]`: Todas las MeshInstance3D marcadas como gema bajo `raiz`.
- `aplicar(gema: MeshInstance3D, afinacion: Afinacion, estado: EstadoGemaDef)`: Pone en `gema` el color de la afinación y los parámetros del estado.
- `aplicar_a_todas(raiz: Node, afinacion: Afinacion, estado: EstadoGemaDef)`

## Datos

**`AjustesBatalla`** · `nucleo/datos/ajustes_batalla.gd`

- `elegida() -> bool`: Si el jugador ya eligió rango, en esta partida o en otra anterior.
- `aplicar_volumen()`: Pone el volumen guardado en la salida de sonido.
- `guardar()`: Escribe en `ruta` la dificultad y el volumen.

**`AjustesEditor`** · `nucleo/datos/ajustes_editor.gd`

- `catalogo() -> Dictionary[String, Array]`: Los diseños que se pueden colocar: facción -> diseños, del más grande al más chico.
- `colocar(diseno: DisenoNave, bando: int, posicion: Vector3, rumbo: float) -> NaveColocada`
- `de_bando(bando: int) -> Array[NaveColocada]`
- `sitio_inicial(bando: int, i: int) -> Vector3`: Tres sitios libres por bando, el del medio para el Arca.
- `rumbo_inicial(bando: int) -> float`: Tus naves miran al este y las enemigas al oeste.

**`AjustesEscaramuza`** · `nucleo/datos/ajustes_escaramuza.gd`

- `total(cuenta: Array[int]) -> int`
- `cambiar(cuenta: Array[int], i: int, cuantas: int) -> bool`: Suma o quita naves de un tipo sin pasar del tope.
- `arca(faccion: StringName) -> DisenoNave`
- `escoltas(faccion: StringName, cuenta: Array[int]) -> Array[DisenoNave]`: Las escoltas de una flota, en orden de tamaño.
- `crear_mapa() -> MapaEscaramuza`

**`CascoDef`** · `nucleo/datos/casco_def.gd`

- `leer_anclajes_de_escena(raiz: Node) -> Array[Anclaje]`: Lee los anclajes de una escena importada (nodos del grupo "anclajes").
- `leer_zonas_de_escena(raiz: Node) -> Dictionary`: Cajas de las zonas de impacto (zona_ en Blender), en el espacio del modelo: nombre de zona -> Array de AABB (una zona puede tener varias cajas).
- `zona_de_punto(zonas: Dictionary, punto: Vector3, sin := "") -> String`: La zona que contiene el punto; si ninguna, la más cercana.
- `caja_de_mallas(raiz: Node, vale: Callable) -> AABB`: Caja (en el mundo) de las mallas de una nave que cumplen `vale`.

**`DisenoNave`** · `nucleo/datos/diseno_nave.gd`

- `potencia_de_modulo(asig: AsignacionModulo, estado: EstadoGemaDef) -> float`
- `ruido_de_modulo(asig: AsignacionModulo, estado: EstadoGemaDef) -> float`
- `luz_de_modulo(asig: AsignacionModulo, estado: EstadoGemaDef) -> float`

**`ExplosionDef`** · `nucleo/datos/explosion_def.gd`

- `preset(tipo: Detonacion, radio_base: float = -1.0) -> ExplosionDef`: Receta de partida para cada forma de detonar.

**`ProcesadorModelo`** · `nucleo/datos/procesador_modelo.gd`

- `procesar(raiz: Node) -> Dictionary`
- `textura_horneada(material: Material) -> Texture2D`: El mapa horneado llega del GLB como textura de oclusión del material.
- `nombre_de_zona(nombre_nodo: String) -> String`: "zona_babor_02" -> "babor": una zona puede tener varias cajas.

**`Tipos`** · `nucleo/datos/tipos.gd`

- `hueco_de_anclaje(tipo: TipoAnclaje) -> int`: Hueco al que pertenece un tipo de anclaje (-1 si no es un hueco de módulo).

## Mapas y ambiente

**`Formacion`** · `nucleo/ambiente/formacion.gd`

- `avisar_al_mapa(talla: Node)`: Pide al mapa del que cuelga `talla` que se regenere.
- `radios_organicos(s: int, radio: float, irregularidad: float, alargamiento: float = 1.0, giro: float = 0.0, n: int = 72) -> PackedFloat32Array`: Contorno orgánico: radios por ángulo con ruido fractal y forma de elipse.

**`FumarolaProvisional`** · `nucleo/ambiente/fumarola_provisional.gd`

- `crear(pos: Vector3, viva := true) -> Node3D`

**`GeneradorRelieve`** · `nucleo/ambiente/generador_relieve.gd`

- `rellenar_distancias(d: PackedFloat32Array, medida: Vector2i, paso: float) -> PackedFloat32Array`: Transformada de chaflán (8 vecinos) sobre una rejilla de `medida` puntos separados `paso` metros: `d` llega con 0 en los puntos de origen y un número enorme en los demás, y vuelve con la distancia de cada uno al origen más cercano.

**`MapaEscaramuza`** · `nucleo/ambiente/mapa_escaramuza.gd`

- `crear(semilla: int, simetria: MapaAbismo.Simetria, lado: float, tipo: int = -1) -> MapaEscaramuza`: `tipo` fuerza un valor de Centro; con -1 lo decide la semilla.
- `tipo_de(semilla: int) -> Centro`: El tipo de mapa que toca a una semilla, igual en todos los tamaños y simetrías.

**`PerfilAtmosfera`** · `nucleo/ambiente/perfil_atmosfera.gd`

- `mezclar(a: PerfilAtmosfera, b: PerfilAtmosfera, t: float) -> PerfilAtmosfera`: Mezcla dos perfiles.

**`PuenteTerrain3D`** · `nucleo/ambiente/puente_terrain3d.gd`

- `disponible() -> bool`
- `crear_terreno(nombre: String, directorio: String, espaciado: float) -> Node3D`: Crea un nodo Terrain3D listo para el Abismo, sin datos todavía.
- `configurar_material(t: Node3D)`: Texturas de roca y sedimento, mezcladas por pendiente (auto shader): las paredes salen de roca y el fondo de sedimento sin pintar nada.
- `volcar(mapa: MapaAbismo, t: Node3D)`: Vuelca el relieve de `mapa` en el Terrain3D `t`.
- `guardar(t: Node3D)`
- `altura(t: Node3D, punto: Vector3) -> float`: Altura de Terrain3D en un punto del mundo (NAN si no hay terreno ahí).
- `morder(t: Node3D, punto: Vector3, radio: float, profundidad: float, base: float, umbral: float) -> Dictionary`: Baja las alturas de Terrain3D en un cuenco de `radio` alrededor de `punto` (un disparo que muerde la pared).

## Interfaz

**`Capturas`** · `nucleo/interfaz/capturas.gd`

- `argumento(nombre: String) -> String`: Valor de `nombre=valor` en la línea de órdenes ("" si no está).
- `preparar(nodo: Node, carpeta: String)`: Crea la carpeta y pone la ventana de `nodo` a VENTANA.
- `foto(nodo: Node, carpeta: String, nombre: String, espera := 0.0)`: Guarda lo que se ve como `nombre`.png, tras esperar `espera` segundos.

**`HudBatalla`** · `nucleo/interfaz/hud_batalla.gd`

- `vida(arm: ArmamentoNave) -> float`: Casco que queda (0-1) según el daño recibido.

**`MandoCamara`** · `nucleo/interfaz/mando_camara.gd`

- `teclas(camara: Camera3D, delta: float, velocidad: float, con_a := true)`: W A S D o flechas, a `velocidad` metros por segundo.
- `entrada(e: InputEvent, camara: Camera3D, zoom := ZOOM, inclinacion := INCLINACION)`: Rueda = zoom, botón central = girar, izquierdo y derecho a la vez = mover.
- `ambos_botones(e: InputEvent) -> bool`: ¿Están pulsados a la vez el botón izquierdo y el derecho? Así se arrastra el mapa: quien lo use olvida entonces el clic que hubiera a medias.
- `ir_a(camara: Camera3D, punto: Vector3)`: Lleva la cámara a `punto` sin cambiar el zoom ni el giro.
- `encuadrar(camara: Camera3D, punto: Vector3, distancia: float, inclinacion: float)`: Pone la cámara mirando a `punto` desde `distancia` metros, con esa inclinación (grados) y sin giro.
- `doble_retroceso(e: InputEvent) -> bool`: ¿Es `e` la segunda pulsación seguida de Retroceso?

**`PiezasMenu`** · `nucleo/interfaz/piezas_menu.gd`

- `texto(t: String, tamano: int, color: Color) -> Label`
- `boton(texto_: String, accion: Callable, ancho := 0.0) -> Button`
- `marcar_foco(b: Button)`: Un borde en el botón con el foco: el tema no lo marca, y los menús se manejan también con teclado o mando.
- `opciones(valores: Dictionary, actual: Callable, elegir: Callable, refrescos: Array[Callable]) -> HBoxContainer`: Una fila de botones de los que solo hay uno pulsado.
- `dificultades(actual: Callable, elegir: Callable, refrescos: Array[Callable]) -> HBoxContainer`: La fila de opciones con los tres niveles de dificultad.
- `fondo() -> ColorRect`: El fondo casi negro de las pantallas sin escena detrás.
- `telon() -> ColorRect`: Pantalla negra con el rótulo de carga, oculta hasta que haga falta.
- `ir(telon_: ColorRect, escena: String)`: Cambia de escena.

## Sombreadores comunes

**`borde_suave.gdshaderinc`** · `nucleo/combate/borde_suave.gdshaderinc`

- `borde_suave(vec2 en_pantalla, mat4 inv_proyeccion, float z_vista, float metros)`

**`cara_a_camara.gdshaderinc`** · `nucleo/combate/cara_a_camara.gdshaderinc`

- `cara_a_camara(mat4 modelo, mat4 vista, mat4 inv_vista)`: MODELVIEW_MATRIX de un cuadro que mira siempre a la cámara y conserva su escala.
- `adelantar(mat4 modelo_vista, float metros)`: Acerca el cuadro `metros` hacia la cámara y lo encoge lo mismo: en pantalla mide igual, pero tapa el casco que atraviesa.

**`chorro_aliento.gdshaderinc`** · `nucleo/combate/chorro_aliento.gdshaderinc`

- `ancho_en(float d)`: Fracción del radio que queda a `d` metros de la boca.
- `en_chorro(vec3 v, float ensanche)`: Lleva un vértice del cilindro unidad a metros; `ensanche` agranda la malla.

**`ruido.gdshaderinc`** · `nucleo/ruido.gdshaderinc`

- `hash(vec3 p)`
- `ruido(vec3 x)`
- `fbm(vec3 p)`
