## Niebla de guerra de un jugador. Ver biblia/juego/sonar-y-vision.md y
## biblia/juego/dificultad.md. El perfil de dificultad decide el modelo:
##
##   Armchair  niebla clásica: cada nave ve en un radio y lo explorado
##             queda en el mapa, en penumbra.
##   Staff     línea de visión: las paredes y el relieve más altos que la
##             nave tapan la vista, y también los cascos que no son
##             aliados: detrás de una nave enemiga no se ve.
##   Línea     visión casi nula: cada nave solo ve lo que alumbran sus
##             luces; de las naves enemigas que no ves solo se distinguen
##             sus gemas, menos cuanto más lejos.
##
## En los tres, toda luz del grupo GRUPO_LUZ (fogonazos, impactos, rayos,
## bengalas) abre la niebla mientras brilla, para cualquier bando: disparar
## delata, y un impacto deja ver un momento lo que hay alrededor.
##
## Uso:
##   var vision := SistemaVision.new()
##   vision.perfil = load("res://datos/dificultad/couch_general.tres")
##   vision.mapa = $Mapa/Relieve          # opcional: tamaño y línea de visión
##   add_child(vision)
## Las naves con ArmamentoNave se registran solas (su bando es el del
## armamento). Cualquier otro nodo entra con SistemaVision.registrar(nodo, bando).
class_name SistemaVision
extends Node3D

const GRUPO_LUZ := &"luces_reveladoras"
const GRUPO_UNIDADES := &"unidades_vision"
const META_BANDO := &"abysmal_bando"
const META_RADIO := &"abysmal_radio_vision"
const SHADER := preload("res://nucleo/vision/niebla.gdshader")
## Ondas de ping que se dibujan a la vez (MAX_PINGS en niebla.gdshader).
const MAX_PINGS := 4
## Naves de las que sale la onda del barrido (MAX_NAVES en niebla.gdshader).
const MAX_ONDAS := 32
## Puntos de luz de las gemas de una nave que no ves (Línea): diámetro respecto a la
## gema, tope en metros (el Apagavelas), mínimo por metro de cámara, y brillo.
const PUNTO_GEMA := 0.85
const PUNTO_GEMA_MAX := 5.5
const PUNTO_GEMA_MIN := 0.0032
const BRILLO_PUNTO_GEMA := 2.8

## Una unidad enemiga entra o sale de la vista del jugador.
signal visibilidad_cambiada(unidad: Node3D, visible: bool)
## Un barrido de sonar acaba de salir de tus naves.
signal barrido
## Tus naves han oído el ping de una nave enemiga (ya tiene su marca).
signal ping_enemigo(unidad: Node3D)

## Un contacto de sonar: dónde se oyó algo y en qué barrido.
class Contacto:
	var unidad: Node3D
	var posicion: Vector3
	var barrido: int
	## Segundos desde que sale la onda hasta que vuelve su eco (segundo latido):
	## el doble de lo que la onda tarda en llegar a él.
	var retraso: float
	## Último avistamiento: la nave se veía y se acaba de perder de vista. No
	## viene de un eco, así que no lleva el aro del latido.
	var vista := false
	## Torpedo enemigo: se le oye siempre (hélice y motor), sale en el radar
	## como un triángulo que apunta en `direccion`.
	var torpedo := false
	var direccion := Vector3.FORWARD
	## La nave que mejor la oye tiene roca por medio: su marca sale con trazo
	## discontinuo. Nunca si la roca no amortigua (ReglasPartida.actual.roca_amortigua_sonar).
	var tras_roca := false
	## instance_id de la unidad (para agrupar sus contactos).
	var id := 0

@export var perfil: PerfilDificultad:
	set(v):
		perfil = v
		_reiniciar_memoria()
## Bando cuya vista se dibuja.
@export var bando_jugador: int = 0
## Relieve para la línea de visión. Si se da, la zona toma su tamaño.
@export var mapa: MapaAbismo
## Rectángulo del mundo (XZ) que cubre la niebla. Fuera de él, todo es oscuro.
@export var zona: Rect2 = Rect2(-2500, -2500, 5000, 5000)
@export_range(5.0, 100.0, 1.0, "suffix:m") var tamano_celda: float = 25.0
## Segundos entre cálculos de visión.
@export_range(0.02, 1.0, 0.01) var intervalo: float = 0.1
## Apagarla muestra todo (para comparar).
@export var activa: bool = true:
	set(v):
		activa = v
		if _quad:
			_quad.visible = v
