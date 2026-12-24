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
## La marcha atrás llega a esta fracción de la velocidad máxima.
const REVERSA := 0.3
## Metros de agua que quiere tener libres a cada costado al buscar ruta.
const MARGEN_ROCA := 10.0
## Sobremarcha: la nave va a esta fracción de su velocidad máxima (toda
## máquina + 30 %), pero solo aguanta CALOR_MAX segundos; luego se recalienta y
## no se puede volver a pedir hasta que el motor se enfría del todo.
const SOBREMARCHA := 1.3
const CALOR_MAX := 20.0
## Segundos de calor que pierde el motor por segundo fuera de la sobremarcha.
const ENFRIADO := 1.0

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
## Marcha: fracción de la velocidad máxima a la que va (sigilo 0,5, toda
## máquina 1). La pone el grupo con cada orden.
var marcha := 1.0
## Sobremarcha encendida: va a SOBREMARCHA sea cual sea la marcha.
var sobremarcha := false
## Segundos de sobremarcha acumulados (0 = frío, CALOR_MAX = recalentado).
var calor := 0.0
## Se pasó de CALOR_MAX: no admite sobremarcha hasta enfriarse del todo.
var recalentado := false
## Lo que le deja la escarcha en la popa (ArmamentoNave.agilidad): 1 = sin escarcha.
var agilidad := 1.0

var _destino := Vector3.ZERO
var _vel_destino := Vector3.ZERO
var _rumbo := NAN
## Rumbo de tiro (ArmamentoNave.rumbo_de_tiro) y segundos hasta recalcularlo.
var _rumbo_tiro := NAN
var _t_rumbo_tiro := 0.0
var _activo := false
var _toberas := -1.0
var _ruta := PackedVector3Array()
var _tramo := 0
var _en_reversa := false
var _reversa_forzada := 0.0
var _atascada := 0.0


## Pone a una nave el motor de su casco.
static func montar(nave_: Node3D, casco: CascoDef) -> MotorNave:
	var m := MotorNave.new()
	m.name = "Motor"
	m.nave = nave_
	m.velocidad_max = casco.velocidad_max
	m.giro_grados_s = casco.giro_grados_s
	m.aceleracion = casco.velocidad_max / maxf(casco.segundos_a_velocidad_max, 0.1)
	var arm := ArmamentoNave.de(nave_)
	if arm:
		# Los motores del diseño cambian la velocidad y, con ella, la aceleración.
		var empuje := arm.diseno.mejora(&"mult_velocidad") if arm.diseno else 1.0
		m.velocidad_max *= empuje
		m.aceleracion *= empuje
		m.radio = arm.radio_en_planta()
		m.largo = arm.caja.size.z
		m.ancho = arm.caja.size.x
	m.tamano = float(casco.tonelaje) * 1e6 + casco.masa_toneladas
	nave_.set_meta(META, m)
	nave_.add_to_group(GRUPO)
	nave_.add_child(m)
	m._destino = nave_.global_position
	return m


## Fracción de la velocidad máxima a la que va ahora (marcha o sobremarcha, con
## lo que frene la escarcha).
func factor() -> float:
	return (SOBREMARCHA if sobremarcha else marcha) * agilidad


## Enciende o apaga la sobremarcha. Devuelve false si está recalentado.
func poner_sobremarcha(si: bool) -> bool:
	if si and recalentado:
		return false
	sobremarcha = si
	return true


## En sigilo el sonar pasivo enemigo no la oye: va a la marcha de sigilo (o
## más lenta) y ya ha frenado hasta ella.
func en_sigilo() -> bool:
	return not sobremarcha and marcha <= GrupoFlota.SIGILO + 0.001 \
			and absf(velocidad) <= velocidad_max * GrupoFlota.SIGILO * 1.1


func _calentar(delta: float) -> void:
	if sobremarcha:
		# Solo se calienta mientras empuja; parada con la sobremarcha puesta
		# ni se calienta ni se enfría.
		if absf(velocidad) > 1.0:
			calor += delta
		if calor >= CALOR_MAX:
			calor = CALOR_MAX
			sobremarcha = false
			recalentado = true
	else:
		calor = maxf(calor - delta * ENFRIADO, 0.0)
		if recalentado and calor <= 0.0:
			recalentado = false


## El motor de una nave, o null si no lleva.
static func de(n: Node) -> MotorNave:
	return n.get_meta(META) if n != null and n.has_meta(META) else null


## Ir a `punto` y, al llegar, girar hasta mirar a `rumbo` (radianes, como
## rotation.y; NAN = como llegue).
func ir_a(punto: Vector3, rumbo := NAN) -> void:
	_ruta = PackedVector3Array()
	_destino = punto
	_vel_destino = Vector3.ZERO
	_rumbo = rumbo
	_activo = true


