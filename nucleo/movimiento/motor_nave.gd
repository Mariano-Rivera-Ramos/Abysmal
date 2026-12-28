## Movimiento de una nave en el plano de batalla. La nave solo va de proa o de
## popa, igual de rápido (no derrapa): para ir a un sitio pone hacia él el extremo
## que menos giro le cuesta, acelera y frena como un barco.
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
## Giro que tiene que ahorrar para cambiar entre ir de proa e ir de popa (radianes):
## lo que cuesta frenar y arrancar al revés, y que no dude entre los dos.
const CAMBIO_SENTIDO := PI / 6.0
## Metros que corre la punta entre dos comprobaciones de si cabe el giro.
const PASO_CABE := 2.0
## Al esquivar la roca, lo que pesa apartarse del desvío que ya llevaba, frente a desviarse.
const PESO_ESQUIVE := 0.5
## Al girar en marcha no baja de esta fracción de su velocidad.
const PASO_EN_GIRO := 0.25
## Una orden que se desvía esto de la anterior va a otro lado (radianes).
const OTRA_DIRECCION := PI / 4.0
## Para despegarse de la roca retrocede a esta fracción de su velocidad máxima, al
## menos DESPEGUE_MIN segundos y hasta que le quepa el giro (DESPEGUE_MAX como mucho).
const DESPEGUE := 0.3
const DESPEGUE_MIN := 2.0
const DESPEGUE_MAX := 16.0
## Con roca por todos lados gira casi parada (m/s).
const VELOCIDAD_TAPADA := 1.0
## Metros de agua que quiere tener libres a cada costado al buscar ruta.
const MARGEN_ROCA := 10.0
## Metros de agua que deja una nave con las demás, además de su ancho.
const MARGEN_NAVES := 8.0
## Segundos por delante con los que cuenta al apartarse de una nave que se le acerca.
const PREVER := 1.5
## Casi parada, segundos que mantiene ir de proa o de popa antes de cambiar otra vez.
const SENTIDO_MIN := 1.0
## Las chicas rodean a las grandes de su bando a esta distancia del casco (m)...
const MARGEN_RODEO := 16.0
## ...cuentan con lo que la grande va a avanzar en estos segundos...
const AVISO_PASO := 12.0
## ...y miran si se cruza en estos metros de camino.
const MIRA_RODEO := 250.0
## Los rodeos apuntan un poco más afuera de ese margen y dan el paso por libre un
## poco más adentro, para no entrar y salir del rodeo en cada fotograma.
const RODEO_FUERA := 1.05
const RODEO_DENTRO := 0.97
## Metros de rodeo que se perdonan por seguir hacia donde ya mira la proa (si no,
## dudaría entre dos lados iguales) y los que cuenta de más un lado con roca.
const PREMIO_RUMBO := 20.0
const CASTIGO_ROCA := 1000.0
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
## Velocidad de ahora hacia la proa, negativa si va de popa (m/s).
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
## 1 si va de proa, -1 si va de popa.
var _sentido := 1.0
## El sentido de cada tramo de la ruta, por su punto de llegada.
var _sentidos := PackedFloat32Array()
## Segundos que le quedan, como mucho, de despegarse de la roca, y hacia dónde.
var _despegue := 0.0
var _sentido_despegue := -1.0
## Si el giro no cabe ni retrocediendo, va con el otro extremo por delante (0 = no
## hace falta) hasta alejarse su largo de donde se atascó.
var _sentido_fijo := 0.0
var _sitio_fijo := Vector3.ZERO
## Hacia dónde la mandaba la orden con la que se atascó.
var _hacia_orden := Vector3.ZERO
var _atascada := 0.0
## Por dónde esquivaba la roca en el paso anterior (cero = no esquivaba).
var _esquive := Vector3.ZERO
## Puesto en su formación (0, la líder): entre naves iguales, la de número más alto cede.
var turno := 0
## Lo que está girando (rad/s) y lo que falta para poder cambiar de sentido (s).
var _omega := 0.0
var _t_sentido := 0.0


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


