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
## Largo de proa a popa y ancho de banda a banda (m).
var largo := 20.0
var ancho := 8.0
## Relieve del mapa (opcional): si está, la nave no entra en la roca.
var mapa: MapaAbismo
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
		m.ancho = arm.caja.size.x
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
	querida = _esquivar_roca(querida)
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
	var giro_paso := clampf(giro, -max_giro, max_giro)
	# No gira si con el giro la proa o la popa entran en la roca.
	if mapa and giro_paso != 0.0:
		var medio := proa() * largo * 0.5
		var girado := medio.rotated(Vector3.UP, giro_paso)
		var p0 := nave.global_position
		if (_libre(p0 + medio) and not _libre(p0 + girado)) or (_libre(p0 - medio) and not _libre(p0 - girado)):
			giro_paso = 0.0
	nave.rotate_y(giro_paso)
	var acel := aceleracion if objetivo_vel > velocidad else aceleracion * FRENO
	velocidad = move_toward(velocidad, minf(objetivo_vel, velocidad_max), acel * delta)
	var siguiente := nave.global_position + proa() * velocidad * delta
	# No avanza si la proa entra (o sigue) en la roca; solo si la nave entera
	# está mal colocada dentro de la roca la deja salir.
	if mapa and velocidad > 0.0 and _libre(nave.global_position) and not _libre(siguiente + proa() * largo * 0.5):
		# La proa toca roca: se para en seco (y el freno de verdad lo da _esquivar_roca).
		velocidad = 0.0
	else:
		nave.global_position = siguiente
	_separar()
	_luces_motor()


## Cada nave es una cápsula en planta: un segmento de proa a popa con el
## grueso de medio ancho. Así un Crisol de 180 m no ocupa un círculo de 180 m.
func segmento() -> Array[Vector3]:
	var p := nave.global_position
	p.y = 0.0
	var medio := proa() * maxf(largo - ancho, 0.0) * 0.5
	return [p + medio, p - medio]


func grueso() -> float:
	return ancho * 0.5


## Distancia entre cascos (negativa si se meten uno en otro) y dirección para
## apartarse de la otra nave.
func holgura_con(otra: MotorNave) -> Dictionary:
	var a := segmento()
	var b := otra.segmento()
	var cerca := Geometry3D.get_closest_points_between_segments(a[0], a[1], b[0], b[1])
	var lejos: Vector3 = cerca[0] - cerca[1]
	var d := lejos.length()
	if d < 0.01:
		lejos = nave.global_position - otra.nave.global_position
		lejos.y = 0.0
		d = 0.0
	return {"holgura": d - grueso() - otra.grueso(), "dir": lejos.normalized() if lejos.length() > 0.01 else Vector3.RIGHT}


func _otras() -> Array[MotorNave]:
	var lista: Array[MotorNave] = []
	if not is_inside_tree():
		return lista
	for n in get_tree().get_nodes_in_group(GRUPO):
		if n != nave and is_instance_valid(n) and not (n as Node).is_queued_for_deletion():
			lista.append(de(n))
	return lista


## Empuje para no acercarse demasiado a las naves cercanas (de cualquier bando).
func _apartarse() -> Vector3:
	var empuje := Vector3.ZERO
	var margen := 8.0 + ancho
	for m in _otras():
		var h := holgura_con(m)
		if h.holgura < margen:
			empuje += (h.dir as Vector3) * (margen - float(h.holgura)) * 0.8
	return empuje.limit_length(velocidad_max * 0.5)


## Si aun así se tocan, se separan: la más pequeña cede más.
func _separar() -> void:
	for m in _otras():
		var h := holgura_con(m)
		if h.holgura < 0.0:
			var parte := m.tamano / maxf(m.tamano + tamano, 1.0)
			var mover: Vector3 = (h.dir as Vector3) * -float(h.holgura) * parte
			if mapa == null or _libre(nave.global_position + mover):
				nave.global_position += mover


func _libre(p: Vector3) -> bool:
	return mapa == null or mapa.es_navegable(p)


## Antenas: si delante hay roca, busca el rumbo libre más parecido al que quería
## y frena según lo cerca que esté la roca.
func _esquivar_roca(querida: Vector3) -> Vector3:
	if mapa == null or querida.length() < 0.1:
		return querida
	var alcance := largo * 0.5 + maxf(velocidad, 5.0) * 3.0
	var pos := nave.global_position
	var dir := querida.normalized()
	if _rayo_libre(pos, dir, alcance) >= alcance:
		return querida
	for grados in [20, -20, 40, -40, 65, -65, 90, -90, 120, -120, 150, -150]:
		var otra := dir.rotated(Vector3.UP, deg_to_rad(grados))
		var libre := _rayo_libre(pos, otra, alcance)
		if libre >= alcance:
			return otra * querida.length()
	# Todo tapado: gira hacia el lado más abierto casi parada.
	var izq := _rayo_libre(pos, dir.rotated(Vector3.UP, PI / 2), alcance)
	var der := _rayo_libre(pos, dir.rotated(Vector3.UP, -PI / 2), alcance)
	return dir.rotated(Vector3.UP, PI / 2 if izq > der else -PI / 2) * 1.0


## Metros libres de roca desde `desde` en la dirección `dir`, hasta `alcance`.
func _rayo_libre(desde: Vector3, dir: Vector3, alcance: float) -> float:
	var paso := 10.0
	var d := paso
	while d <= alcance:
		var p := desde + dir * d
		# Se mira también a los costados del casco.
		var lado := dir.cross(Vector3.UP) * ancho * 0.5
		if not (_libre(p) and _libre(p + lado) and _libre(p - lado)):
			return d - paso
		d += paso
	return alcance


## Las toberas brillan con el empuje.
func _luces_motor() -> void:
	var f := 0.35 + 0.65 * velocidad / maxf(velocidad_max, 0.1)
	if absf(f - _toberas) > 0.05:
		_toberas = f
		LucesNave.fijar(nave, LucesNave.GRUPO_TOBERAS, f)