## Ir siguiendo una ruta (de RutasMapa) y, al final, mirar a `rumbo`.
func ir_por(ruta: PackedVector3Array, rumbo := NAN) -> void:
	if ruta.size() <= 1:
		ir_a(ruta[0] if ruta.size() == 1 else nave.global_position, rumbo)
		return
	_ruta = ruta
	_tramo = 1
	_destino = ruta[ruta.size() - 1]
	_vel_destino = Vector3.ZERO
	_rumbo = rumbo
	_activo = true


## Mantenerse en un punto que se mueve a `vel` (un puesto de formación).
func seguir(punto: Vector3, vel: Vector3, rumbo := NAN) -> void:
	_ruta = PackedVector3Array()
	_destino = punto
	_vel_destino = vel
	_rumbo = rumbo
	_activo = true


func parar() -> void:
	_activo = false
	_ruta = PackedVector3Array()


func destino() -> Vector3:
	return _destino


## Lo que le queda de ruta (vacío si va directa).
func ruta_pendiente() -> PackedVector3Array:
	return _ruta.slice(_tramo) if not _ruta.is_empty() else PackedVector3Array()


## Metros que necesita libres a cada lado para pasar (para RutasMapa).
func holgura() -> float:
	return ancho * 0.5 + MARGEN_ROCA


## Distancia en planta hasta el destino.
func falta() -> float:
	var d := _destino - nave.global_position
	d.y = 0.0
	return d.length()


func proa() -> Vector3:
	var p := -nave.global_basis.z
	p.y = 0.0
	return p.normalized()