## Fracción de la velocidad máxima a la que va ahora (marcha o sobremarcha).
func factor() -> float:
	return SOBREMARCHA if sobremarcha else marcha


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
	if distancia_plana(punto, _destino) > LLEGADA:
		_salir_de_proa()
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
	if distancia_plana(ruta[ruta.size() - 1], _destino) > LLEGADA:
		_salir_de_proa()
	_ruta = ruta
	_tramo = 1
	_sentidos = planear_sentidos(ruta, nave.rotation.y, _sentido, rumbo)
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


## Orden nueva hacia `punto`. Si va a otro lado, olvida el atasco; si es la misma marcha
## corregida (perseguir a quien se mueve), sigue despegándose.
func orden_nueva(punto: Vector3) -> void:
	var hacia := punto - nave.global_position
	hacia.y = 0.0
	var atascada := _despegue > 0.0 or _atascada > 0.0 or _sentido_fijo != 0.0
	if atascada and _hacia_orden != Vector3.ZERO and hacia.angle_to(_hacia_orden) < OTRA_DIRECCION:
		return
	_hacia_orden = hacia
	_salir_de_proa()
	soltar_despegue()


## Una nave quieta no va ya de popa: en la duda, sale de proa.
func _salir_de_proa() -> void:
	if absf(velocidad) < 0.5:
		_sentido = 1.0


## Olvida el atasco en el que estuviera.
func soltar_despegue() -> void:
	_despegue = 0.0
	_atascada = 0.0
	_sentido_fijo = 0.0


## El giro no cabe retrocediendo: sale con el otro extremo por delante.
func _cambiar_de_extremo() -> void:
	_despegue = 0.0
	_sentido_fijo = _sentido_despegue
	_sitio_fijo = nave.global_position


func parar() -> void:
	soltar_despegue()
	_activo = false
	_vel_destino = Vector3.ZERO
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


## De esas naves (Node3D), la más cercana a `p` vista desde arriba, o null si ninguna está
## a menos de `alcance`.
static func mas_cercana(naves: Array, p: Vector3, alcance := INF) -> Node3D:
	var mejor: Node3D = null
	for n: Node3D in naves:
		var d := distancia_plana(p, n.global_position)
		if d < alcance:
			alcance = d
			mejor = n
	return mejor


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


## De proa (1) o de popa (-1): lo que pida menos giro para ir hacia el rumbo `hacia`
## y quedar mirando a `rumbo_fin` (NAN = como llegue). `actual`: cómo va ahora.
static func sentido_hacia(hacia: float, rumbo_ini: float, actual: float, rumbo_fin := NAN) -> float:
	var al_salir := absf(wrapf(hacia - rumbo_ini, -PI, PI))
	var al_llegar := PI * 0.5 if is_nan(rumbo_fin) else absf(wrapf(rumbo_fin - hacia, -PI, PI))
	# De popa, cada giro es media vuelta menos el que haría de proa.
	return -1.0 if al_salir + al_llegar - PI > CAMBIO_SENTIDO * 0.5 * actual else 1.0


## El sentido (1 de proa, -1 de popa) de cada tramo de `ruta`, por su punto de
## llegada (el 0 no se usa), con el menor giro en total desde `rumbo_ini` hasta
## `rumbo_fin` (NAN = como llegue). Puede cambiar en un recodo, como quien maniobra.
static func planear_sentidos(ruta: PackedVector3Array, rumbo_ini: float, actual: float, rumbo_fin := NAN) -> PackedFloat32Array:
	# En cada posición, 0 es de proa y 1 de popa.
	var costes: Array[float] = [0.0, CAMBIO_SENTIDO]
	if actual < 0.0:
		costes.reverse()
	var rumbos: Array[float] = [rumbo_ini, rumbo_ini]
	var previos: Array[PackedInt32Array] = [PackedInt32Array([0, 1])]
	for k in range(1, ruta.size()):
		var previo := PackedInt32Array([0, 1])
		if distancia_plana(ruta[k - 1], ruta[k]) > 0.1:
			var hacia := rumbo_de(ruta[k] - ruta[k - 1])
			var nuevos: Array[float] = [INF, INF]
			for a in 2:
				for de_ in 2:
					# El cambio antes del primer tramo ya está en `costes`.
					if k == 1 and de_ != a:
						continue
					var coste := costes[de_] + absf(wrapf(hacia + PI * a - rumbos[de_], -PI, PI)) + (CAMBIO_SENTIDO if de_ != a else 0.0)
					if coste < nuevos[a]:
						nuevos[a] = coste
						previo[a] = de_
			costes = nuevos
			rumbos = [hacia, hacia + PI]
		previos.append(previo)
	if not is_nan(rumbo_fin):
		for a in 2:
			costes[a] += absf(wrapf(rumbo_fin - rumbos[a], -PI, PI))
	var elegido := 1 if costes[1] < costes[0] else 0
	var sentidos := PackedFloat32Array()
	sentidos.resize(ruta.size())
	for k in range(ruta.size() - 1, -1, -1):
		sentidos[k] = -1.0 if elegido == 1 else 1.0
		elegido = previos[k][elegido]
	return sentidos