## Luz de lectura sobre cada nave que se ve: no existe en el mundo (no abre la
## niebla ni delata), solo despega el casco oscuro del fondo. Regla de lo cool.
@export_range(0.0, 20.0, 0.1) var energia_luz_lectura: float = 6.0
@export var color_luz_lectura: Color = Color(0.62, 0.8, 0.9)
## Velocidad (por segundo) a la que algo aparece y desaparece de la vista.
@export var velocidad_aparecer: float = 6.0
@export var velocidad_desvanecer: float = 1.5
## Prueba (Línea): sin los círculos de lo que ves (ni realce, ni borde, ni
## oscurecer lo de fuera) y sin luz de lectura sobre las naves. La escena se ve
## tal cual la alumbran sus propias luces: gemas, motores, fogonazos,
## explosiones, bengalas. La lógica de quién ve a quién no cambia: una nave
## enemiga que no ves sigue oculta. Para quitar también la luz ambiente y la
## direccional, ver Atmosfera.solo_luz_natural.
@export var sin_circulos: bool = false

@export_group("Sonar")
## Segundos que tarda la onda en llegar al alcance de escucha (solo visual).
@export_range(0.2, 3.0, 0.05, "suffix:s") var duracion_onda: float = 0.95
## Color de la onda de los pings.
@export var color_ping_propio: Color = Color(0.3, 0.95, 0.85)
@export var color_ping_enemigo: Color = Color(1.0, 0.35, 0.2)

var _rejilla: RejillaNiebla
var _quad: MeshInstance3D
var _mat: ShaderMaterial
var _perfil_roca: PerfilRocaSonar
var _reloj := 0.0
var _listo := false
## nodo -> {geos: Array[GeometryInstance3D], gemas: Array, v: float, visible: bool, senal: Node3D}
var _enemigos := {}
## Contactos vivos, del más viejo al más nuevo.
var contactos: Array[Contacto] = []
## Naves enemigas cuya identidad ya se conoce (se conserva, biblia).
var identificadas := {}
var numero_barrido := 0
var _t_barrido := 0.0
## nodo -> posición en el barrido anterior (para saber si se mueve).
var _pos_previa := {}


## `capa` y `tamano` la apuntan en la rejilla de vecinos, para que los disparos la encuentren.
static func registrar(nodo: Node3D, bando: int, radio := -1.0, capa: int = RejillaEspacial.Capa.NAVE, tamano := 10.0) -> void:
	nodo.add_to_group(GRUPO_UNIDADES)
	if not RejillaEspacial.contiene(nodo):
		RejillaEspacial.entrar(nodo, capa, tamano)
	nodo.set_meta(META_BANDO, bando)
	if radio >= 0.0:
		nodo.set_meta(META_RADIO, radio)


## Una luz que abre la niebla mientras brilla (fogonazo, impacto, bengala...).
static func luz_reveladora(luz: Light3D) -> Light3D:
	luz.add_to_group(GRUPO_LUZ)
	if luz is OmniLight3D:
		GestorLuces.registrar(luz)
	return luz


## Destellos recientes: [posición, alcance de su luz, msec hasta el que cuentan].
## Un fogonazo corto (la antiproximidad dura 0,1 s) puede nacer y apagarse
## entre dos cálculos de visión; así abre la niebla al menos una vez.
static var _destellos: Array = []


## Un destello abre la niebla con toda su fuerza durante al menos `segundos`,
## aunque su luz se apague antes.
static func destello_revelador(pos: Vector3, alcance_luz: float, segundos := 0.3) -> void:
	var ahora := Time.get_ticks_msec()
	if _destellos.size() > 256:
		# Sin niebla en la escena nadie los consume: se tiran los caducados.
		_destellos = _destellos.filter(func(d): return d[2] >= ahora)
	_destellos.append([pos, alcance_luz, ahora + int(segundos * 1000.0)])


## Los destellos que aún alumbran; los caducados se tiran.
static func destellos_vivos() -> Array:
	var ahora := Time.get_ticks_msec()
	_destellos = _destellos.filter(func(d: Array) -> bool: return d[2] >= ahora)
	return _destellos


static func bando_de(n: Node) -> int:
	if n.has_meta(META_BANDO):
		return int(n.get_meta(META_BANDO))
	var arm := ArmamentoNave.de(n)
	return arm.bando if arm else -1