## Distancia entre dos puntos vista desde arriba (sin la altura).
static func distancia_plana(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Centro de esas naves por sus posiciones.
static func centro_de(lista: Array[MotorNave]) -> Vector3:
	var c := Vector3.ZERO
	for m in lista:
		c += m.nave.global_position
	return c / maxf(lista.size(), 1)


## La nave de `lista` que se ve más cerca de `pos` (píxeles), o null si ninguna
## está a menos de `margen`.
static func mas_cercana_en_pantalla(lista: Array[MotorNave], camara: Camera3D, pos: Vector2, margen: float) -> MotorNave:
	var mejor: MotorNave = null
	for m in lista:
		var d := camara.unproject_position(m.nave.global_position).distance_to(pos)
		if d < margen:
			margen = d
			mejor = m
	return mejor


## rotation.y que hace mirar la proa (−Z) hacia `dir`.
static func rumbo_de(dir: Vector3) -> float:
	return atan2(-dir.x, -dir.z)


## Hacia dónde mira la proa con ese rumbo (rotation.y).
static func dir_de(rumbo: float) -> Vector3:
	return Vector3(-sin(rumbo), 0.0, -cos(rumbo))


func _physics_process(delta: float) -> void:
	paso(delta)


## Un paso de simulación (las pruebas lo llaman a mano).
func paso(delta: float) -> void:
	_calentar(delta)
	var arm := ArmamentoNave.de(nave)
	agilidad = arm.agilidad("popa") if arm else 1.0
	var pos := nave.global_position
	# Con ruta: apunta al siguiente punto y pasa al otro al acercarse.
	var punto := _destino
	var intermedio := false
	if not _ruta.is_empty():
		while _tramo < _ruta.size() - 1 and distancia_plana(pos, _ruta[_tramo]) < maxf(largo * 0.5, 30.0):
			_tramo += 1
		punto = _ruta[_tramo]
		intermedio = _tramo < _ruta.size() - 1
	var hacia := punto - pos
	hacia.y = 0.0
	var d := hacia.length()
	var hacia_fin := _destino - pos
	hacia_fin.y = 0.0
	var d_fin := hacia_fin.length()
	var querida := Vector3.ZERO
	if _activo:
		# Velocidad del puesto más una corrección hacia él; al acercarse a un
		# destino quieto, la que deja frenar a tiempo.
		querida = _vel_destino + hacia * GANANCIA
		var tope := velocidad_max * factor()
		if intermedio:
			querida = hacia.normalized() * tope
		elif _vel_destino.length() < 0.5:
			tope = minf(tope, sqrt(2.0 * aceleracion * FRENO * maxf(d - LLEGADA * 0.5, 0.0)))
		querida = querida.limit_length(tope)
	querida += _apartarse()
	querida = _esquivar_roca(querida)
	var llegado := d_fin < LLEGADA and _vel_destino.length() < 0.5
	var objetivo_vel := 0.0
	var giro := 0.0
	_reversa_forzada = maxf(_reversa_forzada - delta, 0.0)
	if querida.length() > 0.6 and not (llegado and querida.length() < 2.0):
		var error := proa().signed_angle_to(querida, Vector3.UP)
		# Reversa: para un destino corto a su espalda (no merece dar la vuelta)
		# o para salir de un sitio donde la proa no cabe.
		var cerca := not intermedio and _vel_destino.length() < 0.5 and d < largo * 1.5 + 60.0
		if _en_reversa:
			_en_reversa = (cerca and absf(error) > deg_to_rad(80.0)) or _reversa_forzada > 0.0
		else:
			_en_reversa = (cerca and absf(error) > deg_to_rad(120.0)) or _reversa_forzada > 0.0
		if _en_reversa:
			var error_popa := (-proa()).signed_angle_to(querida, Vector3.UP)
			giro = error_popa
			objetivo_vel = -minf(querida.length(), velocidad_max * REVERSA) * clampf(cos(error_popa), 0.3, 1.0)
		else:
			giro = error
			# Con el destino de lado o detrás, avanza poco y gira: describe un
			# arco corto en vez de dar vueltas alrededor del punto.
			var radio_giro := maxf(velocidad, 1.0) / deg_to_rad(giro_grados_s)
			var avance := clampf(cos(error), 0.25, 1.0)
			if absf(error) > PI / 3.0 and d < radio_giro * 2.0:
				avance = 0.0
			objetivo_vel = querida.length() * avance
	else:
		var quieta := _rumbo_quieta(delta)
		if not is_nan(quieta):
			_en_reversa = false
			giro = wrapf(quieta - nave.rotation.y, -PI, PI)
	var max_giro := deg_to_rad(giro_grados_s) * agilidad * delta
	var giro_paso := clampf(giro, -max_giro, max_giro)
	# No gira si con el giro la proa o la popa entran en la roca.
	if mapa and giro_paso != 0.0:
		var medio := proa() * largo * 0.5
		var girado := medio.rotated(Vector3.UP, giro_paso)
		var p0 := nave.global_position
		if (_libre(p0 + medio) and not _libre(p0 + girado)) or (_libre(p0 - medio) and not _libre(p0 - girado)):
			giro_paso = 0.0
	nave.rotate_y(giro_paso)
	var frena := absf(objetivo_vel) < absf(velocidad) or signf(objetivo_vel) * signf(velocidad) < 0.0
	var acel := aceleracion * (FRENO if frena else agilidad)
	velocidad = move_toward(velocidad, clampf(objetivo_vel, -velocidad_max * REVERSA, velocidad_max * maxf(factor(), 1.0)), acel * delta)
	var sentido := signf(velocidad)
	var siguiente := nave.global_position + proa() * velocidad * delta
	# No avanza si la proa (o la popa, marcha atrás) entra o sigue en la roca;
	# solo si la nave entera está mal colocada dentro de la roca la deja salir.
	if mapa and sentido != 0.0 and _libre(nave.global_position) and not _libre(siguiente + proa() * largo * 0.5 * sentido):
		velocidad = 0.0
		# Atascada de proa contra la roca: un poco de reversa para despegarse.
		if sentido > 0.0 and querida.length() > 1.0:
			_atascada += delta
			if _atascada > 0.7:
				_reversa_forzada = 2.0
				_atascada = 0.0
	else:
		nave.global_position = siguiente
		if sentido > 0.0:
			_atascada = 0.0
	_separar()
	_luces_motor()


## Hacia dónde mira la nave parada en su sitio: si dispara, en el ángulo que
## deja tirar a todas sus torretas; si no, el rumbo de la orden (NAN = como esté).
func _rumbo_quieta(delta: float) -> float:
	var ordenado := _rumbo if _activo else NAN
	_t_rumbo_tiro -= delta
	if _t_rumbo_tiro <= 0.0:
		_t_rumbo_tiro = 0.25
		var arm := ArmamentoNave.de(nave)
		_rumbo_tiro = arm.rumbo_de_tiro(nave.rotation.y if is_nan(ordenado) else ordenado) if arm else NAN
	return ordenado if is_nan(_rumbo_tiro) else _rumbo_tiro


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


## ¿Puede el casco de `m` estar a menos de `margen`? Descarta las lejanas con
## una resta (cada casco cabe en un círculo de radio largo/2), sin calcular la
## distancia exacta entre cascos.
func _puede_estar_a(m: MotorNave, margen: float) -> bool:
	var p := nave.global_position
	var q := m.nave.global_position
	var r := (maxf(largo, ancho) + maxf(m.largo, m.ancho)) * 0.5 + margen + 0.1
	return Vector2(p.x - q.x, p.z - q.z).length_squared() < r * r


## Empuje para no acercarse demasiado a las naves cercanas (de cualquier bando).
func _apartarse() -> Vector3:
	var empuje := Vector3.ZERO
	var margen := 8.0 + ancho
	for m in _otras():
		if not _puede_estar_a(m, margen):
			continue
		var h := holgura_con(m)
		if h.holgura < margen:
			empuje += (h.dir as Vector3) * (margen - float(h.holgura)) * 0.8
	return empuje.limit_length(velocidad_max * 0.5)


## Si aun así se tocan, se separan: la más pequeña cede más.
func _separar() -> void:
	for m in _otras():
		if not _puede_estar_a(m, 0.0):
			continue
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
	var f := 0.35 + 0.65 * absf(velocidad) / maxf(velocidad_max, 0.1)
	if absf(f - _toberas) > 0.05:
		_toberas = f
		LucesNave.fijar(nave, LucesNave.GRUPO_TOBERAS, f)