func _physics_process(delta: float) -> void:
	paso(delta)


## Un paso de simulación (las pruebas lo llaman a mano).
func paso(delta: float) -> void:
	_calentar(delta)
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
	var otras := _otras()
	querida = _rodear(querida, punto if _activo else pos, otras)
	if not _activo and querida != Vector3.ZERO:
		# Parada y sin órdenes: se aparta y luego vuelve a donde estaba.
		ir_a(pos, nave.rotation.y)
	var cerca := _cercanas(otras)
	querida += _apartarse(cerca)
	querida = _esquivar_roca(querida)
	var llegado := d_fin < LLEGADA and _vel_destino.length() < 0.5
	var objetivo_vel := 0.0
	var giro := 0.0
	if _despegue > 0.0:
		_despegue -= delta
		if _despegue <= 0.0:
			_cambiar_de_extremo()
	_t_sentido -= delta
	if _sentido_fijo != 0.0 and distancia_plana(pos, _sitio_fijo) > largo:
		_sentido_fijo = 0.0
	if querida.length() > 0.6 and not (llegado and querida.length() < 2.0):
		if _sentido_fijo != 0.0:
			_sentido = _sentido_fijo
		elif intermedio:
			_sentido = _sentidos[_tramo]
		else:
			var nuevo := sentido_hacia(rumbo_de(querida), nave.rotation.y, _sentido, _rumbo if _activo else NAN)
			if nuevo != _sentido and (_t_sentido <= 0.0 or absf(velocidad) > 2.0):
				_sentido = nuevo
				_t_sentido = SENTIDO_MIN
		giro = (proa() * _sentido).signed_angle_to(querida, Vector3.UP)
		# Con el destino de lado, avanza poco y gira: describe un arco corto en
		# vez de dar vueltas alrededor del punto.
		var radio_giro := maxf(absf(velocidad), 1.0) / deg_to_rad(giro_grados_s)
		var avance := clampf(cos(giro), PASO_EN_GIRO, 1.0)
		if absf(giro) > PI / 3.0 and d < radio_giro * 2.0:
			avance = 0.0
		objetivo_vel = querida.length() * avance * _sentido
		if _despegue > 0.0:
			if _despegue < DESPEGUE_MAX - DESPEGUE_MIN and _cabe_girar(giro):
				_despegue = 0.0
			else:
				objetivo_vel = _sentido_despegue * velocidad_max * DESPEGUE
	else:
		# Con una orden conserva el sentido: si la empujan un poco en su sitio, no duda.
		if not _activo:
			_sentido = 1.0
		var quieta := _rumbo_quieta(delta)
		if not is_nan(quieta):
			giro = wrapf(quieta - nave.rotation.y, -PI, PI)
	# Sin energía el motor no empuja ni gobierna: la nave se va parando.
	var arm := ArmamentoNave.de(nave)
	var a_oscuras := arm != null and arm.sin_energia()
	if a_oscuras:
		giro = 0.0
		objetivo_vel = 0.0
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
	_omega = giro_paso / maxf(delta, 0.0001)
	var frena := absf(objetivo_vel) < absf(velocidad) or signf(objetivo_vel) * signf(velocidad) < 0.0
	var acel := aceleracion * (FRENO if frena and not a_oscuras else 1.0)
	var limite := velocidad_max * maxf(factor(), 1.0)
	velocidad = move_toward(velocidad, clampf(objetivo_vel, -limite, limite), acel * delta)
	var sentido := signf(velocidad)
	var siguiente := nave.global_position + proa() * velocidad * delta
	# No avanza si la proa (o la popa, marcha atrás) entra o sigue en la roca;
	# solo si la nave entera está mal colocada dentro de la roca la deja salir.
	if mapa and sentido != 0.0 and _libre(nave.global_position) and not _libre(siguiente + proa() * largo * 0.5 * sentido):
		velocidad = 0.0
		# Atascada contra la roca: retrocede hasta que quepa el giro.
		if _despegue > 0.0:
			if sentido == _sentido_despegue:
				_cambiar_de_extremo()
		elif sentido == _sentido and querida.length() > VELOCIDAD_TAPADA * 0.9:
			_atascada += delta
			if _atascada > 0.7:
				_despegue = DESPEGUE_MAX
				_sentido_despegue = -sentido
				_atascada = 0.0
	else:
		nave.global_position = siguiente
		if sentido == _sentido:
			_atascada = 0.0
	_separar(cerca)
	_luces_motor(a_oscuras)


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
## apartarse de la otra nave. `mio` y `suyo`: los puntos más cercanos de cada eje.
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
	return {"holgura": d - grueso() - otra.grueso(), "dir": lejos.normalized() if lejos.length() > 0.01 else Vector3.RIGHT, "mio": cerca[0], "suyo": cerca[1]}


