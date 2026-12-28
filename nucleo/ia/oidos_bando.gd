## Lo que un bando sabe del enemigo por su sonar y su vista, sin dibujar nada.
## Es la percepción de la IA: con las mismas reglas (Percepcion) que la
## niebla del jugador, para que la IA no haga trampas. Ver
## biblia/juego/sonar-y-vision.md y biblia/juego/batallas.md#ia-estándar.
##
##   Oído   barrido cada 2 s: oye a quien se mueve (no en sigilo) o dispara
##          o carga la superarma, a 1.500 m; tras la roca, la mitad (según la dificultad).
##   Vista  el radio de visión del perfil de dificultad alrededor de cada nave
##          (en Staff tapan la roca y los cascos que no son suyos) y todo lo que alumbra una luz.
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
## lejanas que en Línea se distinguen a simple vista.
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

@export var bando := 1
@export var perfil: PerfilDificultad
## Segundos entre comprobaciones de vista.
@export var intervalo_vista := 0.25

var _rastros := {}
var _pos_previa := {}
var _t_barrido := 0.0
var _t_vista := 0.0


func _ready() -> void:
	add_to_group(PingSonar.GRUPO_OYENTES)
	if perfil == null:
		perfil = PerfilDificultad.new()


func _physics_process(delta: float) -> void:
	paso(delta)


## Un paso de simulación (las pruebas lo llaman a mano).
func paso(delta: float) -> void:
	for id in _rastros.keys():
		var r: Rastro = _rastros[id]
		r.edad += delta
		if not ArmamentoNave.viva(r.unidad) or r.edad > Percepcion.PERIODO_BARRIDO * Percepcion.BARRIDOS_POR_PUNTO:
			_rastros.erase(id)
	_t_vista -= delta
	if _t_vista <= 0.0:
		_t_vista = intervalo_vista
		_mirar()
	_t_barrido -= delta
	if _t_barrido <= 0.0:
		_t_barrido = Percepcion.PERIODO_BARRIDO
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
	return r.a_la_vista or r.edad <= Percepcion.PERIODO_BARRIDO * 1.1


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
	var luces := Percepcion.luces(get_tree(), perfil)
	var cascos: Array[ArmamentoNave] = []
	if perfil.vision == Tipos.Vision.LINEA_DE_VISION:
		cascos = Percepcion.cascos_que_tapan(bandos[1], bando)
	for u: Node3D in bandos[1]:
		var pos := ArmamentoNave.centro_global_de(u)
		var arm := ArmamentoNave.de(u)
		var cuerpo := arm.radio_en_planta() if arm else 0.0
		var visto := luces.any(func(l: Array) -> bool: return MotorNave.distancia_plana(l[0], pos) <= l[1] + cuerpo)
		if not visto:
			visto = bandos[0].any(func(p: Node3D) -> bool: return _ve(p, pos, cuerpo) and not _tapada(p, u, cascos))
		if visto:
			_apuntar(u, true)
		elif _rastros.has(u.get_instance_id()):
			_rastros[u.get_instance_id()].a_la_vista = false


## ¿La nave propia `p` ve ese punto con su propio radio de visión?
func _ve(p: Node3D, pos: Vector3, cuerpo: float) -> bool:
	if MotorNave.distancia_plana(p.global_position, pos) > Percepcion.radio_vision(p, perfil) + cuerpo:
		return false
	if perfil.vision == Tipos.Vision.LINEA_DE_VISION:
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
		return cascos.any(func(o: ArmamentoNave) -> bool: return o != arm and Percepcion.casco_tapa(o, desde, q)))


func _escuchar() -> void:
	var bandos := _bandos()
	var puestos: Array[Vector3] = []
	var oidos := PackedFloat32Array()
	for p: Node3D in bandos[0]:
		puestos.append(p.global_position)
		oidos.append(Percepcion.oido_de(p))
	var previas := _pos_previa
	_pos_previa = {}
	for u: Node3D in bandos[1]:
		var id := u.get_instance_id()
		_pos_previa[id] = u.global_position
		var previa: Vector3 = previas.get(id, u.global_position)
		if not Percepcion.suena(u, previa.distance_to(u.global_position)):
			continue
		if Percepcion.distancia_escucha(puestos, u.global_position, Percepcion.ALCANCE_ESCUCHA, oidos) <= Percepcion.ALCANCE_ESCUCHA:
			_apuntar(u, false)


## Un ping de su bando ha tocado a `u`.
func ping_revela(ping: PingSonar, u: Node3D) -> void:
	if ping.bando == bando:
		_apuntar(u, false)


## Sus naves han oído un ping enemigo.
func ping_oido(ping: PingSonar, quien: int) -> void:
	if quien == bando and perfil.ping_delata:
		var r: Rastro = _rastros.get(ping.emisor.get_instance_id())
		if r == null or not r.a_la_vista:
			# Se sabe de dónde salió la onda, no dónde está ahora.
			_apuntar(ping.emisor, false, ping.origen)


## `donde`: dónde se la oyó, si no es donde está ahora.
func _apuntar(u: Node3D, vista: bool, donde := Vector3.INF) -> void:
	if donde == Vector3.INF:
		donde = u.global_position
	var id := u.get_instance_id()
	var r: Rastro = _rastros.get(id)
	if r == null:
		r = Rastro.new()
		r.unidad = u
		r.id = id
		r.posicion = donde
		_rastros[id] = r
	elif r.edad >= 0.2:
		var v := (donde - r.posicion) / r.edad
		v.y = 0.0
		r.velocidad = v
	r.posicion = donde
	r.edad = 0.0
	r.a_la_vista = vista or r.a_la_vista
