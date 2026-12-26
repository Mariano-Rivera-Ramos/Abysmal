## Lo que un bando sabe del enemigo por su sonar y su vista, sin dibujar nada.
## Es la percepción de la IA: con las mismas reglas que la niebla del jugador
## (SistemaVision), para que la IA no haga trampas. Ver
## biblia/juego/sonar-y-vision.md y biblia/juego/batallas.md#ia-estándar.
##
##   Oído   barrido cada 2 s: oye a quien se mueve (no en sigilo) o hace ruido
##          con disparos e impactos, a 1.500 m; tras la roca, la mitad.
##   Vista  el radio de visión del perfil de dificultad alrededor de cada nave
##          (en Comandante tapan la roca y los cascos que no son suyos) y todo lo que alumbra una luz.
##   Ping   lo que revelan los de su bando (PingSonar) y dónde está quien lanza
##          uno enemigo a 2.200 m o menos (si la dificultad dice que delata).
##
## Uso:
##   var oidos := OidosBando.new()
##   oidos.bando = 1
##   oidos.perfil = vision.perfil
##   add_child(oidos)
##   for r in oidos.rastros(): r.posicion, r.velocidad, oidos.fijo(r)
##
## Diferencia con el jugador: la IA no usa los puntos de luz de las gemas
## lejanas que en Abisal se distinguen a simple vista.
class_name OidosBando
extends Node

## Lo último que se sabe de una nave enemiga.
class Rastro:
	var unidad: Node3D
	var id := 0
	## Dónde se la oyó o vio por última vez (no dónde está de verdad).
	var posicion := Vector3.ZERO
	## Velocidad deducida de los dos últimos avistamientos o ecos.
	var velocidad := Vector3.ZERO
	## Segundos desde que se la oyó o vio.
	var edad := 0.0
	var a_la_vista := false

## Radio alrededor de una luz en el que una nave cuenta como ruidosa (el mismo
## que SistemaVision).
const RUIDO_LUZ := 120.0

@export var bando := 1
@export var perfil: PerfilDificultad
@export var periodo_barrido := 2.0
@export var alcance_escucha := 1500.0
## Barridos sin oírla ni verla hasta perder el rastro (biblia: 5).
@export var barridos_por_punto := 5
@export var velocidad_ruidosa := 1.0
@export var radio_minimo_luz := 50.0
## Segundos entre comprobaciones de vista.
@export var intervalo_vista := 0.25

var _rastros := {}
var _pos_previa := {}
var _ruido := {}
var _t_barrido := 0.0
var _t_vista := 0.0


func _ready() -> void:
	add_to_group(PingSonar.GRUPO_OYENTES)


func _physics_process(delta: float) -> void:
	paso(delta)


## Un paso de simulación (las pruebas lo llaman a mano).
func paso(delta: float) -> void:
	for id in _rastros.keys():
		var r: Rastro = _rastros[id]
		r.edad += delta
		if not ArmamentoNave.viva(r.unidad) or r.edad > periodo_barrido * barridos_por_punto:
			_rastros.erase(id)
	for id in _ruido.keys():
		_ruido[id] -= delta
		if _ruido[id] <= 0.0:
			_ruido.erase(id)
	_t_vista -= delta
	if _t_vista <= 0.0:
		_t_vista = intervalo_vista
		_mirar()
	_t_barrido -= delta
	if _t_barrido <= 0.0:
		_t_barrido = periodo_barrido
		_escuchar()


## Rastros vivos, sin orden.
func rastros() -> Array[Rastro]:
	var lista: Array[Rastro] = []
	for r: Rastro in _rastros.values():
		if ArmamentoNave.viva(r.unidad):
			lista.append(r)
	return lista


## ¿Sabe dónde está ahora? A la vista u oída en el último barrido: se le puede
## disparar. Si no, solo se sabe dónde estuvo.
func fijo(r: Rastro) -> bool:
	return r.a_la_vista or r.edad <= periodo_barrido * 1.1


## [naves propias, naves enemigas]
func _bandos() -> Array:
	var propias: Array[Node3D] = []
	var enemigas: Array[Node3D] = []
	var vistas := {}
	for g in [ArmamentoNave.GRUPO, SistemaVision.GRUPO_UNIDADES]:
		for n in get_tree().get_nodes_in_group(g):
			var u := n as Node3D
			if u == null or vistas.has(u) or u.is_queued_for_deletion():
				continue
			vistas[u] = true
			var b := SistemaVision.bando_de(u)
			if b == bando:
				propias.append(u)
			elif b >= 0:
				enemigas.append(u)
	return [propias, enemigas]


