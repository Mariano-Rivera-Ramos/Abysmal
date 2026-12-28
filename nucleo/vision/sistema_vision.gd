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
## Sectores (de 1,5 grados) en los que se reparte la sombra de los cascos.
const SECTORES := 240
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
## Metros que una pared debe sobresalir por encima de la nave para tapar.
@export_range(0.0, 200.0, 1.0, "suffix:m") var margen_relieve: float = 15.0
## Radio mínimo que abre cualquier luz reveladora (un fogonazo delata al que dispara).
@export_range(0.0, 200.0, 1.0, "suffix:m") var radio_minimo_luz: float = 50.0
## Huellas de línea de visión que se recalculan por cálculo como mucho; las
## demás naves usan la anterior un momento. Reparte el coste y evita tirones.
@export_range(1, 32, 1) var max_recalculos_linea: int = 2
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
## Segundos entre barridos (biblia: 2 s).
@export_range(0.5, 10.0, 0.1, "suffix:s") var periodo_barrido: float = 2.0
## Escucha pasiva (biblia: ~1.500 m).
@export_range(100.0, 5000.0, 10.0, "suffix:m") var alcance_escucha: float = 1500.0
## Barridos que dura un punto antes de desaparecer (biblia: 5).
@export_range(1, 20, 1) var barridos_por_punto: int = 5
## Segundos que tarda la onda en llegar al alcance de escucha (solo visual).
@export_range(0.2, 3.0, 0.05, "suffix:s") var duracion_onda: float = 0.95
## Metros por segundo a partir de los que una nave hace ruido al moverse.
@export var velocidad_ruidosa: float = 1.0
## Color de la onda de los pings.
@export var color_ping_propio: Color = Color(0.3, 0.95, 0.85)
@export var color_ping_enemigo: Color = Color(1.0, 0.35, 0.2)

var ancho := 0
var alto := 0

var _objetivo := PackedFloat32Array()
## Celdas con algo que hacer este cálculo: las selladas ahora y las que aún se ven.
var _tocadas := PackedInt32Array()
var _activas := PackedInt32Array()
var _marca := PackedByteArray()
## nave -> [clave, celdas, valores, sectores, distancias]: huella de línea de visión ya calculada.
var _huellas := {}
var _recalculos := 0
var _visible := PackedFloat32Array()
var _explorado := PackedByteArray()
var _alturas := PackedFloat32Array()
var _datos := PackedByteArray()
var _img: Image
var _tex: ImageTexture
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
## nodo -> segundos de ruido que le quedan (disparos y luces cerca).
var _ruido := {}


## `capa` y `tamano` la apuntan en la rejilla de vecinos (así hace ruido al
## disparar cerca de ella y los disparos la encuentran).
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
	ancho = maxi(int(ceil(zona.size.x / tamano_celda)), 1)
	alto = maxi(int(ceil(zona.size.y / tamano_celda)), 1)
	var n := ancho * alto
	_objetivo.resize(n)
	_objetivo.fill(0.0)
	_marca.resize(n)
	_marca.fill(0)
	_visible.resize(n)
	_visible.fill(0.0)
	_explorado.resize(n)
	_explorado.fill(0)
	_datos.resize(n * 2)
	_datos.fill(0)
	_img = Image.create_from_data(ancho, alto, false, Image.FORMAT_RG8, _datos)
	_tex = ImageTexture.create_from_image(_img)
	_leer_alturas()
	if mapa and not mapa.relieve_mordido.is_connected(_releer_zona):
		# Un mordisco en la roca puede abrir la línea de visión.
		mapa.relieve_mordido.connect(_releer_zona)
	_crear_capa()
	_listo = true
	_calcular(0.0)


func _reiniciar_memoria() -> void:
	if _explorado.size() > 0:
		_explorado.fill(0)
		for i in _explorado.size():
			_datos[i * 2 + 1] = 0