func _ready() -> void:
	add_to_group(PingSonar.GRUPO_OYENTES)
	EfectosArmas.bando_jugador = bando_jugador
	if perfil == null:
		perfil = PerfilDificultad.new()
	if mapa:
		zona = Rect2(mapa.global_position.x - mapa.tamano.x * 0.5, mapa.global_position.z - mapa.tamano.y * 0.5, mapa.tamano.x, mapa.tamano.y)
	_rejilla = RejillaNiebla.new(zona, tamano_celda, mapa)
	if mapa:
		# Un mordisco en la roca puede abrir la línea de visión.
		mapa.relieve_mordido.connect(_rejilla.releer_zona)
	_crear_capa()
	_listo = true
	_calcular(0.0)


func _reiniciar_memoria() -> void:
	if _rejilla:
		_rejilla.olvidar_explorado()


## Como al empezar: sin contactos ni nada explorado. Para recolocar las naves sin que
## se sepa dónde han quedado las enemigas.
func olvidar_todo() -> void:
	for u in _enemigos.keys():
		_olvidar(u)
	contactos.clear()
	identificadas.clear()
	_pos_previa.clear()
	_rejilla.apagar()
	_destellos = _destellos.filter(func(d: Array) -> bool: return not zona.has_point(Vector2(d[0].x, d[0].z)))
	_reiniciar_memoria()


# --- Consultas ----------------------------------------------------------------

## 0..1: cuánto ve el jugador ahora en ese punto.
func visibilidad_en(p: Vector3) -> float:
	return _rejilla.visible_en(p)


func explorado_en(p: Vector3) -> bool:
	return _rejilla.explorado_en(p)


## 0..1: cuánto se ve una unidad enemiga (1 = del todo).
func visibilidad_de(unidad: Node3D) -> float:
	if not activa:
		return 1.0
	return _enemigos[unidad].v if _enemigos.has(unidad) else 0.0


func textura() -> Texture2D:
	return _rejilla.textura


# --- Cada fotograma -------------------------------------------------------------

func _process(delta: float) -> void:
	if not _listo:
		return
	_reloj += delta
	if _reloj >= intervalo and activa:
		_calcular(_reloj)
		_reloj = 0.0
	_actualizar_enemigos(delta)
	_olvidar_torpedos_acabados()
	_sonar(delta)
	_actualizar_capa(delta)


func _calcular(dt: float) -> void:
	_rejilla.empezar()
	var linea := perfil.vision == Tipos.Vision.LINEA_DE_VISION and _rejilla.tiene_alturas()
	var unidades := _unidades()
	var cascos: Array[ArmamentoNave] = []
	if linea:
		cascos = Percepcion.cascos_que_tapan(unidades, bando_jugador)
	for u: Node3D in unidades:
		if bando_de(u) != bando_jugador:
			continue
		var r := Percepcion.radio_vision(u, perfil)
		var arm := ArmamentoNave.de(u)
		if arm:
			# Nunca menos que la propia nave: el Crisol no se corta a sí mismo.
			r = maxf(r, arm.caja.size.length() * 0.6 + tamano_celda)
		var centro := arm.centro_global() if arm else u.global_position
		if linea:
			_rejilla.estampar(_rejilla.huella_linea(u, centro, r), _rejilla.sombra_cascos(centro, r, cascos))
		else:
			_rejilla.sellar_disco(centro, r, 1.0)
	for l: Array in Percepcion.luces(get_tree(), perfil):
		_rejilla.sellar_disco(l[0], l[1], 1.0)
	# Aparece rápido y se desvanece despacio.
	_rejilla.mezclar(velocidad_aparecer * dt, velocidad_desvanecer * dt, perfil.recordar_explorado)


func _unidades() -> Array:
	var lista := get_tree().get_nodes_in_group(GRUPO_UNIDADES)
	for n in get_tree().get_nodes_in_group(ArmamentoNave.GRUPO):
		if not n in lista:
			lista.append(n)
	return _de_este_mundo(lista)


## Cada pantallita con mundo 3D propio lleva su niebla: lo de las demás no cuenta.
func _de_este_mundo(nodos: Array) -> Array:
	var mundo := get_world_3d()
	return nodos.filter(func(n: Node3D) -> bool: return n.get_world_3d() == mundo)