func _mirar() -> void:
	var bandos := _bandos()
	# Luces que abren la niebla: [posición, radio].
	var luces: Array = []
	var factor_luz := perfil.revelado_por_luz if perfil else 0.8
	for l in get_tree().get_nodes_in_group(SistemaVision.GRUPO_LUZ):
		var luz := l as OmniLight3D
		if luz == null or not luz.is_visible_in_tree() or luz.light_energy <= 0.01:
			continue
		var fuerza := clampf(luz.light_energy / 2.0, 0.0, 1.0)
		luces.append([luz.global_position, maxf(luz.omni_range * factor_luz, radio_minimo_luz) * sqrt(fuerza)])
	var ahora := Time.get_ticks_msec()
	for d in SistemaVision._destellos:
		if d[2] >= ahora:
			# La que no le abre la niebla a este bando sigue haciendo ruido.
			var radio := -INF if d[3] == bando else maxf(float(d[1]) * factor_luz, radio_minimo_luz)
			luces.append([d[0], radio])
	var cascos: Array[ArmamentoNave] = []
	if perfil and perfil.vision == Tipos.Vision.LINEA_DE_VISION:
		cascos = SistemaVision.cascos_que_tapan(bandos[1], bando)
	for u: Node3D in bandos[1]:
		var pos := ArmamentoNave.centro_global_de(u)
		var arm := ArmamentoNave.de(u)
		var cuerpo := arm.radio_en_planta() if arm else 0.0
		var visto := false
		for l in luces:
			var d := MotorNave.distancia_plana(l[0], pos)
			if d <= RUIDO_LUZ + cuerpo:
				_ruido[u.get_instance_id()] = periodo_barrido
			if d <= l[1] + cuerpo:
				visto = true
		if not visto:
			visto = bandos[0].any(func(p: Node3D) -> bool: return _ve(p, pos, cuerpo) and not _tapada(p, u, cascos))
		if visto:
			_apuntar(u, true)
		elif _rastros.has(u.get_instance_id()):
			_rastros[u.get_instance_id()].a_la_vista = false


## ¿La nave propia `p` ve ese punto con su propio radio de visión?
func _ve(p: Node3D, pos: Vector3, cuerpo: float) -> bool:
	var radio := 450.0
	if p.has_meta(SistemaVision.META_RADIO):
		radio = float(p.get_meta(SistemaVision.META_RADIO))
	elif perfil:
		radio = perfil.radio_vision
	var arm := ArmamentoNave.de(p)
	if perfil and perfil.vision == Tipos.Vision.CASI_NULA and arm and arm.sin_energia():
		radio *= 0.3
	if MotorNave.distancia_plana(p.global_position, pos) > radio + cuerpo:
		return false
	if perfil and perfil.vision == Tipos.Vision.LINEA_DE_VISION:
		return RocaBatalla.libre(p.global_position, pos, 0.0, cuerpo, 10.0)
	return true


## ¿Otro casco tapa a `u` entera desde la nave propia `p`? Basta con que asome
## el centro o una punta para verla.
func _tapada(p: Node3D, u: Node3D, cascos: Array[ArmamentoNave]) -> bool:
	if cascos.is_empty():
		return false
	var desde := ArmamentoNave.centro_global_de(p)
	var arm := ArmamentoNave.de(u)
	var puntos: Array[Vector3] = [ArmamentoNave.centro_global_de(u)]
	if arm:
		var c := arm.caja.get_center()
		puntos.append(u.global_transform * Vector3(c.x, c.y, arm.caja.position.z))
		puntos.append(u.global_transform * Vector3(c.x, c.y, arm.caja.end.z))
	return puntos.all(func(q: Vector3) -> bool:
		return cascos.any(func(o: ArmamentoNave) -> bool: return o != arm and SistemaVision.casco_tapa(o, desde, q)))


func _escuchar() -> void:
	var bandos := _bandos()
	var puestos: Array[Vector3] = []
	var oidos := PackedFloat32Array()
	for p: Node3D in bandos[0]:
		puestos.append(p.global_position)
		oidos.append(SistemaVision.oido_de(p))
	var previas := _pos_previa
	_pos_previa = {}
	for u: Node3D in bandos[1]:
		var id := u.get_instance_id()
		_pos_previa[id] = u.global_position
		var previa: Vector3 = previas.get(id, u.global_position)
		if not (_ruido.has(id) or SistemaVision.se_oye_mover(u, previa, periodo_barrido, velocidad_ruidosa)):
			continue
		if SistemaVision.distancia_escucha(puestos, u.global_position, alcance_escucha, oidos) <= alcance_escucha:
			_apuntar(u, false)


## Un ping de su bando ha tocado a `u`.
func ping_revela(ping: PingSonar, u: Node3D) -> void:
	if ping.bando == bando:
		_apuntar(u, false)


## Sus naves han oído un ping enemigo.
func ping_oido(ping: PingSonar, quien: int) -> void:
	if quien == bando and (perfil == null or perfil.ping_delata):
		_apuntar(ping.emisor, false)


func _apuntar(u: Node3D, vista: bool) -> void:
	var id := u.get_instance_id()
	var r: Rastro = _rastros.get(id)
	if r == null:
		r = Rastro.new()
		r.unidad = u
		r.id = id
		r.posicion = u.global_position
		_rastros[id] = r
	elif r.edad >= 0.2:
		var v := (u.global_position - r.posicion) / r.edad
		v.y = 0.0
		r.velocidad = v
	r.posicion = u.global_position
	r.edad = 0.0
	r.a_la_vista = vista or r.a_la_vista