## Como al empezar: sin contactos ni nada explorado. Para recolocar las naves sin que
## se sepa dónde han quedado las enemigas.
func olvidar_todo() -> void:
	for u in _enemigos.keys():
		_olvidar(u)
	contactos.clear()
	identificadas.clear()
	_pos_previa.clear()
	_ruido.clear()
	_huellas.clear()
	# Sin esto, lo que se veía hace un momento se desvanece y vuelve a contar como explorado.
	for i in _activas:
		_visible[i] = 0.0
		_datos[i * 2] = 0
	_activas.clear()
	_destellos = _destellos.filter(func(d: Array) -> bool: return not zona.has_point(Vector2(d[0].x, d[0].z)))
	_reiniciar_memoria()


# --- Consultas ----------------------------------------------------------------

## 0..1: cuánto ve el jugador ahora en ese punto.
func visibilidad_en(p: Vector3) -> float:
	var i := _celda(p)
	return _visible[i] if i >= 0 else 0.0


func explorado_en(p: Vector3) -> bool:
	var i := _celda(p)
	return i >= 0 and _explorado[i] > 127


## 0..1: cuánto se ve una unidad enemiga (1 = del todo).
func visibilidad_de(unidad: Node3D) -> float:
	if not activa:
		return 1.0
	return _enemigos[unidad].v if _enemigos.has(unidad) else 0.0


func textura() -> Texture2D:
	return _tex


func _celda(p: Vector3) -> int:
	var x := int((p.x - zona.position.x) / tamano_celda)
	var y := int((p.z - zona.position.y) / tamano_celda)
	if x < 0 or y < 0 or x >= ancho or y >= alto:
		return -1
	return y * ancho + x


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
	_recalculos = 0
	var linea := perfil.vision == Tipos.Vision.LINEA_DE_VISION and not _alturas.is_empty()
	var unidades := _unidades()
	var cascos: Array[ArmamentoNave] = []
	if linea:
		cascos = cascos_que_tapan(unidades, bando_jugador)
	for u: Node3D in unidades:
		if bando_de(u) != bando_jugador:
			continue
		var r := float(u.get_meta(META_RADIO)) if u.has_meta(META_RADIO) else perfil.radio_vision
		var arm := ArmamentoNave.de(u)
		if perfil.vision == Tipos.Vision.CASI_NULA and arm and arm.sin_energia():
			r *= 0.3  # sin energía, sus luces se apagan
		if arm:
			# Nunca menos que la propia nave: el Crisol no se corta a sí mismo.
			r = maxf(r, arm.caja.size.length() * 0.6 + tamano_celda)
		var centro := arm.centro_global() if arm else u.global_position
		if linea:
			_estampar(_huella_linea(u, centro, r), _sombra_cascos(centro, r, cascos))
		else:
			_sellar_disco(centro, r, 1.0)
	for l in get_tree().get_nodes_in_group(GRUPO_LUZ):
		var luz := l as OmniLight3D
		if luz == null or not luz.is_visible_in_tree() or luz.light_energy <= 0.01:
			continue
		var fuerza := clampf(luz.light_energy / 2.0, 0.0, 1.0)
		_ruido_cerca(luz.global_position)
		# Ni el fogonazo más pequeño pasa sin verse: disparar delata.
		var r := maxf(luz.omni_range * perfil.revelado_por_luz, radio_minimo_luz) * sqrt(fuerza)
		_sellar_disco(luz.global_position, r, 1.0)
	var ahora := Time.get_ticks_msec()
	var vivos: Array = []
	for d in _destellos:
		if d[2] < ahora:
			continue
		vivos.append(d)
		_ruido_cerca(d[0])
		_sellar_disco(d[0], maxf(float(d[1]) * perfil.revelado_por_luz, radio_minimo_luz), 1.0)
	_destellos = vivos
	# Mezcla con lo anterior: aparece rápido y se desvanece despacio.
	var sube := velocidad_aparecer * dt
	var baja := velocidad_desvanecer * dt
	var recordar := perfil.recordar_explorado
	# Solo se recorren las celdas selladas ahora y las que se veían: el resto
	# del mapa sigue a cero y no cuesta nada.
	var nuevas := PackedInt32Array()
	for lista in [_tocadas, _activas]:
		for i in lista:
			if _marca[i] == 1:
				continue
			_marca[i] = 1
			var o := _objetivo[i]
			var v := _visible[i]
			v = minf(v + sube, o) if o > v else maxf(v - baja, o)
			_visible[i] = v
			if recordar:
				# Se guarda el máximo visto (no sí/no): el borde de lo explorado
				# queda suave, sin escalones de celda.
				_explorado[i] = maxi(_explorado[i], int(v * 255.0))
			_datos[i * 2] = int(v * 255.0)
			_datos[i * 2 + 1] = _explorado[i]
			if v > 0.0:
				nuevas.append(i)
	for i in _tocadas:
		_objetivo[i] = 0.0
		_marca[i] = 0
	for i in _activas:
		_marca[i] = 0
	_activas = nuevas
	_tocadas.clear()
	_img.set_data(ancho, alto, false, Image.FORMAT_RG8, _datos)
	_tex.update(_img)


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


