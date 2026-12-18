## Movimiento de una nave en el plano de batalla. La nave solo avanza por la
## proa (no derrapa): para ir a un sitio gira, acelera y frena como un barco.
## Los números salen del casco (velocidad máxima, giro y tiempo hasta la
## velocidad máxima), ver la biblia: tecnologia/naves.md#movimiento.
##
## Uso:
##   var m := MotorNave.montar(nave, diseno.casco)
##   m.ir_a(punto, rumbo)                  # ir a un punto y quedarse mirando a `rumbo`
##   m.seguir(punto, velocidad_del_punto)  # seguir un punto que se mueve (puesto en formación)
##   m.parar()
class_name MotorNave
extends Node

const META := &"abysmal_motor"
const GRUPO := &"motores_nave"
## A esta distancia del destino la nave ya ha llegado (m).
const LLEGADA := 4.0
## Cuánto corrige la nave por cada metro que le falta para llegar a su puesto (1/s).
const GANANCIA := 0.45
## Freno respecto a la aceleración: frenar cuesta un poco menos que acelerar.
const FRENO := 1.5

var nave: Node3D
var velocidad_max := 10.0
var giro_grados_s := 30.0
## m/s² (velocidad máxima / segundos hasta ella).
var aceleracion := 2.5
## Radio en planta, para no meterse dentro de otra nave.
var radio := 10.0
## Largo de proa a popa (m).
var largo := 20.0
## Para repartir puestos del más grande al más chico: tonelaje y luego masa.
var tamano := 0.0
## Velocidad de ahora, siempre por la proa (m/s).
var velocidad := 0.0

var _destino := Vector3.ZERO
var _vel_destino := Vector3.ZERO
var _rumbo := NAN
var _activo := false
var _toberas := -1.0


static func montar(nave_: Node3D, casco: CascoDef) -> MotorNave:
	var m := MotorNave.new()
	m.name = "Motor"
	m.nave = nave_
	m.velocidad_max = casco.velocidad_max
	m.giro_grados_s = casco.giro_grados_s
	m.aceleracion = casco.velocidad_max / maxf(casco.segundos_a_velocidad_max, 0.1)
	var arm := ArmamentoNave.de(nave_)
	if arm:
		m.radio = arm.radio_en_planta()
		m.largo = arm.caja.size.z
	m.tamano = float(casco.tonelaje) * 1e6 + casco.masa_toneladas
	nave_.set_meta(META, m)
	nave_.add_to_group(GRUPO)
	nave_.add_child(m)
	m._destino = nave_.global_position
	return m


static func de(n: Node) -> MotorNave:
	return n.get_meta(META) if n != null and n.has_meta(META) else null


## Ir a `punto` y, al llegar, girar hasta mirar a `rumbo` (radianes, como
## rotation.y; NAN = como llegue).
func ir_a(punto: Vector3, rumbo := NAN) -> void:
	_destino = punto
	_vel_destino = Vector3.ZERO
	_rumbo = rumbo
	_activo = true


## Mantenerse en un punto que se mueve a `vel` (un puesto de formación).
func seguir(punto: Vector3, vel: Vector3, rumbo := NAN) -> void:
	_destino = punto
	_vel_destino = vel
	_rumbo = rumbo
	_activo = true


func parar() -> void:
	_activo = false


func destino() -> Vector3:
	return _destino


## Distancia en planta hasta el destino.
func falta() -> float:
	var d := _destino - nave.global_position
	d.y = 0.0
	return d.length()


func proa() -> Vector3:
	var p := -nave.global_basis.z
	p.y = 0.0
	return p.normalized()


## rotation.y que hace mirar la proa (−Z) hacia `dir`.
static func rumbo_de(dir: Vector3) -> float:
	return atan2(-dir.x, -dir.z)


static func dir_de(rumbo: float) -> Vector3:
	return Vector3(-sin(rumbo), 0.0, -cos(rumbo))


func _physics_process(delta: float) -> void:
	paso(delta)


## Un paso de simulación (las pruebas lo llaman a mano).
func paso(delta: float) -> void:
	var pos := nave.global_position
	var hacia := _destino - pos
	hacia.y = 0.0
	var d := hacia.length()
	var querida := Vector3.ZERO
	if _activo:
		# Velocidad del puesto más una corrección hacia él; al acercarse a un
		# destino quieto, la que deja frenar a tiempo.
		querida = _vel_destino + hacia * GANANCIA
		var tope := velocidad_max
		if _vel_destino.length() < 0.5:
			tope = minf(tope, sqrt(2.0 * aceleracion * FRENO * maxf(d - LLEGADA * 0.5, 0.0)))
		querida = querida.limit_length(tope)
	querida += _apartarse()
	var llegado := d < LLEGADA and _vel_destino.length() < 0.5
	var objetivo_vel := 0.0
	var giro := 0.0
	if querida.length() > 0.6 and not (llegado and querida.length() < 2.0):
		var error := proa().signed_angle_to(querida, Vector3.UP)
		giro = error
		# Con el destino de lado o detrás, avanza poco y gira: describe un arco
		# corto en vez de dar vueltas alrededor del punto.
		var alineado := cos(error)
		var radio_giro := maxf(velocidad, 1.0) / deg_to_rad(giro_grados_s)
		var factor := clampf(alineado, 0.25, 1.0)
		if absf(error) > PI / 3.0 and d < radio_giro * 2.0:
			factor = 0.0
		objetivo_vel = querida.length() * factor
	elif _activo and not is_nan(_rumbo):
		giro = wrapf(_rumbo - nave.rotation.y, -PI, PI)
	var max_giro := deg_to_rad(giro_grados_s) * delta
	nave.rotate_y(clampf(giro, -max_giro, max_giro))
	var acel := aceleracion if objetivo_vel > velocidad else aceleracion * FRENO
	velocidad = move_toward(velocidad, minf(objetivo_vel, velocidad_max), acel * delta)
	nave.global_position += proa() * velocidad * delta
	_luces_motor()


## Empuje para no chocar con las naves cercanas (de cualquier bando).
func _apartarse() -> Vector3:
	var empuje := Vector3.ZERO
	if not is_inside_tree():
		return empuje
	var pos := nave.global_position
	for otra in get_tree().get_nodes_in_group(GRUPO):
		if otra == nave:
			continue
		var m := de(otra)
		var lejos := pos - (otra as Node3D).global_position
		lejos.y = 0.0
		var minimo := (radio + m.radio) * 1.1
		var d := lejos.length()
		if d < minimo and d > 0.01:
			empuje += lejos / d * (minimo - d) * 0.8
	return empuje.limit_length(velocidad_max * 0.5)


## Las toberas brillan con el empuje.
func _luces_motor() -> void:
	var f := 0.35 + 0.65 * velocidad / maxf(velocidad_max, 0.1)
	if absf(f - _toberas) > 0.05:
		_toberas = f
		LucesNave.fijar(nave, LucesNave.GRUPO_TOBERAS, f)