# --- Naves enemigas -----------------------------------------------------------------

func _actualizar_enemigos(delta: float) -> void:
	var propias: Array[Vector3] = []
	var vivas := {}
	for u: Node3D in _unidades():
		var b := bando_de(u)
		if b == bando_jugador:
			propias.append(u.global_position)
		elif b >= 0:
			vivas[u] = true
	for u in _enemigos.keys():
		if not is_instance_valid(u) or not vivas.has(u):
			_olvidar(u)
	for u: Node3D in vivas:
		if not _enemigos.has(u):
			_conocer(u)
		var e: Dictionary = _enemigos[u]
		var objetivo := 1.0 if not activa else _muestra(u)
		var v: float = e.v
		v = move_toward(v, objetivo, delta * (velocidad_aparecer if objetivo > v else velocidad_desvanecer))
		if not is_equal_approx(v, e.v) or e.get("primera", true):
			e.primera = false
			e.v = v
			_aplicar_fundido(e, v)
			var vis := v > 0.5
			if vis:
				identificadas[u] = true
			if vis != e.visible:
				e.visible = vis
				visibilidad_cambiada.emit(u, vis)
				if not vis and activa:
					_avistamiento(u)
		_senal_luz(u, e, propias)
	for u: Node3D in _unidades():
		var b := bando_de(u)
		if b == bando_jugador:
			_luz_lectura(u, 1.0)
		elif _enemigos.has(u):
			_luz_lectura(u, _enemigos[u].v)
	# Torpedos enemigos: no llevan luz, solo se ven donde ya se ve.
	for t in _de_este_mundo(get_tree().get_nodes_in_group(Torpedo.GRUPO)):
		if t.bando != bando_jugador:
			t.visible = torpedo_a_la_vista(t)


## La mejor visibilidad entre el centro y las puntas del casco: un fogonazo en
## una torreta basta para ver la nave.
func _muestra(u: Node3D) -> float:
	var arm := ArmamentoNave.de(u)
	if arm == null:
		return visibilidad_en(u.global_position)
	var caja := arm.caja
	var c := caja.get_center()
	var m := visibilidad_en(u.global_transform * c)
	for p in [Vector3(caja.position.x, c.y, c.z), Vector3(caja.end.x, c.y, c.z), Vector3(c.x, c.y, caja.position.z), Vector3(c.x, c.y, caja.end.z)]:
		m = maxf(m, visibilidad_en(u.global_transform * p))
	return m


func _conocer(u: Node3D) -> void:
	var geos: Array[GeometryInstance3D] = []
	_recoger_geometria(u, geos)
	_enemigos[u] = {"geos": geos, "gemas": AplicadorGemas.buscar_gemas(u), "v": 0.0, "visible": false, "senal": null, "primera": true}


## Sin tipo: puede llegar una nave ya borrada.
func _olvidar(u) -> void:
	var e: Dictionary = _enemigos[u]
	if is_instance_valid(e.senal):
		e.senal.queue_free()
	_enemigos.erase(u)
	if is_instance_valid(u) and not ArmamentoNave.viva(u):
		# Hundida: el pecio es parte del fondo, ya no lo tapa la niebla, y deja
		# de salir en el sonar.
		_aplicar_fundido(e, 1.0)
		identificadas.erase(u)
		for i in range(contactos.size() - 1, -1, -1):
			if contactos[i].unidad == u:
				contactos.remove_at(i)


func _recoger_geometria(n: Node, lista: Array[GeometryInstance3D]) -> void:
	# Las cajas de impacto (zona_) están ocultas y deben seguir así.
	if n is GeometryInstance3D and not n is CPUParticles3D and not n is GPUParticles3D \
			and not n.has_meta(Tipos.META_ZONA) and not n.is_in_group(&"zonas"):
		lista.append(n)
	for h in n.get_children():
		_recoger_geometria(h, lista)


## Funde el casco: transparente a medias mientras aparece, oculto si no se ve.
## Solo se ocultan las mallas: las luces de la nave siguen alumbrando (la carga
## del Aliento se ve venir aunque la nave esté en la niebla).
func _aplicar_fundido(e: Dictionary, v: float) -> void:
	for g in e.geos:
		if not is_instance_valid(g):
			continue
		g.visible = v > 0.01
		g.transparency = 0.0 if v >= 0.99 else 1.0 - v