## Marca un círculo como visible, con el borde suave.
func _sellar_disco(c: Vector3, r: float, fuerza: float) -> void:
	var cx := (c.x - zona.position.x) / tamano_celda
	var cy := (c.z - zona.position.y) / tamano_celda
	var rc := r / tamano_celda
	var suave := maxf(rc * 0.15, 1.0)
	var y0 := maxi(int(cy - rc), 0)
	var y1 := mini(int(cy + rc) + 1, alto - 1)
	for y in range(y0, y1 + 1):
		var dy := y + 0.5 - cy
		var resto := rc * rc - dy * dy
		if resto <= 0.0:
			continue
		# Solo las celdas de esta fila que caen dentro del círculo.
		var medio := sqrt(resto)
		var fila := y * ancho
		for x in range(maxi(int(cx - medio - 0.5), 0), mini(int(cx + medio - 0.5) + 1, ancho - 1) + 1):
			var i := fila + x
			if _objetivo[i] >= fuerza:
				continue  # ya se ve del todo: con muchos estallidos se pisan casi todos
			var dx := x + 0.5 - cx
			var val := clampf((rc - sqrt(dx * dx + dy * dy)) / suave, 0.0, 1.0) * fuerza
			if val > _objetivo[i]:
				if _objetivo[i] == 0.0:
					_tocadas.append(i)
				_objetivo[i] = val


## Línea de visión: rayos desde la nave que se cortan contra el relieve que
## sobresale por encima de ella. La pared que tapa sí se ve.
## Es lo más caro de la niebla, así que la huella de cada nave se guarda y solo
## se recalcula cuando la nave cambia de celda o de radio.
func _huella_linea(u: Node3D, c: Vector3, r: float) -> Array:
	var cx := (c.x - zona.position.x) / tamano_celda
	var cy := (c.z - zona.position.y) / tamano_celda
	var clave := Vector3i(int(cx), int(cy), int(r))
	var guardada: Array = _huellas.get(u, [])
	if not guardada.is_empty() and (guardada[0] == clave or _recalculos >= max_recalculos_linea):
		return guardada
	_recalculos += 1
	var celdas := PackedInt32Array()
	var valores := PackedFloat32Array()
	var mejor := {}
	var rc := r / tamano_celda
	var techo := c.y + margen_relieve
	var rayos := maxi(int(TAU * rc), 24)
	var suave := maxf(rc * 0.15, 1.0)
	for k in rayos:
		var a := TAU * k / rayos
		var dx := cos(a)
		var dy := sin(a)
		var s := 0.0
		while s <= rc:
			var x := int(cx + dx * s)
			var y := int(cy + dy * s)
			if x < 0 or y < 0 or x >= ancho or y >= alto:
				break
			var i := y * ancho + x
			var val := clampf((rc - s) / suave, 0.0, 1.0)
			if val > mejor.get(i, 0.0):
				mejor[i] = val
			if _alturas[i] > techo:
				break
			s += 0.75
	for i in mejor:
		celdas.append(i)
		valores.append(mejor[i])
	# Sector y distancia de cada celda, para la sombra de los cascos.
	var sectores := PackedInt32Array()
	var distancias := PackedFloat32Array()
	for i in celdas:
		var d := Vector2(i % ancho + 0.5 - cx, i / ancho + 0.5 - cy)
		sectores.append(posmod(int(floor(d.angle() / TAU * SECTORES)), SECTORES))
		distancias.append(d.length() * tamano_celda)
	var h := [clave, celdas, valores, sectores, distancias]
	_huellas[u] = h
	return h


