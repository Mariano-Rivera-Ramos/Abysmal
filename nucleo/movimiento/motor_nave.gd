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
## Al girar en marcha no baja de esta fracción de su velocidad.
const PASO_EN_GIRO := 0.25
## Una orden que se desvía esto de la anterior va a otro lado (radianes).
const OTRA_DIRECCION := PI / 4.0
## Para despegarse de la roca retrocede a esta fracción de su velocidad máxima, al
## menos DESPEGUE_MIN segundos y hasta que le quepa el giro (DESPEGUE_MAX como mucho).
const DESPEGUE := 0.3
const DESPEGUE_MIN := 2.0
const DESPEGUE_MAX := 16.0
## Metros de agua que quiere tener libres a cada costado al buscar ruta.
const MARGEN_ROCA := 10.0
## Casi parada, segundos que mantiene ir de proa o de popa antes de cambiar otra vez.
const SENTIDO_MIN := 1.0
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
## La velocidad con la que quiere pasar por su destino (m/s); cero si se queda en él.
var vel_destino := Vector3.ZERO
var _rumbo := NAN
## Rumbo de tiro (ArmamentoNave.rumbo_de_tiro) y segundos hasta recalcularlo.
var _rumbo_tiro := NAN
var _t_rumbo_tiro := 0.0
## Tiene un destino al que ir.
var activo := false
var _toberas := -1.0
var _ruta := PackedVector3Array()
var _tramo := 0
## 1 si va de proa, -1 si va de popa.
var sentido := 1.0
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
var esquive := EsquiveNave.new(self)
## Puesto en su formación (0, la líder): entre naves iguales, la de número más alto cede.
var turno := 0
## Lo que está girando (rad/s) y lo que falta para poder cambiar de sentido (s).
var omega := 0.0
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
	vel_destino = Vector3.ZERO
	_rumbo = rumbo
	activo = true


## Ir siguiendo una ruta (de RutasMapa) y, al final, mirar a `rumbo`.
func ir_por(ruta: PackedVector3Array, rumbo := NAN) -> void:
	if ruta.size() <= 1:
		ir_a(ruta[0] if ruta.size() == 1 else nave.global_position, rumbo)
		return
	if distancia_plana(ruta[ruta.size() - 1], _destino) > LLEGADA:
		_salir_de_proa()
	_ruta = ruta
	_tramo = 1
	_sentidos = planear_sentidos(ruta, nave.rotation.y, sentido, rumbo)
	_destino = ruta[ruta.size() - 1]
	vel_destino = Vector3.ZERO
	_rumbo = rumbo
	activo = true