## Línea: de la nave que no ves solo se distinguen sus gemas, como puntos de
## luz que se apagan con la distancia a tus naves.
func _senal_luz(u: Node3D, e: Dictionary, propias: Array[Vector3]) -> void:
	var alcance := perfil.alcance_luz_propia if activa else 0.0
	var fuerza := 0.0
	var arm := ArmamentoNave.de(u)
	if alcance > 0.0 and not propias.is_empty() and not e.gemas.is_empty():
		var d := INF
		for p in propias:
			d = minf(d, p.distance_to(u.global_position))
		var k := clampf(1.0 - d / alcance, 0.0, 1.0)
		fuerza = k * k * (1.0 - e.v)
		if arm and arm.sin_energia():
			fuerza = 0.0
	if fuerza <= 0.01:
		if is_instance_valid(e.senal):
			e.senal.visible = false
		return
	if not is_instance_valid(e.senal):
		e.senal = _crear_senal(e.gemas.size(), arm.afinacion.color_emision if arm and arm.afinacion else Color(1.0, 0.4, 0.2))
	e.senal.visible = true
	var cam := get_viewport().get_camera_3d()
	var i := 0
	for g in e.gemas:
		var punto: MeshInstance3D = e.senal.get_child(i)
		i += 1
		if not is_instance_valid(g):
			punto.visible = false
			continue
		var pos: Vector3 = g.global_transform * g.get_aabb().get_center()
		var tam := tamano_punto_gema(g.get_aabb().size, cam.global_position.distance_to(pos) if cam else 0.0)
		punto.global_position = pos
		punto.scale = Vector3.ONE * tam
		punto.transparency = 1.0 - fuerza


## Diámetro (m) del punto de luz de una gema que mide `medidas`, visto a `distancia`
## de la cámara: algo menor que la gema y nunca menos de unos píxeles, para que se
## lea desde la cámara estratégica. Se toma el lado medio y no la diagonal: una
## pieza larga y fina (las lentes del Apagavelas) no es una bola de su largo.
static func tamano_punto_gema(medidas: Vector3, distancia: float) -> float:
	var lado := pow(medidas.x * medidas.y * medidas.z, 1.0 / 3.0)
	return maxf(minf(lado * PUNTO_GEMA, PUNTO_GEMA_MAX), distancia * PUNTO_GEMA_MIN)


func _crear_senal(n: int, color: Color) -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "SenalLuz"
	raiz.top_level = true
	var esfera := SphereMesh.new()
	esfera.radius = 0.5
	esfera.height = 1.0
	esfera.radial_segments = 16
	esfera.rings = 8
	var mat := EfectosArmas.material_aditivo(color, BRILLO_PUNTO_GEMA)
	for i in n:
		var m := MeshInstance3D.new()
		m.mesh = esfera
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(m)
	add_child(raiz)
	return raiz


# --- Capa en pantalla ----------------------------------------------------------------

func _crear_capa() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_perfil_roca = PerfilRocaSonar.new(MAX_ONDAS, Percepcion.ALCANCE_ESCUCHA)
	_mat.set_shader_parameter("perfil_roca", _perfil_roca.textura)
	# Antes que cualquier otro transparente: los efectos de luz quedan encima.
	_mat.render_priority = Material.RENDER_PRIORITY_MIN
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	_quad = MeshInstance3D.new()
	_quad.name = "CapaNiebla"
	_quad.mesh = q
	_quad.material_override = _mat
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.extra_cull_margin = 16384.0
	_quad.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	_quad.visible = activa
	add_child(_quad)