## Naves con casco que tapan la vista a `bando`: las que no son suyas. Los
## pecios no cuentan (son decorado) y las aliadas tampoco.
static func cascos_que_tapan(unidades: Array, bando: int) -> Array[ArmamentoNave]:
	var lista: Array[ArmamentoNave] = []
	for u: Node3D in unidades:
		var arm := ArmamentoNave.de(u)
		if arm and bando_de(u) != bando:
			lista.append(arm)
	return lista


## ¿El casco corta en planta la línea a-b? No tapa a quien está dentro de él.
static func casco_tapa(arm: ArmamentoNave, a: Vector3, b: Vector3) -> bool:
	var inv := arm.nave.global_transform.affine_inverse()
	var y := arm.caja.get_center().y
	var la := inv * a
	var lb := inv * b
	la.y = y
	lb.y = y
	return not arm.caja.has_point(la) and arm.caja.intersects_segment(la, lb) != null


## Hasta dónde se ve en cada sector alrededor de `c` antes de que un casco
## tape: el fondo del casco, para que la nave que tapa sí se vea. Vacío si no
## tapa ninguno. Los cascos se mueven, así que va aparte de la huella guardada.
func _sombra_cascos(c: Vector3, r: float, cascos: Array[ArmamentoNave]) -> PackedFloat32Array:
	var limites := PackedFloat32Array()
	for arm in cascos:
		var medio := arm.centro_global()
		if MotorNave.distancia_plana(c, medio) > r + arm.radio_en_planta():
			continue
		var t := arm.nave.global_transform
		var inv := t.affine_inverse()
		var y := arm.caja.get_center().y
		var o := inv * c
		o.y = y
		if arm.caja.has_point(o):
			continue
		# Ángulos que abarca el casco, medidos desde su centro.
		var eje := Vector2(medio.x - c.x, medio.z - c.z).angle()
		var menor := 0.0
		var mayor := 0.0
		for i in 8:
			var p := t * arm.caja.get_endpoint(i)
			var a := angle_difference(eje, Vector2(p.x - c.x, p.z - c.z).angle())
			menor = minf(menor, a)
			mayor = maxf(mayor, a)
		if limites.is_empty():
			limites.resize(SECTORES)
			limites.fill(INF)
		var lejos := r + arm.radio_en_planta() * 2.0
		for k in range(int(floor((eje + menor) / TAU * SECTORES)), int(floor((eje + mayor) / TAU * SECTORES)) + 1):
			var ang := (k + 0.5) / SECTORES * TAU
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var fin := inv * (c + dir * lejos)
			fin.y = y
			# Desde el otro lado: por dónde sale el rayo del casco.
			var salida: Variant = arm.caja.intersects_segment(fin, o)
			if salida == null:
				continue
			var s := posmod(k, SECTORES)
			limites[s] = minf(limites[s], lejos * o.distance_to(salida) / o.distance_to(fin) + tamano_celda * 0.75)
	return limites