## Velocidad de ese punto del casco: la de avance más la del giro (la punta barre).
func _velocidad_en(p: Vector3) -> Vector3:
	var r := p - nave.global_position
	return proa() * velocidad + Vector3(_omega * r.z, 0.0, -_omega * r.x)


## Las demás naves de su mundo 3D: la práctica del glosario tiene el suyo, y puede
## estar abierta sobre una batalla.
func _otras() -> Array[MotorNave]:
	var lista: Array[MotorNave] = []
	if not is_inside_tree():
		return lista
	var mundo := nave.get_world_3d()
	for n: Node3D in get_tree().get_nodes_in_group(GRUPO):
		if n != nave and not n.is_queued_for_deletion() and n.get_world_3d() == mundo:
			lista.append(de(n))
	return lista


## Las que pueden acabar tan cerca que haya que apartarse o separarse de ellas. Se mira una
## vez por paso; las demás, casi todas, ya no se vuelven a mirar.
func _cercanas(otras: Array[MotorNave]) -> Array[MotorNave]:
	var lista: Array[MotorNave] = []
	var p := nave.global_position
	var fijo := maxf(largo, ancho) * 0.5 + MARGEN_NAVES + ancho + 5.0 + (absf(velocidad) + absf(_omega) * largo * 0.5) * PREVER
	for m in otras:
		var q := m.nave.global_position
		var alcance := fijo + maxf(m.largo, m.ancho) * 0.5 + (absf(m.velocidad) + absf(m._omega) * m.largo * 0.5) * PREVER
		var x := p.x - q.x
		var z := p.z - q.z
		if x * x + z * z < alcance * alcance:
			lista.append(m)
	return lista


## ¿Puede el casco de `m` estar a menos de `margen`? Descarta las lejanas con
## una resta (cada casco cabe en un círculo de radio largo/2), sin calcular la
## distancia exacta entre cascos.
func _puede_estar_a(m: MotorNave, margen: float) -> bool:
	var p := nave.global_position
	var q := m.nave.global_position
	var r := (maxf(largo, ancho) + maxf(m.largo, m.ancho)) * 0.5 + margen + 0.1
	return Vector2(p.x - q.x, p.z - q.z).length_squared() < r * r


func _es_de_mi_bando(m: MotorNave) -> bool:
	var mia := ArmamentoNave.de(nave)
	var suya := ArmamentoNave.de(m.nave)
	return mia == null or suya == null or mia.bando == suya.bando