## Mantenerse en un punto que se mueve a `vel` (un puesto de formación).
func seguir(punto: Vector3, vel: Vector3, rumbo := NAN) -> void:
	_ruta = PackedVector3Array()
	_destino = punto
	vel_destino = vel
	_rumbo = rumbo
	activo = true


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
		sentido = 1.0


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
	activo = false
	vel_destino = Vector3.ZERO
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
	if activo:
		# Velocidad del puesto más una corrección hacia él; al acercarse a un
		# destino quieto, la que deja frenar a tiempo.
		querida = vel_destino + hacia * GANANCIA
		var tope := velocidad_max * factor()
		if intermedio:
			querida = hacia.normalized() * tope
		elif vel_destino.length() < 0.5:
			tope = minf(tope, sqrt(2.0 * aceleracion * FRENO * maxf(d - LLEGADA * 0.5, 0.0)))
		querida = querida.limit_length(tope)
	var otras := esquive.otras()
	querida = esquive.rodear(querida, punto if activo else pos, otras)
	if not activo and querida != Vector3.ZERO:
		# Parada y sin órdenes: se aparta y luego vuelve a donde estaba.
		ir_a(pos, nave.rotation.y)
	var cerca := esquive.cercanas(otras)
	querida += esquive.apartarse(cerca)
	querida = esquive.esquivar_roca(querida)
	var llegado := d_fin < LLEGADA and vel_destino.length() < 0.5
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
			sentido = _sentido_fijo
		elif intermedio:
			sentido = _sentidos[_tramo]
		else:
			var nuevo := sentido_hacia(rumbo_de(querida), nave.rotation.y, sentido, _rumbo if activo else NAN)
			if nuevo != sentido and (_t_sentido <= 0.0 or absf(velocidad) > 2.0):
				sentido = nuevo
				_t_sentido = SENTIDO_MIN
		giro = (proa() * sentido).signed_angle_to(querida, Vector3.UP)
		# Con el destino de lado, avanza poco y gira: describe un arco corto en
		# vez de dar vueltas alrededor del punto.
		var radio_giro := maxf(absf(velocidad), 1.0) / deg_to_rad(giro_grados_s)
		var avance := clampf(cos(giro), PASO_EN_GIRO, 1.0)
		if absf(giro) > PI / 3.0 and d < radio_giro * 2.0:
			avance = 0.0
		objetivo_vel = querida.length() * avance * sentido
		if _despegue > 0.0:
			if _despegue < DESPEGUE_MAX - DESPEGUE_MIN and esquive.cabe_girar(giro):
				_despegue = 0.0
			else:
				objetivo_vel = _sentido_despegue * velocidad_max * DESPEGUE
	else:
		# Con una orden conserva el sentido: si la empujan un poco en su sitio, no duda.
		if not activo:
			sentido = 1.0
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
		if (libre(p0 + medio) and not libre(p0 + girado)) or (libre(p0 - medio) and not libre(p0 - girado)):
			giro_paso = 0.0
	nave.rotate_y(giro_paso)
	omega = giro_paso / maxf(delta, 0.0001)
	var frena := absf(objetivo_vel) < absf(velocidad) or signf(objetivo_vel) * signf(velocidad) < 0.0
	var acel := aceleracion * (FRENO if frena and not a_oscuras else 1.0)
	var limite := velocidad_max * maxf(factor(), 1.0)
	velocidad = move_toward(velocidad, clampf(objetivo_vel, -limite, limite), acel * delta)
	var hacia_donde := signf(velocidad)
	var siguiente := nave.global_position + proa() * velocidad * delta
	# No avanza si la proa (o la popa, marcha atrás) entra o sigue en la roca;
	# solo si la nave entera está mal colocada dentro de la roca la deja salir.
	if mapa and hacia_donde != 0.0 and libre(nave.global_position) and not libre(siguiente + proa() * largo * 0.5 * hacia_donde):
		velocidad = 0.0
		# Atascada contra la roca: retrocede hasta que quepa el giro.
		if _despegue > 0.0:
			if hacia_donde == _sentido_despegue:
				_cambiar_de_extremo()
		elif hacia_donde == sentido and querida.length() > EsquiveNave.VELOCIDAD_TAPADA * 0.9:
			_atascada += delta
			if _atascada > 0.7:
				_despegue = DESPEGUE_MAX
				_sentido_despegue = -hacia_donde
				_atascada = 0.0
	else:
		nave.global_position = siguiente
		if hacia_donde == sentido:
			_atascada = 0.0
	esquive.separar(cerca)
	_luces_motor(a_oscuras)


## Hacia dónde mira la nave parada en su sitio: si dispara, en el ángulo que
## deja tirar a todas sus torretas; si no, el rumbo de la orden (NAN = como esté).
func _rumbo_quieta(delta: float) -> float:
	var ordenado := _rumbo if activo else NAN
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
func velocidad_en(p: Vector3) -> Vector3:
	var r := p - nave.global_position
	return proa() * velocidad + Vector3(omega * r.z, 0.0, -omega * r.x)


func libre(p: Vector3) -> bool:
	return mapa == null or mapa.es_navegable(p)


## Las toberas brillan con el empuje.
func _luces_motor(a_oscuras: bool) -> void:
	var f := 0.0 if a_oscuras else 0.35 + 0.65 * absf(velocidad) / maxf(velocidad_max, 0.1)
	if absf(f - _toberas) > 0.05:
		_toberas = f
		LucesNave.fijar(nave, LucesNave.GRUPO_TOBERAS, f)