func _estampar(h: Array, sombra: PackedFloat32Array) -> void:
	var celdas: PackedInt32Array = h[1]
	var valores: PackedFloat32Array = h[2]
	var sectores: PackedInt32Array = h[3]
	var distancias: PackedFloat32Array = h[4]
	var hay_sombra := not sombra.is_empty()
	for k in celdas.size():
		if hay_sombra and distancias[k] > sombra[sectores[k]]:
			continue
		var i := celdas[k]
		var val := valores[k]
		if val > _objetivo[i]:
			if _objetivo[i] == 0.0:
				_tocadas.append(i)
			_objetivo[i] = val


func _leer_alturas() -> void:
	_huellas.clear()
	_alturas = PackedFloat32Array()
	if mapa == null:
		return
	if mapa.relieve == null and not mapa._usa_terreno():
		return
	_alturas.resize(ancho * alto)
	for y in alto:
		for x in ancho:
			var p := Vector3(zona.position.x + (x + 0.5) * tamano_celda, 0.0, zona.position.y + (y + 0.5) * tamano_celda)
			var h := mapa.altura_en(p)
			_alturas[y * ancho + x] = h if not is_nan(h) else -INF


## Relee las alturas solo en `z` (rectángulo X, Z del mundo) y rehace las
## huellas de línea de visión.
func _releer_zona(z: Rect2) -> void:
	if _alturas.is_empty() or mapa == null:
		return
	var x0 := clampi(int(floor((z.position.x - zona.position.x) / tamano_celda)), 0, ancho - 1)
	var y0 := clampi(int(floor((z.position.y - zona.position.y) / tamano_celda)), 0, alto - 1)
	var x1 := clampi(int(ceil((z.end.x - zona.position.x) / tamano_celda)), 0, ancho - 1)
	var y1 := clampi(int(ceil((z.end.y - zona.position.y) / tamano_celda)), 0, alto - 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := Vector3(zona.position.x + (x + 0.5) * tamano_celda, 0.0, zona.position.y + (y + 0.5) * tamano_celda)
			var h := mapa.altura_en(p)
			_alturas[y * ancho + x] = h if not is_nan(h) else -INF
	_huellas.clear()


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
	_perfil_roca = PerfilRocaSonar.new(MAX_ONDAS, alcance_escucha)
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
	_mat.set_shader_parameter("vision", _tex)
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
		_perfil_roca.actualizar(oyentes, delta / periodo_barrido, _t_barrido == 0.0)
	var t := _t_barrido / duracion_onda
	_mat.set_shader_parameter("radio_pulso", t * alcance_escucha if t < 1.0 else -1.0)
	_mat.set_shader_parameter("alcance_pulso", alcance_escucha)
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

## Si una luz o un disparo a su lado la delata todavía.
func hace_ruido(nave: Node3D) -> bool:
	return _ruido.has(nave)


## La nave que dispara cerca de una luz hace ruido unos segundos.
func _ruido_cerca(p: Vector3) -> void:
	for u in RejillaEspacial.cerca(p, 120.0):
		if _enemigos.has(u):
			_ruido[u] = periodo_barrido


func _sonar(delta: float) -> void:
	for u in _ruido.keys():
		_ruido[u] -= delta
		if _ruido[u] <= 0.0:
			_ruido.erase(u)
	_t_barrido += delta
	if _t_barrido < periodo_barrido and numero_barrido > 0:
		return
	_t_barrido = 0.0
	numero_barrido += 1
	var propias: Array[Vector3] = []
	var oidos := PackedFloat32Array()
	for u: Node3D in _unidades():
		if bando_de(u) == bando_jugador:
			propias.append(u.global_position)
			oidos.append(oido_de(u))
	for u: Node3D in _enemigos:
		if not is_instance_valid(u):
			continue
		var previa: Vector3 = _pos_previa.get(u, u.global_position)
		_pos_previa[u] = u.global_position
		if not (se_oye_mover(u, previa, periodo_barrido, velocidad_ruidosa) or _ruido.has(u)):
			continue
		var oye := escucha(propias, u.global_position, alcance_escucha, oidos)
		if oye[0] <= alcance_escucha:
			# Ida y vuelta: el eco tarda en volver lo mismo que la onda en llegar.
			var c := _nuevo_contacto(u, 2.0 * oye[0] / alcance_escucha * duracion_onda)
			c.tras_roca = ReglasPartida.actual.roca_amortigua_sonar and RocaBatalla.tapa_sonar(oye[1], u.global_position)
			if not perfil.identificacion_progresiva:
				identificadas[u] = true
	# Torpedos enemigos: siempre hacen ruido, así que pitan en cada barrido
	# mientras alguna nave propia esté a distancia de escucha.
	for t in _de_este_mundo(get_tree().get_nodes_in_group(Torpedo.GRUPO)):
		var nt := t as Node3D
		if nt == null or not is_instance_valid(nt) or bando_torpedo(nt) == bando_jugador:
			continue
		var dt := distancia_escucha(propias, nt.global_position, alcance_escucha, oidos)
		if dt <= alcance_escucha:
			var c := _nuevo_contacto(nt, 2.0 * dt / alcance_escucha * duracion_onda)
			c.torpedo = true
			c.direccion = nt.get("direccion") if nt.get("direccion") != null else Vector3.FORWARD
	while not contactos.is_empty() and numero_barrido - contactos[0].barrido >= barridos_por_punto:
		contactos.pop_front()
	_olvidar_identidades_perdidas()
	barrido.emit()


## ¿El sonar pasivo la oye moverse? `previa`: dónde estaba en el barrido
## anterior. En sigilo no la oye (disparar la sigue delatando). La usan la
## niebla del jugador y los oídos de la IA (OidosBando): la misma regla.
static func se_oye_mover(u: Node3D, previa: Vector3, periodo: float, umbral: float) -> bool:
	var motor := MotorNave.de(u)
	if motor and motor.en_sigilo():
		return false
	return previa.distance_to(u.global_position) / periodo > umbral


## Distancia de escucha desde la nave propia que mejor oye `pos`. La roca
## amortigua el sonido: detrás de una pared cuenta como más lejos
## (RocaBatalla.distancia_sonar). Un oído mejor (`oidos`, uno por nave)
## la acorta: se compara siempre con `alcance`.
static func distancia_escucha(propias: Array[Vector3], pos: Vector3, alcance: float, oidos := PackedFloat32Array()) -> float:
	return escucha(propias, pos, alcance, oidos)[0]


## [distancia de escucha, posición de la nave propia que mejor oye `pos`].
static func escucha(propias: Array[Vector3], pos: Vector3, alcance: float, oidos := PackedFloat32Array()) -> Array:
	var d := INF
	var puesto := Vector3.ZERO
	# Primero la que mejor oye: si oye sin roca, no hace falta mirar las demás.
	var orden := []  # [distancia sin roca, factor, posición]
	for i in propias.size():
		var factor: float = oidos[i] if i < oidos.size() else 1.0
		orden.append([propias[i].distance_to(pos) / factor, factor, propias[i]])
	orden.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for o: Array in orden:
		if o[0] >= d:
			break
		var suya: float = RocaBatalla.distancia_sonar(o[2], pos, alcance * o[1]) / o[1]
		if suya < d:
			d = suya
			puesto = o[2]
	return [d, puesto]


## Cuánto más lejos oye esa nave por su sonar (1 = lo normal).
static func oido_de(u: Node3D) -> float:
	var arm := ArmamentoNave.de(u)
	return arm.mult_escucha if arm else 1.0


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
	return (numero_barrido - c.barrido) * periodo_barrido + _t_barrido - c.retraso


## 0..1: cuánto queda de un contacto (1 = recién aparecido, 0 = aún no o ya no).
func frescura(c: Contacto) -> float:
	var t := desde_llegada(c)
	if t < 0.0:
		return 0.0
	return clampf(1.0 - t / (periodo_barrido * barridos_por_punto), 0.0, 1.0)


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
	var ahora := 1.0 - float(sin_oir) / barridos_por_punto
	var antes := 1.0 - float(maxi(sin_oir - 1, 0)) / barridos_por_punto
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
