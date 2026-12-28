## Lo que hace una nave para no chocar: rodea a las grandes de su bando, se aparta de las
## que se le acercan, se separa de la que toca y busca paso junto a la roca. Lo usa
## MotorNave en cada paso.
class_name EsquiveNave
extends RefCounted

## Metros que corre la punta entre dos comprobaciones de si cabe el giro.
const PASO_CABE := 2.0
## Al esquivar la roca, lo que pesa apartarse del desvío que ya llevaba, frente a desviarse.
const PESO_ESQUIVE := 0.5
## Con roca por todos lados gira casi parada (m/s).
const VELOCIDAD_TAPADA := 1.0
## Metros de agua que deja una nave con las demás, además de su ancho.
const MARGEN_NAVES := 8.0
## Segundos por delante con los que cuenta al apartarse de una nave que se le acerca.
const PREVER := 1.5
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

var motor: MotorNave
## Por dónde esquivaba la roca en el paso anterior (cero = no esquivaba).
var _esquive := Vector3.ZERO


func _init(motor_: MotorNave) -> void:
	motor = motor_


## Las demás naves de su mundo 3D: la práctica del glosario tiene el suyo, y puede
## estar abierta sobre una batalla.
func otras() -> Array[MotorNave]:
	var lista: Array[MotorNave] = []
	if not motor.is_inside_tree():
		return lista
	var mundo := motor.nave.get_world_3d()
	for n: Node3D in motor.get_tree().get_nodes_in_group(MotorNave.GRUPO):
		if n != motor.nave and not n.is_queued_for_deletion() and n.get_world_3d() == mundo:
			lista.append(MotorNave.de(n))
	return lista


## Las que pueden acabar tan cerca que haya que apartarse o separarse de ellas. Se mira una
## vez por paso; las demás, casi todas, ya no se vuelven a mirar.
func cercanas(naves: Array[MotorNave]) -> Array[MotorNave]:
	var lista: Array[MotorNave] = []
	var p := motor.nave.global_position
	var fijo := maxf(motor.largo, motor.ancho) * 0.5 + MARGEN_NAVES + motor.ancho + 5.0 + (absf(motor.velocidad) + absf(motor.omega) * motor.largo * 0.5) * PREVER
	for m in naves:
		var q := m.nave.global_position
		var alcance := fijo + maxf(m.largo, m.ancho) * 0.5 + (absf(m.velocidad) + absf(m.omega) * m.largo * 0.5) * PREVER
		var x := p.x - q.x
		var z := p.z - q.z
		if x * x + z * z < alcance * alcance:
			lista.append(m)
	return lista


## ¿Puede el casco de `m` estar a menos de `margen`? Descarta las lejanas con
## una resta (cada casco cabe en un círculo de radio largo/2), sin calcular la
## distancia exacta entre cascos.
func puede_estar_a(m: MotorNave, margen: float) -> bool:
	var p := motor.nave.global_position
	var q := m.nave.global_position
	var r := (maxf(motor.largo, motor.ancho) + maxf(m.largo, m.ancho)) * 0.5 + margen + 0.1
	return Vector2(p.x - q.x, p.z - q.z).length_squared() < r * r


func _es_de_mi_bando(m: MotorNave) -> bool:
	var mia := ArmamentoNave.de(motor.nave)
	var suya := ArmamentoNave.de(m.nave)
	return mia == null or suya == null or mia.bando == suya.bando


## ¿Tiene `m` que quitarse del camino de esta nave? Las chicas ceden el paso a las
## grandes de su bando, y las grandes no se desvían ni frenan por ellas.
func me_cede_el_paso(m: MotorNave) -> bool:
	return (m.tamano < motor.tamano or (motor.turno < m.turno and m.tamano == motor.tamano)) and _es_de_mi_bando(m)