## ¿Tiene `m` que quitarse del camino de esta nave? Las chicas ceden el paso a las
## grandes de su bando, y las grandes no se desvían ni frenan por ellas.
func _me_cede_el_paso(m: MotorNave) -> bool:
	return (m.tamano < tamano or (turno < m.turno and m.tamano == tamano)) and _es_de_mi_bando(m)


## La velocidad que lleva a `hasta` sin cruzarse con las naves más grandes de su
## bando: si una está en medio la rodea por el lado más corto, y si le viene encima
## se aparta hacia un costado.
func _rodear(querida: Vector3, hasta: Vector3, otras: Array[MotorNave]) -> Vector3:
	var pos := Vector3(nave.global_position.x, 0.0, nave.global_position.z)
	hasta.y = 0.0
	var cerca := INF
	var meta := hasta
	var popa_m := Vector3.ZERO
	var proa_m := Vector3.ZERO
	var radio_m := 0.0
	var tapa := false
	var corre := _vel_destino.length()
	for m in otras:
		# Lo barato primero: esto se mira en cada paso con cada pareja de naves.
		if m.tamano < tamano or (m.tamano == tamano and m.turno >= turno):
			continue
		if distancia_plana(pos, m.nave.global_position) > m.grueso() + (largo + m.largo) * 0.5 + MARGEN_RODEO + (absf(m.velocidad) + corre) * AVISO_PASO + MIRA_RODEO:
			continue
		if not m._me_cede_el_paso(self):
			continue
		# La grande, estirada por delante con lo que avanzará respecto a `hasta`.
		var marcha_m := m.proa() * (1.0 if m.velocidad >= 0.0 else -1.0)
		var avance := maxf(absf(m.velocidad) - _vel_destino.dot(marcha_m), 0.0) * AVISO_PASO
		# Junto a una grande quieta, la que no tiene órdenes se queda donde la pusieron.
		if not _activo and avance <= 0.0:
			continue
		var r := m.grueso() + largo * 0.5 + MARGEN_RODEO
		if distancia_plana(pos, m.nave.global_position) > r + m.largo * 0.5 + avance + MIRA_RODEO:
			continue
		var centro_m := Vector3(m.nave.global_position.x, 0.0, m.nave.global_position.z)
		var medio := marcha_m * maxf(m.largo - m.ancho, 0.0) * 0.5
		var a := centro_m - medio
		var b := centro_m + medio + marcha_m * avance
		# Si la grande tapa el destino, vale el borde más cercano a un costado.
		var meta_m := hasta
		var del_eje := distancia_plana(hasta, Geometry3D.get_closest_point_to_segment(hasta, a, b))
		if del_eje < r:
			var lado := marcha_m.cross(Vector3.UP)
			if ((pos if del_eje < 0.5 else hasta) - centro_m).dot(lado) < 0.0:
				lado = -lado
			meta_m = hasta + lado * (r * RODEO_FUERA - absf((hasta - centro_m).dot(lado)))
		var camino := Geometry3D.get_closest_points_between_segments(pos, pos + (meta_m - pos).limit_length(MIRA_RODEO), a, b)
		var estorba := distancia_plana(camino[0], camino[1]) < r * RODEO_DENTRO
		if not estorba and del_eje >= r:
			continue
		var d := distancia_plana(pos, Geometry3D.get_closest_point_to_segment(pos, a, b))
		if d < cerca:
			cerca = d
			meta = meta_m
			popa_m = a
			proa_m = b
			radio_m = r
			tapa = estorba
	if cerca == INF:
		return querida
	var tope := velocidad_max * factor()
	var fuera := pos - Geometry3D.get_closest_point_to_segment(pos, popa_m, proa_m)
	if not tapa or (cerca < radio_m and fuera.dot(meta - pos) > 0.0):
		return (_vel_destino + (meta - pos) * GANANCIA).limit_length(tope)
	var rumbo_rodeo := _contorno(pos, meta, popa_m, proa_m, radio_m * RODEO_FUERA)
	if cerca < radio_m and cerca > 0.01:
		rumbo_rodeo += fuera / cerca * (1.0 - cerca / radio_m)
	return rumbo_rodeo.normalized() * tope