func _actualizar_capa(delta: float) -> void:
	_mat.set_shader_parameter("vision", _rejilla.textura)
	_mat.set_shader_parameter("zona", Vector4(zona.position.x, zona.position.y, zona.size.x, zona.size.y))
	_mat.set_shader_parameter("penumbra_explorado", perfil.penumbra_explorado if perfil.recordar_explorado else perfil.penumbra_sin_explorar)
	_mat.set_shader_parameter("penumbra_sin_explorar", perfil.penumbra_sin_explorar)
	_mat.set_shader_parameter("realce", perfil.realce_lectura)
	_mat.set_shader_parameter("sin_circulos", sin_circulos)
	# La onda del barrido sale de todas tus naves a la vez.
	var naves := PackedVector4Array()
	var oyentes: Array[Node3D] = []
	for u: Node3D in _unidades():
		if bando_de(u) == bando_jugador and naves.size() < MAX_ONDAS:
			oyentes.append(u)
			naves.append(Vector4(u.global_position.x, u.global_position.z, 0.0, 1.0))
	var cantidad := naves.size()
	naves.resize(MAX_ONDAS)
	_mat.set_shader_parameter("naves", naves)
	_mat.set_shader_parameter("cantidad_naves", cantidad)
	_mat.set_shader_parameter("freno_roca", RocaBatalla.atenuacion_sonar if ReglasPartida.actual.roca_amortigua_sonar else 1.0)
	if ReglasPartida.actual.roca_amortigua_sonar and activa and cantidad > 0:
		_perfil_roca.actualizar(oyentes, delta / Percepcion.PERIODO_BARRIDO, _t_barrido == 0.0)
	var t := _t_barrido / duracion_onda
	_mat.set_shader_parameter("radio_pulso", t * Percepcion.ALCANCE_ESCUCHA if t < 1.0 else -1.0)
	_mat.set_shader_parameter("alcance_pulso", Percepcion.ALCANCE_ESCUCHA)
	_ondas_ping()


## Las ondas de los pings en pantalla: las propias y las enemigas que se oyen.
func _ondas_ping() -> void:
	var ondas := PackedVector4Array()
	var colores := PackedVector4Array()
	for p in pings_audibles():
		if ondas.size() == MAX_PINGS:
			break
		var c := color_ping_propio if p.bando == bando_jugador else color_ping_enemigo
		ondas.append(Vector4(p.origen.x, p.origen.z, p.radio, p.alcance))
		colores.append(Vector4(c.r, c.g, c.b, fin_de_onda(p)))
	var cantidad := ondas.size()
	_mat.set_shader_parameter("cantidad_pings", cantidad)
	if cantidad > 0:
		ondas.resize(MAX_PINGS)
		colores.resize(MAX_PINGS)
		_mat.set_shader_parameter("pings", ondas)
		_mat.set_shader_parameter("colores_ping", colores)


# --- Sonar activo ------------------------------------------------------------------

## Pings cuya onda aún viaja y el jugador percibe: los de sus naves y los
## enemigos desde que alguna los oye.
func pings_audibles() -> Array[PingSonar]:
	var lista: Array[PingSonar] = []
	for p: PingSonar in get_tree().get_nodes_in_group(PingSonar.GRUPO):
		if p.radio < fin_de_onda(p) and (p.bando == bando_jugador or p.oido_por.has(bando_jugador)):
			lista.append(p)
	return lista


## Hasta dónde se dibuja la onda: hasta donde se oye o, si en esta dificultad
## tu ping no delata, hasta donde revela.
func fin_de_onda(p: PingSonar) -> float:
	return p.alcance if p.bando == bando_jugador and not perfil.ping_delata else PingSonar.ALCANCE_OIDO


## Esa nave propia hizo ping hace poco y en esta dificultad eso la delata.
func delatada_por_ping(u: Node3D) -> bool:
	return perfil.ping_delata and PingSonar.ultimo_de(u) != null


## La onda de un ping propio toca a `u`: queda marcada e identificada cuando
## vuelve el eco, y se sigue como cualquier contacto.
func ping_revela(ping: PingSonar, u: Node3D) -> void:
	if ping.bando != bando_jugador:
		return
	var d := MotorNave.distancia_plana(ping.origen, u.global_position)
	_nuevo_contacto(u, _t_barrido + d / PingSonar.VELOCIDAD)
	identificadas[u] = true


## Tus naves oyen un ping enemigo: se sabe dónde se lanzó, no quién es.
func ping_oido(ping: PingSonar, quien: int) -> void:
	if quien != bando_jugador:
		return
	_nuevo_contacto(ping.emisor, _t_barrido).posicion = ping.origen
	if not perfil.identificacion_progresiva:
		identificadas[ping.emisor] = true
	ping_enemigo.emit(ping.emisor)


# --- Sonar ---------------------------------------------------------------------------

