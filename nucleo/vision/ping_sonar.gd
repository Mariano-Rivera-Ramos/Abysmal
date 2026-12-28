## Un ping: el sonar activo de una nave, de cualquier bando. Ver
## biblia/juego/sonar-y-vision.md#pasivo-y-activo.
##
## La onda sale de donde está la nave y, al pasar:
##   - hace resonar a las naves del otro bando a su alcance (1.000 m; 1.300 el
##     Ascua, CascoDef.alcance_ping, más lo que sume su sonar) y las revela e identifica para quien lanza;
##     no atraviesa la roca
##   - la oyen las naves del otro bando a 2.200 m (tras la roca, la mitad, según la dificultad), y su
##     bando sabe dónde está quien la lanzó
##
## Uso:
##   PingSonar.lanzar(nave)          # null si no puede: hundida, apagón o en espera
##   PingSonar.espera_de(nave)       # segundos hasta el siguiente
##
## Quien quiera enterarse entra en GRUPO_OYENTES con dos funciones:
##   ping_revela(ping, unidad)       # la onda de `ping` ha tocado a `unidad`
##   ping_oido(ping, bando)          # las naves de `bando` han oído `ping`
## Ya lo hacen la niebla del jugador (SistemaVision) y la IA (OidosBando).
class_name PingSonar
extends Node

const GRUPO := &"pings_sonar"
const GRUPO_OYENTES := &"oyentes_ping"
## Alcance de un ping sin sonar reforzado.
const ALCANCE := 1000.0
## Distancia a la que se oye (biblia).
const ALCANCE_OIDO := 2200.0
## Metros por segundo de la onda: se ve pasar, pero llega antes que nadie.
const VELOCIDAD := 1500.0
## Segundos entre dos pings de la misma nave (lo que dura un contacto). El nodo
## vive este tiempo.
const ESPERA := 10.0
## Luz de la gema que hace ping: solo se ve, no abre la niebla.
const ENERGIA_LUZ := 6.0
const SEGUNDOS_LUZ := 0.8
const SONIDO := preload("res://datos/sonidos/ping.tres")

var emisor: Node3D
var bando := 0
var origen := Vector3.ZERO
var alcance := ALCANCE
## Metros recorridos por la onda.
var radio := 0.0
var edad := 0.0
## Bandos que ya lo han oído (bando -> true).
var oido_por := {}

## Naves por las que ya pasó la onda (instance_id -> true).
var _tocadas := {}
var _luz: OmniLight3D


## La nave hace ping. Devuelve null si no puede.
static func lanzar(nave: Node3D) -> PingSonar:
	if not puede(nave):
		return null
	var arm := ArmamentoNave.de(nave)
	var p := PingSonar.new()
	p.emisor = nave
	p.bando = SistemaVision.bando_de(nave)
	p.origen = ArmamentoNave.centro_global_de(nave)
	p.alcance = alcance_de(nave)
	p.add_to_group(GRUPO)
	nave.get_parent().add_child(p)
	if arm:
		p._encender(arm)
	# Solo los tuyos: el del enemigo se ve, pero no suena, para no saturar.
	if p.bando == EfectosArmas.bando_jugador:
		Sonidos.tocar(nave, p.origen, SONIDO)
	return p


static func puede(nave: Node3D) -> bool:
	if not ArmamentoNave.viva(nave) or not nave.is_inside_tree() or nave.is_queued_for_deletion():
		return false
	var arm := ArmamentoNave.de(nave)
	if arm and arm.sin_energia():
		return false
	return ultimo_de(nave) == null


static func alcance_de(nave: Node3D) -> float:
	var arm := ArmamentoNave.de(nave)
	return arm.diseno.alcance_ping() if arm and arm.diseno and arm.diseno.casco else ALCANCE


## El ping que esa nave lanzó hace menos de ESPERA segundos, o null.
static func ultimo_de(nave: Node3D) -> PingSonar:
	if nave == null or not nave.is_inside_tree():
		return null
	for p: PingSonar in nave.get_tree().get_nodes_in_group(GRUPO):
		if p.emisor == nave and not p.is_queued_for_deletion():
			return p
	return null


static func espera_de(nave: Node3D) -> float:
	var p := ultimo_de(nave)
	return maxf(ESPERA - p.edad, 0.0) if p else 0.0


func _physics_process(delta: float) -> void:
	paso(delta)


## Un paso de simulación (las pruebas lo llaman a mano).
func paso(delta: float) -> void:
	edad += delta
	if is_instance_valid(_luz):
		_luz.light_energy = ENERGIA_LUZ * maxf(1.0 - edad / SEGUNDOS_LUZ, 0.0)
		if edad >= SEGUNDOS_LUZ:
			_luz.queue_free()
	if edad >= ESPERA or not is_instance_valid(emisor):
		queue_free()
		return
	if radio >= ALCANCE_OIDO:
		return
	radio += VELOCIDAD * delta
	var unidades := {}
	for g in [ArmamentoNave.GRUPO, SistemaVision.GRUPO_UNIDADES]:
		for n in get_tree().get_nodes_in_group(g):
			unidades[n] = true
	for u: Node3D in unidades:
		var b := SistemaVision.bando_de(u)
		if b < 0 or b == bando or _tocadas.has(u.get_instance_id()) or not ArmamentoNave.viva(u):
			continue
		var d := MotorNave.distancia_plana(origen, ArmamentoNave.centro_global_de(u))
		if d > minf(radio, ALCANCE_OIDO):
			continue
		_tocadas[u.get_instance_id()] = true
		_tocar(u, b, d)


func _tocar(u: Node3D, b: int, d: float) -> void:
	var pos := ArmamentoNave.centro_global_de(u)
	if d <= alcance:
		var arm := ArmamentoNave.de(u)
		if RocaBatalla.libre(origen, pos, 0.0, arm.radio_en_planta() if arm else 0.0, 10.0):
			get_tree().call_group(GRUPO_OYENTES, &"ping_revela", self, u)
	if not oido_por.has(b) and RocaBatalla.distancia_sonar(origen, pos, ALCANCE_OIDO) <= ALCANCE_OIDO:
		oido_por[b] = true
		get_tree().call_group(GRUPO_OYENTES, &"ping_oido", self, b)


## La gema del sonar resuena y brilla un instante sobre la nave.
func _encender(arm: ArmamentoNave) -> void:
	_luz = OmniLight3D.new()
	_luz.name = "LuzPing"
	_luz.shadow_enabled = false
	_luz.light_color = arm.afinacion.color_emision if arm.afinacion else Color(1.0, 0.3, 0.1)
	_luz.light_energy = ENERGIA_LUZ
	_luz.omni_range = arm.caja.size.length() + 20.0
	emisor.add_child(_luz)
	_luz.position = arm.caja.get_center() + Vector3(0.0, arm.caja.size.y + 5.0, 0.0)
	GestorLuces.registrar(_luz)


func _exit_tree() -> void:
	if is_instance_valid(_luz):
		_luz.queue_free()