## La velocidad que lleva a `hasta` sin cruzarse con las naves más grandes de su
## bando: si una está en medio la rodea por el lado más corto, y si le viene encima
## se aparta hacia un costado.
func rodear(querida: Vector3, hasta: Vector3, naves: Array[MotorNave]) -> Vector3:
	var pos := Vector3(motor.nave.global_position.x, 0.0, motor.nave.global_position.z)
	hasta.y = 0.0
	var cerca := INF
	var meta := hasta
	var popa_m := Vector3.ZERO
	var proa_m := Vector3.ZERO
	var radio_m := 0.0
	var tapa := false
	var corre := motor.vel_destino.length()
	for m in naves:
		# Lo barato primero: esto se mira en cada paso con cada pareja de naves.
		if m.tamano < motor.tamano or (m.tamano == motor.tamano and m.turno >= motor.turno):
			continue
		if MotorNave.distancia_plana(pos, m.nave.global_position) > m.grueso() + (motor.largo + m.largo) * 0.5 + MARGEN_RODEO + (absf(m.velocidad) + corre) * AVISO_PASO + MIRA_RODEO:
			continue
		if not m.esquive.me_cede_el_paso(motor):
			continue
		# La grande, estirada por delante con lo que avanzará respecto a `hasta`.
		var marcha_m := m.proa() * (1.0 if m.velocidad >= 0.0 else -1.0)
		var avance := maxf(absf(m.velocidad) - motor.vel_destino.dot(marcha_m), 0.0) * AVISO_PASO
		# Junto a una grande quieta, la que no tiene órdenes se queda donde la pusieron.
		if not motor.activo and avance <= 0.0:
			continue
		var r := m.grueso() + motor.largo * 0.5 + MARGEN_RODEO
		if MotorNave.distancia_plana(pos, m.nave.global_position) > r + m.largo * 0.5 + avance + MIRA_RODEO:
			continue
		var centro_m := Vector3(m.nave.global_position.x, 0.0, m.nave.global_position.z)
		var medio := marcha_m * maxf(m.largo - m.ancho, 0.0) * 0.5
		var a := centro_m - medio
		var b := centro_m + medio + marcha_m * avance
		# Si la grande tapa el destino, vale el borde más cercano a un costado.
		var meta_m := hasta
		var del_eje := MotorNave.distancia_plana(hasta, Geometry3D.get_closest_point_to_segment(hasta, a, b))
		if del_eje < r:
			var lado := marcha_m.cross(Vector3.UP)
			if ((pos if del_eje < 0.5 else hasta) - centro_m).dot(lado) < 0.0:
				lado = -lado
			meta_m = hasta + lado * (r * RODEO_FUERA - absf((hasta - centro_m).dot(lado)))
		var camino := Geometry3D.get_closest_points_between_segments(pos, pos + (meta_m - pos).limit_length(MIRA_RODEO), a, b)
		var estorba := MotorNave.distancia_plana(camino[0], camino[1]) < r * RODEO_DENTRO
		if not estorba and del_eje >= r:
			continue
		var d := MotorNave.distancia_plana(pos, Geometry3D.get_closest_point_to_segment(pos, a, b))
		if d < cerca:
			cerca = d
			meta = meta_m
			popa_m = a
			proa_m = b
			radio_m = r
			tapa = estorba
	if cerca == INF:
		return querida
	var tope := motor.velocidad_max * motor.factor()
	var fuera := pos - Geometry3D.get_closest_point_to_segment(pos, popa_m, proa_m)
	if not tapa or (cerca < radio_m and fuera.dot(meta - pos) > 0.0):
		return (motor.vel_destino + (meta - pos) * MotorNave.GANANCIA).limit_length(tope)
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
	var delante := motor.proa() * motor.sentido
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
	if motor.mapa == null:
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
func apartarse(naves: Array[MotorNave]) -> Vector3:
	var empuje := Vector3.ZERO
	var margen := MARGEN_NAVES + motor.ancho
	var barro := absf(motor.velocidad) + absf(motor.omega) * motor.largo * 0.5
	for m in naves:
		var barrido := barro + absf(m.velocidad) + absf(m.omega) * m.largo * 0.5
		if not puede_estar_a(m, margen + barrido * PREVER) or me_cede_el_paso(m):
			continue
		var h := motor.holgura_con(m)
		var relativa := m.velocidad_en(h.suyo) - motor.velocidad_en(h.mio)
		# Lo que quedará entre los dos cascos si siguen acercándose así.
		var quedara: float = h.holgura - maxf(relativa.dot(h.dir), 0.0) * PREVER
		if quedara < margen:
			empuje += (h.dir as Vector3) * (margen - quedara) * 0.8
	return empuje.limit_length(motor.velocidad_max * 0.5)


## Si aun así se tocan, se separan: la más pequeña cede más, y todo si la otra es
## una grande de su bando.
func separar(naves: Array[MotorNave]) -> void:
	for m in naves:
		if not puede_estar_a(m, 0.0) or me_cede_el_paso(m):
			continue
		var h := motor.holgura_con(m)
		if h.holgura < 0.0:
			var parte := 1.0 if m.esquive.me_cede_el_paso(motor) else m.tamano / maxf(m.tamano + motor.tamano, 1.0)
			var mover: Vector3 = (h.dir as Vector3) * -float(h.holgura) * parte
			if motor.mapa == null or motor.libre(motor.nave.global_position + mover):
				motor.nave.global_position += mover


## ¿Puede girar `giro` radianes en el sitio sin que la proa ni la popa toquen roca?
func cabe_girar(giro: float) -> bool:
	var medio := motor.proa() * motor.largo * 0.5
	var pasos := ceili(absf(giro) * motor.largo * 0.5 / PASO_CABE)
	for i in range(1, pasos + 1):
		var girado := medio.rotated(Vector3.UP, giro * i / pasos)
		if not (motor.libre(motor.nave.global_position + girado) and motor.libre(motor.nave.global_position - girado)):
			return false
	return true


## Antenas: si delante hay roca, busca el rumbo libre más parecido al que quería
## y frena según lo cerca que esté la roca.
func esquivar_roca(querida: Vector3) -> Vector3:
	if motor.mapa == null or querida.length() < 0.1:
		_esquive = Vector3.ZERO
		return querida
	var alcance := motor.largo * 0.5 + maxf(absf(motor.velocidad), 5.0) * 3.0
	var pos := motor.nave.global_position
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
	if RutasMapa.de(motor.mapa).agua_segura(desde) > alcance + motor.ancho * 0.5:
		return alcance
	var paso := 10.0
	var d := paso
	while d <= alcance:
		var p := desde + dir * d
		# Se mira también a los costados del casco.
		var lado := dir.cross(Vector3.UP) * motor.ancho * 0.5
		if not (motor.libre(p) and motor.libre(p + lado) and motor.libre(p - lado)):
			return d - paso
		d += paso
	return alcance