func _sonar(delta: float) -> void:
	_t_barrido += delta
	if _t_barrido < Percepcion.PERIODO_BARRIDO and numero_barrido > 0:
		return
	_t_barrido = 0.0
	numero_barrido += 1
	var propias: Array[Vector3] = []
	var oidos := PackedFloat32Array()
	for u: Node3D in _unidades():
		if bando_de(u) == bando_jugador:
			propias.append(u.global_position)
			oidos.append(Percepcion.oido_de(u))
	for u: Node3D in _enemigos:
		if not is_instance_valid(u):
			continue
		var previa: Vector3 = _pos_previa.get(u, u.global_position)
		_pos_previa[u] = u.global_position
		if not Percepcion.suena(u, previa.distance_to(u.global_position)):
			continue
		var oye := Percepcion.escucha(propias, u.global_position, Percepcion.ALCANCE_ESCUCHA, oidos)
		if oye[0] <= Percepcion.ALCANCE_ESCUCHA:
			# Ida y vuelta: el eco tarda en volver lo mismo que la onda en llegar.
			var c := _nuevo_contacto(u, 2.0 * oye[0] / Percepcion.ALCANCE_ESCUCHA * duracion_onda)
			c.tras_roca = ReglasPartida.actual.roca_amortigua_sonar and RocaBatalla.tapa_sonar(oye[1], u.global_position)
			if not perfil.identificacion_progresiva:
				identificadas[u] = true
	# Torpedos enemigos: siempre hacen ruido, así que pitan en cada barrido
	# mientras alguna nave propia esté a distancia de escucha.
	for t in _de_este_mundo(get_tree().get_nodes_in_group(Torpedo.GRUPO)):
		var nt := t as Node3D
		if nt == null or not is_instance_valid(nt) or bando_torpedo(nt) == bando_jugador:
			continue
		var dt := Percepcion.distancia_escucha(propias, nt.global_position, Percepcion.ALCANCE_ESCUCHA, oidos)
		if dt <= Percepcion.ALCANCE_ESCUCHA:
			var c := _nuevo_contacto(nt, 2.0 * dt / Percepcion.ALCANCE_ESCUCHA * duracion_onda)
			c.torpedo = true
			c.direccion = nt.get("direccion") if nt.get("direccion") != null else Vector3.FORWARD
	while not contactos.is_empty() and numero_barrido - contactos[0].barrido >= Percepcion.BARRIDOS_POR_PUNTO:
		contactos.pop_front()
	_olvidar_identidades_perdidas()
	barrido.emit()


## La identidad se conserva mientras se sigue el rastro. Se pierde con él: la
## nave no se ve y no queda ningún contacto suyo (salió de la zona de escucha o
## se quedó quieta y en silencio 5 barridos). Si vuelve, es un contacto nuevo.
func _olvidar_identidades_perdidas() -> void:
	var seguidas := {}
	for c in contactos:
		seguidas[c.id] = true
	for u in identificadas.keys():
		if not is_instance_valid(u):
			identificadas.erase(u)
		elif visibilidad_de(u) < 0.5 and not seguidas.has(u.get_instance_id()):
			identificadas.erase(u)


## La nave se acaba de perder de vista: su recuadro se queda donde se la vio
## por última vez (como un contacto recién llegado) hasta que el sonar la
## vuelva a oír o se pierda el contacto.
func _avistamiento(u: Node3D) -> void:
	_nuevo_contacto(u, _t_barrido).vista = true


## Apunta un contacto de `u` donde está ahora. `retraso`: segundos del barrido en
## los que aparece.
func _nuevo_contacto(u: Node3D, retraso: float) -> Contacto:
	var c := Contacto.new()
	c.unidad = u
	c.id = u.get_instance_id()
	c.posicion = u.global_position
	c.barrido = numero_barrido
	c.retraso = retraso
	contactos.append(c)
	return c


## Latido en dos tiempos: 1, sale la onda; 2, el punto aparece cuando vuelve
## el eco (ida y vuelta: el doble de lo que tardó la onda en tocarlo). Segundos desde que apareció (negativo: la onda aún no llega).
func desde_llegada(c: Contacto) -> float:
	return (numero_barrido - c.barrido) * Percepcion.PERIODO_BARRIDO + _t_barrido - c.retraso


## 0..1: cuánto queda de un contacto (1 = recién aparecido, 0 = aún no o ya no).
func frescura(c: Contacto) -> float:
	var t := desde_llegada(c)
	if t < 0.0:
		return 0.0
	return clampf(1.0 - t / (Percepcion.PERIODO_BARRIDO * Percepcion.BARRIDOS_POR_PUNTO), 0.0, 1.0)