## Hacia dónde sale el camino más corto de `pos` a `meta` que rodea el casco de popa a
## proa a `r` metros de su eje. Mide entero el rodeo por cada lado: con una medida
## aproximada los dos lados se turnan como el más corto y la nave no avanza.
func _contorno(pos: Vector3, meta: Vector3, popa_m: Vector3, proa_m: Vector3, r: float) -> Vector3:
	var eje := (proa_m - popa_m).normalized() if proa_m.distance_to(popa_m) > 0.01 else Vector3.FORWARD
	# El casco con los extremos redondos, en puntos.
	var puntos := PackedVector3Array()
	for i in 5:
		var arco := eje.rotated(Vector3.UP, PI * (0.5 + 0.25 * i)) * r
		puntos.append(popa_m + arco)
		puntos.append(proa_m - arco)
	var inicio := _fuera_del_casco(pos, popa_m, proa_m, r)
	var fin := _fuera_del_casco(meta, popa_m, proa_m, r)
	puntos.append(fin)
	var delante := proa() * _sentido
	var hilos: Array[PackedVector3Array] = []
	var costes := PackedFloat32Array()
	for s: float in [1.0, -1.0]:
		# Un hilo tenso por ese lado: de cada punto, al que deja a los demás dentro.
		var hilo := PackedVector3Array([inicio])
		var p := inicio
		var largo_rodeo := 0.0
		for paso_hilo in puntos.size():
			var sig := p
			for q in puntos:
				if q.distance_to(p) < 0.5:
					continue
				if sig == p or (sig - p).cross(q - p).y * s > 0.0:
					sig = q
			largo_rodeo += sig.distance_to(p)
			p = sig
			hilo.append(p)
			if sig == fin:
				break
		hilos.append(hilo)
		costes.append(largo_rodeo - PREMIO_RUMBO * (hilo[1] - inicio).normalized().dot(delante))
	# Buscar roca cuesta: si el lado más corto está libre, el otro no se mira.
	var corto := 0 if costes[0] <= costes[1] else 1
	var otro := 1 - corto
	if _corta_roca(hilos[corto]) and (costes[otro] < costes[corto] + CASTIGO_ROCA and not _corta_roca(hilos[otro])):
		corto = otro
	return (hilos[corto][1] - inicio).normalized()


## ¿Corta la roca algún tramo de `hilo`? No basta con mirar la salida.
func _corta_roca(hilo: PackedVector3Array) -> bool:
	if mapa == null:
		return false
	for i in range(1, hilo.size()):
		var tramo := hilo[i].distance_to(hilo[i - 1])
		if tramo > 0.5 and _rayo_libre(hilo[i - 1], (hilo[i] - hilo[i - 1]) / tramo, tramo) < tramo:
			return true
	return false


## `p`, o si está a menos de `r` metros del eje del casco, el borde más cercano.
static func _fuera_del_casco(p: Vector3, popa_m: Vector3, proa_m: Vector3, r: float) -> Vector3:
	var en_eje := Geometry3D.get_closest_point_to_segment(p, popa_m, proa_m)
	var d := p - en_eje
	if d.length() >= r:
		return p
	if d.length() < 0.01:
		d = (proa_m - popa_m).cross(Vector3.UP) if proa_m.distance_to(popa_m) > 0.01 else Vector3.RIGHT
	return en_eje + d.normalized() * (r + 0.01)


## Empuje para no acercarse demasiado a las naves cercanas (de cualquier bando).
func _apartarse(otras: Array[MotorNave]) -> Vector3:
	var empuje := Vector3.ZERO
	var margen := MARGEN_NAVES + ancho
	var barro := absf(velocidad) + absf(_omega) * largo * 0.5
	for m in otras:
		var barrido := barro + absf(m.velocidad) + absf(m._omega) * m.largo * 0.5
		if not _puede_estar_a(m, margen + barrido * PREVER) or _me_cede_el_paso(m):
			continue
		var h := holgura_con(m)
		var relativa := m._velocidad_en(h.suyo) - _velocidad_en(h.mio)
		# Lo que quedará entre los dos cascos si siguen acercándose así.
		var quedara: float = h.holgura - maxf(relativa.dot(h.dir), 0.0) * PREVER
		if quedara < margen:
			empuje += (h.dir as Vector3) * (margen - quedara) * 0.8
	return empuje.limit_length(velocidad_max * 0.5)