## 1 mientras se la sigue oyendo; baja un escalón en cada barrido (cada bip)
## que pasa sin oírla ni verla, hasta 0 cuando se pierde el contacto. El
## escalón se funde en un instante al salir la onda.
func presencia(u: Node3D) -> float:
	return presencia_id(u.get_instance_id())


## Igual que presencia(), por instance_id.
func presencia_id(id: int) -> float:
	var ultimo := -1
	for c in contactos:
		if c.id == id:
			ultimo = maxi(ultimo, c.barrido)
	if ultimo < 0:
		return 0.0
	var sin_oir := numero_barrido - ultimo
	var ahora := 1.0 - float(sin_oir) / Percepcion.BARRIDOS_POR_PUNTO
	var antes := 1.0 - float(maxi(sin_oir - 1, 0)) / Percepcion.BARRIDOS_POR_PUNTO
	return clampf(lerpf(antes, ahora, clampf(_t_barrido / 0.3, 0.0, 1.0)), 0.0, 1.0)


## El último contacto de cada nave, solo de las que no se ven ahora. Dura
## hasta que se pierde: 5 barridos sin volver a oírla ni verla.
func contactos_actuales() -> Array[Contacto]:
	var ultimo := {}
	for c in contactos:
		if not is_instance_valid(c.unidad) or frescura(c) <= 0.0:
			continue
		# El más reciente en llegar (un avistamiento puede llegar antes que el
		# eco del mismo barrido).
		var previo: Contacto = ultimo.get(c.id)
		if previo == null or desde_llegada(c) <= desde_llegada(previo):
			ultimo[c.id] = c
	var lista: Array[Contacto] = []
	for id in ultimo:
		var c: Contacto = ultimo[id]
		if c.torpedo:
			# El torpedo a la vista se dibuja en su sitio, no en el último eco.
			if not torpedo_a_la_vista(c.unidad):
				lista.append(c)
		elif visibilidad_de(c.unidad) < 0.5:
			lista.append(c)
	return lista


## El torpedo que estalla (o se queda sin combustible) desaparece del radar
## del todo: su triángulo y los puntos de su rastro.
func _olvidar_torpedos_acabados() -> void:
	for i in range(contactos.size() - 1, -1, -1):
		var c := contactos[i]
		if c.torpedo and (not is_instance_valid(c.unidad) or not c.unidad.is_in_group(Torpedo.GRUPO)):
			contactos.remove_at(i)


## Un torpedo enemigo que está donde ya se ve (lo alumbra algo).
func torpedo_a_la_vista(t) -> bool:  # sin tipo: puede llegar ya liberado
	return is_instance_valid(t) and t.is_inside_tree() and (not activa or visibilidad_en(t.global_position) > 0.3)


## Torpedos que se dibujan en su posición real: los propios siempre, y los
## enemigos mientras se ven (o sin niebla). Si no se ven, pitan en el sonar
## como las naves (ver _sonar y contactos_actuales).
func torpedo_en_radar(t: Node3D) -> bool:
	return bando_torpedo(t) == bando_jugador or torpedo_a_la_vista(t)


static func bando_torpedo(n: Node) -> int:
	var b = n.get("bando")
	return int(b) if b != null else bando_de(n)


# --- Luz de lectura ----------------------------------------------------------------------

const META_LUZ_LECTURA := &"abysmal_luz_lectura"


func _luz_lectura(u: Node3D, fuerza: float) -> void:
	var arm := ArmamentoNave.de(u)
	if arm == null:
		return
	var luz: OmniLight3D = u.get_meta(META_LUZ_LECTURA) if u.has_meta(META_LUZ_LECTURA) else null
	if luz == null or not is_instance_valid(luz):
		luz = OmniLight3D.new()
		luz.name = "LuzLectura"
		luz.shadow_enabled = false
		luz.light_specular = 1.0
		luz.omni_attenuation = 0.6
		u.add_child(luz)
		u.set_meta(META_LUZ_LECTURA, luz)
	var caja := arm.caja
	luz.position = caja.get_center() + Vector3(0.0, caja.size.y * 1.5 + caja.size.length() * 0.15, 0.0)
	luz.omni_range = caja.size.length() * 0.9 + 15.0
	luz.light_color = color_luz_lectura
	var e := 0.0 if sin_circulos else energia_luz_lectura * perfil.luz_lectura_naves * fuerza
	luz.light_energy = e
	luz.visible = e > 0.01