## Si aun así se tocan, se separan: la más pequeña cede más, y todo si la otra es
## una grande de su bando.
func _separar(otras: Array[MotorNave]) -> void:
	for m in otras:
		if not _puede_estar_a(m, 0.0) or _me_cede_el_paso(m):
			continue
		var h := holgura_con(m)
		if h.holgura < 0.0:
			var parte := 1.0 if m._me_cede_el_paso(self) else m.tamano / maxf(m.tamano + tamano, 1.0)
			var mover: Vector3 = (h.dir as Vector3) * -float(h.holgura) * parte
			if mapa == null or _libre(nave.global_position + mover):
				nave.global_position += mover


## ¿Puede girar `giro` radianes en el sitio sin que la proa ni la popa toquen roca?
func _cabe_girar(giro: float) -> bool:
	var medio := proa() * largo * 0.5
	var pasos := ceili(absf(giro) * largo * 0.5 / PASO_CABE)
	for i in range(1, pasos + 1):
		var girado := medio.rotated(Vector3.UP, giro * i / pasos)
		if not (_libre(nave.global_position + girado) and _libre(nave.global_position - girado)):
			return false
	return true


func _libre(p: Vector3) -> bool:
	return mapa == null or mapa.es_navegable(p)


## Antenas: si delante hay roca, busca el rumbo libre más parecido al que quería
## y frena según lo cerca que esté la roca.
func _esquivar_roca(querida: Vector3) -> Vector3:
	if mapa == null or querida.length() < 0.1:
		_esquive = Vector3.ZERO
		return querida
	var alcance := largo * 0.5 + maxf(absf(velocidad), 5.0) * 3.0
	var pos := nave.global_position
	var dir := querida.normalized()
	if _rayo_libre(pos, dir, alcance) >= alcance:
		_esquive = Vector3.ZERO
		return querida
	# El desvío más corto, con ventaja para el que ya llevaba: si no, dos salidas
	# parecidas se turnan y la nave cambia de sentido sin avanzar.
	var mejor := INF
	var elegida := Vector3.ZERO
	for grados in [20, -20, 40, -40, 65, -65, 90, -90, 120, -120, 150, -150]:
		var otra := dir.rotated(Vector3.UP, deg_to_rad(grados))
		var coste := absf(deg_to_rad(grados))
		if _esquive != Vector3.ZERO:
			coste += otra.angle_to(_esquive) * PESO_ESQUIVE
		if coste < mejor and _rayo_libre(pos, otra, alcance) >= alcance:
			mejor = coste
			elegida = otra
	_esquive = elegida
	if elegida != Vector3.ZERO:
		return elegida * querida.length()
	# Todo tapado: gira hacia el lado más abierto casi parada.
	var izq := _rayo_libre(pos, dir.rotated(Vector3.UP, PI / 2), alcance)
	var der := _rayo_libre(pos, dir.rotated(Vector3.UP, -PI / 2), alcance)
	return dir.rotated(Vector3.UP, PI / 2 if izq > der else -PI / 2) * VELOCIDAD_TAPADA


## Metros libres de roca desde `desde` en la dirección `dir`, hasta `alcance`.
func _rayo_libre(desde: Vector3, dir: Vector3, alcance: float) -> float:
	# En agua abierta no hace falta mirar punto a punto.
	if RutasMapa.de(mapa).agua_segura(desde) > alcance + ancho * 0.5:
		return alcance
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
func _luces_motor(a_oscuras: bool) -> void:
	var f := 0.0 if a_oscuras else 0.35 + 0.65 * absf(velocidad) / maxf(velocidad_max, 0.1)
	if absf(f - _toberas) > 0.05:
		_toberas = f
		LucesNave.fijar(nave, LucesNave.GRUPO_TOBERAS, f)
