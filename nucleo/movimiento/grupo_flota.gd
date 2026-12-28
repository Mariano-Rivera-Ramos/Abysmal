## Un grupo de naves que se mueve en formación.
##
## La formación tiene un centro que avanza a la velocidad de la nave más lenta
## (un poco menos, para que todas puedan seguirla); si el destino queda detrás,
## retrocede entera sin dar la vuelta. La más grande (`motores[0]`) es la líder: va en
## el centro, y en los recodos el rumbo gira con ella, sin pararse a esperar a las de
## fuera. Las demás giran por su cuenta y aceleran o frenan hacia su puesto. El centro
## afloja si alguna se queda muy atrás, salvo por las rápidas, que lo alcanzan en marcha.
##
## Las naves toman su puesto de camino: al salir una orden los puestos ya miran hacia
## la marcha y ninguna se aleja de su sitio final para colocarse (`_hacia_el_final`).
##
## Uso:
##   var g := GrupoFlota.new()
##   add_child(g)
##   g.formar(motores, FormacionFlota.Tipo.ESCOLTA, 160.0)
##   g.mover_a(punto)            # rumbo final = el de la marcha (o el contrario, si retrocede)
##   g.mover_a(punto, rumbo)     # rumbo final elegido (radianes, como rotation.y)
##   g.encolar(punto)            # otra orden más, al terminar las que tiene (Mayús)
##   g.mover_a(punto, NAN, GrupoFlota.SIGILO)  # en sigilo (clic); TODA = doble clic
##   g.poner_sobremarcha(true)                 # +30 % durante 20 s como mucho
class_name GrupoFlota
extends Node

## Naves que no tienen camino a su puesto: se quedan donde están.
signal sin_ruta(naves: Array[MotorNave])

const GRUPO := &"grupos_flota"

## Segundos entre dos rutas de una rezagada: si su puesto se ha movido y si no.
const REPASO := 2.0
const REPASO_QUIETA := 20.0

## Fracción de la velocidad de la más lenta a la que marcha la formación.
const MARCHA := 0.85
## Fracción del giro que se permite al centro, para que las de fuera lleguen.
const HOLGURA_GIRO := 0.7
## Las que corren al menos esto más que la formación la alcanzan sin que espere.
const ALCANZA := 1.5
## Camino a su puesto, cada nave avanza hacia su sitio final al menos a esta fracción
## de la velocidad de la formación (menos que ESPERA_MINIMA, para que esta la alcance)...
const AVANCE_MINIMO := 0.25
## ...y se corre de lado como mucho esto por cada metro que avanza.
const DE_LADO := 1.5
## Por mucho que se retrase una nave, el centro no baja de esta fracción.
const ESPERA_MINIMA := 0.3
## Metros a los que el centro da por pasado un recodo de su ruta.
const RECODO := 25.0
## Al girar en el sitio los puestos saltan como mucho esto; el resto lo giran al paso de
## la formación. De golpe, en media vuelta todas cruzarían por el centro a la vez.
const SALTO_EN_EL_SITIO := deg_to_rad(97.0)
## Si la formación cambia de rumbo más que esto, se reparten otra vez todos los puestos.
const MEDIA_VUELTA := deg_to_rad(95.0)
## Marchas: fracción de la velocidad máxima de cada nave. Un clic manda en
## sigilo (el sonar pasivo enemigo no la oye); doble clic, a toda máquina.
const SIGILO := 0.5
const TODA := 1.0
const NOMBRES_MARCHA := {SIGILO: "sigilo", TODA: "toda máquina"}

## Naves del grupo, de la más grande a la más chica (puesto 1, 2, 3…).
var motores: Array[MotorNave] = []
var tipo := FormacionFlota.Tipo.ESCOLTA
## Al formar sube, si hace falta, a la que piden las naves por su tamaño.
var separacion := 160.0
## true: marchan juntas en formación. false: cada una va a su puesto final por
## su cuenta y a su velocidad (las rápidas llegan antes).
var en_formacion := true

var centro := Vector3.ZERO
## rotation.y de la formación.
var rumbo := 0.0
var velocidad := 0.0
var destino := Vector3.ZERO
var rumbo_final := 0.0
var moviendo := false
## Marcha del grupo (SIGILO o TODA): la formación y cada nave van a esa fracción
## de su velocidad máxima.
var marcha := TODA
## Sobremarcha del grupo: todas a MotorNave.SOBREMARCHA hasta que una se
## recaliente (entonces se apaga para todas, para no romper la formación).
var sobremarcha := false

var _locales: Array[Vector3] = []
## Los puestos de babor van a estribor y al revés.
var _espejo := false
## Se fue alguna nave: los puestos ya no son los de la formación entera.
var _con_hueco := false
var _vel_max := 10.0
var _acel := 1.0
var _giro_max := 0.5
## Lo que gira la líder: en marcha los puestos giran con ella, no con la de más afuera.
var _giro_lider := 0.5
## Rumbo que sigue a `rumbo` al paso de la formación: lo que `rumbo` le lleva es lo que
## los puestos han saltado y las naves aún no han recuperado.
var _rumbo_lento := 0.0
var _giro_actual := 0.0
## Segundos esperando a naves que no llegan a su puesto (por ejemplo, tapado por roca).
var _esperando := 0.0
## Puestos del último paso (ya corridos fuera de la roca).
var _ultimos: Array[Vector3] = []
var _ruta_centro := PackedVector3Array()
var _correcciones: Array[Vector3] = []
var _t_ajuste := 0.0
## Centro y rumbo (en la y) con los que se calcularon las correcciones.
var _sitio_ajuste := Vector3.INF
var _clave_finales := []
var _finales: Array[Vector3] = []
var _tramo_centro := 1
## Hacia dónde avanzaba el centro en el último paso.
var _avance := Vector3.ZERO
## La formación va de proa (1) o de popa (-1), ahora y en cada tramo de la ruta.
var _sentido := 1.0
var _sentidos := PackedFloat32Array()
## Órdenes en cola, por orden: {destino, rumbo, ruta (del centro), sentidos, puestos}.
## Cuando el grupo termina una, sale la siguiente.
var cola: Array[Dictionary] = []
var _atascado := 0.0
## Camino de cada nave en la orden actual (en formación), ya rodeando la roca.
var _planes: Array[PackedVector3Array] = []
## Naves que se han quedado atrás tras la roca: van por su propia ruta hasta su
## puesto y vuelven a la formación al alcanzarlo. {nave: [segundos desde que se midió su
## ruta, el puesto al que iba]}.
var _rezagadas := {}
## Para ver si una nave se acerca a su puesto: {nave: [mejor distancia, segundos sin mejorar]}.
var _progreso := {}


func _enter_tree() -> void:
	add_to_group(GRUPO)


static func ordenar_por_tamano(lista: Array[MotorNave]) -> Array[MotorNave]:
	var copia := lista.duplicate()
	copia.sort_custom(func(a: MotorNave, b: MotorNave) -> bool: return a.tamano > b.tamano)
	return copia


## El grupo de `grupos` que tiene exactamente esas naves, o null.
static func exacto(grupos: Array[GrupoFlota], naves: Array[MotorNave]) -> GrupoFlota:
	for g in grupos:
		if g.motores.size() == naves.size() and naves.all(func(m: MotorNave) -> bool: return m in g.motores):
			return g
	return null


## Saca las naves de los `grupos` y borra los que se quedan vacíos, menos `fijo`.
static func sacar(naves: Array[MotorNave], grupos: Array[GrupoFlota], fijo: GrupoFlota = null) -> void:
	for g: GrupoFlota in grupos.duplicate():
		for m in naves:
			g.quitar(m)
		if g != fijo and g.motores.is_empty():
			grupos.erase(g)
			g.queue_free()


## Forma las naves alrededor de la más grande, que no se mueve, mirando hacia
## donde mira ella.
func formar(lista: Array[MotorNave], tipo_: FormacionFlota.Tipo, separacion_: float) -> void:
	motores = ordenar_por_tamano(lista)
	tipo = tipo_
	separacion = separacion_
	# Sobremarcha solo si todas la llevan; si no, se apaga para todas.
	sobremarcha = not motores.is_empty() and motores.all(func(m): return m.sobremarcha)
	if not sobremarcha:
		for m in motores:
			m.sobremarcha = false
	if not motores.is_empty():
		rumbo = motores[0].nave.rotation.y
		rumbo_final = rumbo
		_rumbo_lento = rumbo
		_centrar_en_la_mayor()
	velocidad = 0.0
	moviendo = false
	_recalcular()


## Cambia de formación sobre la marcha o, si está quieto, alrededor de la nave más
## grande.
func cambiar(tipo_: FormacionFlota.Tipo, separacion_: float) -> void:
	_quitar_hundidas()
	if not motores.is_empty() and not ocupado():
		_centrar_en_la_mayor()
	# Vuelven a repartirse por tamaño, que una media vuelta pudo cambiar.
	motores = ordenar_por_tamano(motores)
	tipo = tipo_
	separacion = separacion_
	_recalcular()
	if not en_formacion:
		_mandar_libres()


## Manda el grupo a `punto`. Antes busca ruta para cada nave según su tamaño:
## las que no caben por ningún camino se quedan donde están, salen del grupo y
## se devuelven (para avisar al jugador). Las demás van.
func mover_a(punto: Vector3, rumbo_ := NAN, marcha_ := NAN) -> Array[MotorNave]:
	if not is_nan(marcha_):
		poner_marcha(marcha_)
	var avance := punto - centro
	avance.y = 0.0
	if not moviendo:
		_sentido = 1.0
	if is_nan(rumbo_):
		rumbo_ = _rumbo_de_marcha(avance, rumbo, _sentido)
	destino = Vector3(punto.x, centro.y, punto.z)
	rumbo_final = rumbo_
	if en_formacion:
		var cambia := _rehacer_formacion() if absf(wrapf(rumbo_final - rumbo, -PI, PI)) > MEDIA_VUELTA else _repartir(destino, rumbo_final)
		if cambia:
			_rehacer_cola()
	var sin_ruta_: Array[MotorNave] = []
	var rutas_naves := {}
	_ruta_centro = PackedVector3Array()
	var mapa := _mapa()
	if mapa:
		var rutas := RutasMapa.de(mapa)
		# Dos vueltas: si alguna queda fuera, junto a la roca los puestos de las
		# demás pueden cambiar.
		for vuelta in 2:
			var finales := puestos_mundo(destino, rumbo_final)
			var fuera: Array[MotorNave] = []
			for i in motores.size():
				var m := motores[i]
				var r := rutas.ruta(m.nave.global_position, finales[i], m.holgura())
				if r.is_empty():
					fuera.append(m)
				else:
					rutas_naves[m] = r
			for m in fuera:
				m.parar()
				sin_ruta_.append(m)
				quitar(m)
			if fuera.is_empty():
				break
		if not motores.is_empty():
			var holgura_max := 0.0
			for m in motores:
				holgura_max = maxf(holgura_max, m.holgura())
			_ruta_centro = rutas.ruta(centro, destino, holgura_max)
	_tramo_centro = 1
	var camino := PackedVector3Array([centro, destino]) if _ruta_centro.size() < 2 else _ruta_centro
	_sentidos = MotorNave.planear_sentidos(camino, rumbo, _sentido, rumbo_final)
	if en_formacion:
		_encarar(camino)
	_planes.clear()
	if mapa and not _ruta_centro.is_empty() and en_formacion:
		var finales := puestos_mundo(destino, rumbo_final)
		var ruta_c := _ruta_centro.duplicate()
		ruta_c[0] = centro
		for i in motores.size():
			_planes.append(_plan_nave(i, ruta_c, _sentidos, motores[i].nave.global_position, finales[i]))
	_progreso.clear()
	for m in motores:
		m.orden_nueva(destino)
		if _rezagadas.has(m):
			_rezagadas[m][0] = INF  # la orden nueva pide ruta ya
	moviendo = not motores.is_empty()
	if motores.is_empty():
		pass
	elif not en_formacion or (mapa and _ruta_centro.is_empty()):
		# Sin camino para la formación entera: cada una por su ruta.
		_mandar_libres(rutas_naves)
	if not sin_ruta_.is_empty():
		sin_ruta.emit(sin_ruta_)
	return sin_ruta_


## Pone los puestos mirando ya hacia la salida de `camino` (o como van a acabar, si
## no da tiempo a más), para que las naves vayan a donde la formación va a estar y no
## a donde está.
func _encarar(camino: PackedVector3Array) -> void:
	# Los primeros puntos pueden estar encima del centro: no dicen hacia dónde sale.
	var k := 1
	while k < camino.size() - 1 and MotorNave.distancia_plana(centro, camino[k]) < RECODO:
		k += 1
	var salida := camino[k] - centro
	salida.y = 0.0
	# Lo que llevaba en otra dirección no sirve para esta.
	velocidad *= maxf(_avance.dot(salida.normalized()), 0.0)
	_sentido = _sentidos[k]
	var de_marcha := MotorNave.rumbo_de(salida * _sentido)
	var sin_recodos := k == camino.size() - 1
	if sin_recodos and salida.length() <= _metros_de_giro(de_marcha):
		var giro := wrapf(rumbo_final - rumbo, -PI, PI)
		# Al repetir la orden, solo lo que quede del salto anterior.
		var saltado := maxf(wrapf(rumbo - _rumbo_lento, -PI, PI) * signf(giro), 0.0)
		var salto := maxf(SALTO_EN_EL_SITIO - saltado, 0.0)
		var corto := wrapf(rumbo + clampf(giro, -salto, salto), -PI, PI)
		# Si repartidos otra vez ya están cerca de como acaban, van derechas.
		rumbo = rumbo_final if _lejos_de(rumbo_final) <= _lejos_de(corto) else corto
	else:
		rumbo = de_marcha


## Lo que suman las naves hasta sus puestos si la formación mirara a `rumbo_`.
func _lejos_de(rumbo_: float) -> float:
	var suma := 0.0
	var puestos := _crudos(centro, rumbo_)
	for i in motores.size():
		suma += MotorNave.distancia_plana(motores[i].nave.global_position, puestos[i])
	return suma


## Metros antes del destino en los que la formación, si va mirando a `desde`, empieza a
## girar hacia su rumbo final para llegar ya colocada.
func _metros_de_giro(desde: float) -> float:
	var segundos := absf(wrapf(rumbo_final - desde, -PI, PI)) / maxf(_giro_max, 0.001)
	return maxf(separacion * 0.5, _vel_max * segundos)


## Rumbo con el que llega una marcha sin rumbo pedido: el del avance o, si queda
## detrás de `antes` y se hace de popa, el contrario.
static func _rumbo_de_marcha(avance: Vector3, antes: float, sentido: float) -> float:
	if avance.length() <= 1.0:
		return antes
	var hacia := MotorNave.rumbo_de(avance)
	return hacia if MotorNave.sentido_hacia(hacia, antes, sentido) > 0.0 else wrapf(hacia + PI, -PI, PI)


## Una orden más al final de la cola. Si el grupo no está haciendo nada, sale
## ya (y devuelve las naves que no caben, como mover_a).
func encolar(punto: Vector3, rumbo_ := NAN, marcha_ := NAN) -> Array[MotorNave]:
	if not ocupado() and cola.is_empty():
		return mover_a(punto, rumbo_, marcha_)
	var desde: Vector3 = destino if cola.is_empty() else cola[-1].destino
	var dest := Vector3(punto.x, centro.y, punto.z)
	var avance := dest - desde
	avance.y = 0.0
	var antes: float = rumbo_final if cola.is_empty() else cola[-1].rumbo
	if is_nan(rumbo_):
		rumbo_ = _rumbo_de_marcha(avance, antes, 1.0)
	var orden := {"destino": dest, "rumbo": rumbo_, "marcha": marcha_}
	_preparar_orden(orden, desde, antes, puestos_finales() if cola.is_empty() else cola[-1].puestos)
	cola.append(orden)
	return []


## Ruta del centro y puestos de llegada de una orden en cola (para dibujarla).
## `rumbo_antes` y `antes`: el rumbo y los puestos de la orden anterior, de donde
## sale cada nave.
func _preparar_orden(orden: Dictionary, desde: Vector3, rumbo_antes: float, antes: Array) -> void:
	var ruta := PackedVector3Array([desde, orden.destino])
	var mapa := _mapa()
	if mapa:
		var r := RutasMapa.de(mapa).ruta(desde, orden.destino, _holgura_max())
		if r.size() > 1:
			r[r.size() - 1] = orden.destino
			ruta = r
	orden.ruta = ruta
	orden.sentidos = MotorNave.planear_sentidos(ruta, rumbo_antes, 1.0, orden.rumbo)
	orden.puestos = puestos_mundo(orden.destino, orden.rumbo)
	var planes: Array[PackedVector3Array] = []
	for i in motores.size():
		var de: Vector3 = antes[i] if i < antes.size() else desde
		planes.append(_plan_nave(i, ruta, orden.sentidos, de, orden.puestos[i]))
	orden.planes = planes


## Camino de la nave `i` desde `de` hasta `final` siguiendo la ruta del centro
## corrida a su puesto. Los recodos que caen en roca se quitan y los tramos que
## la cruzan se cambian por una ruta a su tamaño (así la línea no pisa roca).
func _plan_nave(i: int, ruta_c: PackedVector3Array, sentidos: PackedFloat32Array, de: Vector3, final: Vector3) -> PackedVector3Array:
	var bruto := PackedVector3Array([de])
	_trazo_por_puesto(bruto, ruta_c, sentidos, i, final)
	var mapa := _mapa()
	if mapa == null:
		return bruto
	var rutas := RutasMapa.de(mapa)
	var m := motores[i]
	var medio := m.ancho * 0.5
	var pts := PackedVector3Array([de])
	for k in range(1, bruto.size() - 1):
		if rutas.holgura_en(bruto[k]) >= medio:
			pts.append(bruto[k])
	pts.append(final)
	var plan := PackedVector3Array([de])
	for k in range(1, pts.size()):
		var a := pts[k - 1]
		var b := pts[k]
		if not _linea_cabe(rutas, a, b, medio):
			var r := rutas.ruta(a, b, m.holgura())
			if r.size() > 2:
				plan.append_array(r.slice(1, r.size() - 1))
		plan.append(b)
	return plan


static func _linea_cabe(rutas: RutasMapa, a: Vector3, b: Vector3, h: float) -> bool:
	var d := MotorNave.distancia_plana(a, b)
	var t := 0.0
	while t < d:
		if rutas.holgura_en(a.lerp(b, t / d)) < h:
			return false
		t += RutasMapa.CELDA
	return rutas.holgura_en(b) >= h or d < 1.0


func _holgura_max() -> float:
	var h := 0.0
	for m in motores:
		h = maxf(h, m.holgura())
	return h


## ¿Tiene todavía camino por delante? (la formación en marcha, o alguna nave
## yendo por su cuenta a su puesto).
func ocupado() -> bool:
	if moviendo:
		return true
	for m in motores:
		if not is_instance_valid(m):
			continue
		var por_su_cuenta := not en_formacion or not m.ruta_pendiente().is_empty()
		if por_su_cuenta and m.falta() > MotorNave.LLEGADA * 3.0:
			return true
	return false


## Camino que seguirá cada nave (en el orden de `motores`): lo que le queda de
## la orden actual y después el de cada orden en cola. En formación es la ruta
## del centro llevada al puesto de la nave (así se ve el tramo de cada una).
func trazos() -> Array[PackedVector3Array]:
	var res: Array[PackedVector3Array] = []
	var finales := puestos_finales()
	var ruta_c := ruta_pendiente() if en_formacion and moviendo else PackedVector3Array()
	# Los de `ruta_c`, que empieza en el centro.
	var sentidos := PackedFloat32Array([_sentido])
	sentidos.append_array(_sentidos.slice(_tramo_centro))
	for i in motores.size():
		var m := motores[i]
		var t := PackedVector3Array([m.nave.global_position])
		var pendiente := m.ruta_pendiente()
		if _rezagadas.has(m) and not pendiente.is_empty():
			t.append_array(pendiente)
			if moviendo:
				t.append(finales[i])
		elif ruta_c.size() > 1 and _planes.size() == motores.size():
			t.append_array(_resto_de(_planes[i], m.nave.global_position))
		elif ruta_c.size() > 1:
			_trazo_por_puesto(t, ruta_c, sentidos, i, finales[i])
		elif not pendiente.is_empty() and m.falta() > MotorNave.LLEGADA * 2.0:
			t.append_array(pendiente)
		elif ocupado() or m.falta() > MotorNave.LLEGADA * 2.0:
			t.append(m.destino())
		for orden in cola:
			if orden.has("planes") and orden.planes.size() == motores.size():
				var plan: PackedVector3Array = orden.planes[i]
				t.append_array(plan.slice(1))
			elif orden.puestos.size() == motores.size():
				_trazo_por_puesto(t, orden.ruta, orden.sentidos, i, orden.puestos[i])
		res.append(t)
	return res


## Lo que queda de `plan` desde el tramo más cercano a `p`.
static func _resto_de(plan: PackedVector3Array, p: Vector3) -> PackedVector3Array:
	var mejor := 0
	var mejor_d := INF
	for k in range(1, plan.size()):
		var q := Geometry3D.get_closest_point_to_segment(p, plan[k - 1], plan[k])
		var d := MotorNave.distancia_plana(q, p)
		if d < mejor_d:
			mejor_d = d
			mejor = k
	return plan.slice(mejor) if mejor > 0 else plan


## Añade a `t` los recodos de la ruta del centro, corridos al puesto `i` de la
## formación (girada en cada recodo a medio camino entre un tramo y el otro),
## y al final el puesto de llegada. `sentidos`: los de esa ruta.
func _trazo_por_puesto(t: PackedVector3Array, ruta_c: PackedVector3Array, sentidos: PackedFloat32Array, i: int, final: Vector3) -> void:
	for k in range(1, ruta_c.size() - 1):
		var a := ruta_c[k] - ruta_c[k - 1]
		var b := ruta_c[k + 1] - ruta_c[k]
		a.y = 0.0
		b.y = 0.0
		a = a.normalized() * sentidos[k]
		b = b.normalized() * sentidos[k + 1]
		var dir := a + b
		if dir.length() < 0.01:
			dir = b
		var q := ruta_c[k] + Basis(Vector3.UP, MotorNave.rumbo_de(dir)) * _locales[i]
		q.y = final.y
		t.append(q)
	t.append(final)


## Puesto de cada nave en el mundo, por orden (puesto 1 primero).
func puestos_mundo(en := centro, rumbo_ := rumbo) -> Array[Vector3]:
	var lista := _crudos(en, rumbo_)
	if _mapa() != null:
		ajustar_a_roca(lista, en, rumbo_, motores, _mapa())
	return lista


## Los puestos sin corregir por la roca.
func _crudos(en: Vector3, rumbo_: float) -> Array[Vector3]:
	var lista: Array[Vector3] = []
	var b := Basis(Vector3.UP, rumbo_)
	for i in motores.size():
		var p := en + b * _locales[i]
		p.y = motores[i].nave.global_position.y
		lista.append(p)
	return lista


## Los puestos de llegada (para dibujar las sombras). Se guardan mientras no
## cambie la orden, porque corregirlos por la roca cuesta.
func puestos_finales() -> Array[Vector3]:
	var clave := [destino, rumbo_final, tipo, separacion]
	if clave != _clave_finales or _finales.size() != motores.size():
		_clave_finales = clave
		_finales = puestos_mundo(destino, rumbo_final)
	return _finales


func _mapa() -> MapaAbismo:
	return motores[0].mapa if not motores.is_empty() and is_instance_valid(motores[0]) else null


## Los puestos que caen en roca se corren al hueco libre más cercano, del lado
## del centro de la formación y sin pisar otro puesto.
static func ajustar_a_roca(lista: Array[Vector3], en: Vector3, rumbo_: float, naves: Array[MotorNave], mapa: MapaAbismo) -> void:
	var rutas := RutasMapa.de(mapa)
	var ocupados: Array[int] = []
	var tapados: Array[int] = []
	for i in lista.size():
		if _cabe(rutas, mapa, lista[i], rumbo_, naves[i]):
			ocupados.append(i)
		else:
			tapados.append(i)
	if tapados.is_empty():
		return
	var centro_libre := rutas.holgura_en(en) > 0.0
	for i in tapados:
		var original := lista[i]
		var hacia_centro := en - original
		hacia_centro.y = 0.0
		var hallado: Variant = _buscar_hueco(rutas, mapa, original, hacia_centro, en if centro_libre else Vector3.INF, rumbo_, i, naves, lista, ocupados, 400.0)
		if hallado == null:
			# Sin hueco cerca de su puesto: el punto libre más cercano al centro
			# de la formación (así nunca se queda con un puesto imposible).
			hallado = _buscar_hueco(rutas, mapa, en, Vector3.ZERO, Vector3.INF, rumbo_, i, naves, lista, ocupados, 1000.0)
		if hallado != null:
			lista[i] = hallado
		ocupados.append(i)


## Anillos de 10 en 10 m alrededor de `desde`, primero hacia `preferida`.
## Con `ver_desde` finito, solo puntos que se ven en línea recta desde ahí.
static func _buscar_hueco(rutas: RutasMapa, mapa: MapaAbismo, desde: Vector3, preferida: Vector3, ver_desde: Vector3,
		rumbo_: float, i: int, naves: Array[MotorNave], lista: Array[Vector3], ocupados: Array[int], radio: float) -> Variant:
	# Direcciones del anillo: alrededor de la preferida (0, +1, −1, +2, −2…).
	var base := atan2(preferida.x, preferida.z) if preferida.length() > 1.0 else 0.0
	var angulos: Array[float] = []
	for k in [0, 1, 15, 2, 14, 3, 13, 4, 12, 5, 11, 6, 10, 7, 9, 8]:
		angulos.append(base + TAU * k / 16.0)
	var a_formacion := Basis(Vector3.UP, -rumbo_)
	var medidas := FormacionFlota.medidas_de(naves)
	var r := 10.0
	while r <= radio:
		for ang in angulos:
			var c := desde + Vector3(sin(ang), 0.0, cos(ang)) * r
			c.y = lista[i].y
			if not _cabe(rutas, mapa, c, rumbo_, naves[i]):
				continue
			if ver_desde != Vector3.INF and not _linea_libre(rutas, ver_desde, c):
				continue
			var choca := false
			for j in ocupados:
				if FormacionFlota.hueco(a_formacion * (c - lista[j]), medidas[i], medidas[j]) < FormacionFlota.hueco_minimo(medidas[i], medidas[j]):
					choca = true
					break
			if not choca:
				return c
		r += 10.0
	return null


## ¿Cabe el casco de la nave en ese punto, mirando a `rumbo_`? Primero lo
## barato (la distancia a la roca de la rejilla de rutas) y solo en la duda,
## punto por punto.
static func _cabe(rutas: RutasMapa, mapa: MapaAbismo, p: Vector3, rumbo_: float, m: MotorNave) -> bool:
	var h := rutas.holgura_en(p)
	if h >= m.largo * 0.5 + RutasMapa.CELDA:
		return true
	if h < m.ancho * 0.5:
		return false
	var proa := MotorNave.dir_de(rumbo_)
	var lado := proa.cross(Vector3.UP) * m.ancho * 0.5
	var medio := proa * m.largo * 0.5
	for q in [p, p + medio, p - medio, p + lado, p - lado]:
		if not mapa.es_navegable(q):
			return false
	return true


static func _linea_libre(rutas: RutasMapa, a: Vector3, b: Vector3) -> bool:
	var d := a.distance_to(b)
	var t := 0.0
	while t < d:
		if rutas.holgura_en(a.lerp(b, t / d)) <= 0.0:
			return false
		t += RutasMapa.CELDA
	return true


## Cada 0,2 s: la nave lejos de su puesto con roca en medio, o que lleva 6 s
## sin acercarse y casi parada, pasa a ir por su propia ruta; la que ya lo tiene a la vista
## y cerca vuelve a seguir la formación. La que va por delante, según la dirección
## `marcha_` del centro, no vuelve atrás por la roca: la formación ya la alcanza.
func _vigilar_rezagadas(marcha_: Vector3) -> void:
	var mapa := _mapa()
	if mapa == null or _ultimos.size() != motores.size():
		return
	var rutas := RutasMapa.de(mapa)
	for i in motores.size():
		var m := motores[i]
		var pos := m.nave.global_position
		var d := MotorNave.distancia_plana(_ultimos[i], pos)
		var lejos := separacion * 0.5 + m.largo * 0.5 + 20.0
		if _rezagadas.has(m):
			if d < lejos and _linea_cabe(rutas, pos, _ultimos[i], m.ancho * 0.5):
				_rezagadas.erase(m)
				_progreso.erase(m)
			continue
		var p: Array = _progreso.get(m, [d, 0.0])
		if d < p[0] - 5.0:
			p = [d, 0.0]
		else:
			p[1] += 0.2
		_progreso[m] = p
		# Sin acercarse durante 6 s y casi parada (no solo girando despacio).
		var atascada: bool = p[1] > 6.0 and absf(m.velocidad) < 2.0
		var delante := moviendo and (_ultimos[i] - pos).dot(marcha_) < 0.0
		if d > lejos and (atascada or (not delante and not _linea_cabe(rutas, pos, _ultimos[i], m.ancho * 0.5))):
			_rezagadas[m] = [INF, Vector3.INF]
			_progreso.erase(m)


## Cuánto va por detrás de su puesto, en la dirección `marcha_`, la más retrasada de
## las que no podrían alcanzar a la formación en marcha (m).
func _retraso(marcha_: Vector3) -> float:
	var peor := 0.0
	if _ultimos.size() == motores.size():
		for i in motores.size():
			var m := motores[i]
			if m.velocidad_max * m.factor() < _vel_max * ALCANZA:
				peor = maxf(peor, (_ultimos[i] - m.nave.global_position).dot(marcha_))
	return peor


## El punto al que va la nave `i` para tomar su puesto `p`, que se mueve a `v`, sin
## alejarse de `final`, su sitio de llegada: la que va por delante afloja y deja que la formación la
## alcance, y la que está a un lado se acerca en diagonal. `marcha_`: hacia dónde va
## el centro; `en_recodo`: aún no va derecho al destino.
func _hacia_el_final(i: int, p: Vector3, v: Vector3, final: Vector3, marcha_: Vector3, en_recodo: bool) -> Vector3:
	var pos := motores[i].nave.global_position
	var al_final := final - pos
	al_final.y = 0.0
	var falta := al_final.length()
	var dir := marcha_ if en_recodo else al_final / falta
	if _planes.size() == motores.size():
		# Con roca, por su camino, que ya la rodea.
		for q in _resto_de(_planes[i], pos):
			if MotorNave.distancia_plana(q, pos) > RECODO:
				dir = Vector3(q.x - pos.x, 0.0, q.z - pos.z).normalized()
				break
	# La velocidad que pediría MotorNave.paso para ir a `p`.
	var querida := v + (p - pos) * MotorNave.GANANCIA
	querida.y = 0.0
	var avance := querida.dot(dir)
	var de_lado := querida - dir * avance
	avance = maxf(avance, minf(_vel_max * AVANCE_MINIMO, falta * MotorNave.GANANCIA))
	querida = dir * avance + de_lado.limit_length(avance * DE_LADO)
	var punto := pos + (querida - v) / MotorNave.GANANCIA
	punto.y = p.y
	return punto


## Cuánto se ha alejado de su puesto la nave más desordenada (m).
func desorden(puestos: Array[Vector3] = []) -> float:
	var peor := 0.0
	if puestos.is_empty():
		puestos = _ultimos if _ultimos.size() == motores.size() else puestos_mundo()
	for i in motores.size():
		var d := motores[i].nave.global_position - puestos[i]
		d.y = 0.0
		peor = maxf(peor, d.length())
	return peor


## Lo que le queda de ruta al centro de la formación.
func ruta_pendiente() -> PackedVector3Array:
	if not moviendo or _ruta_centro.size() < 2:
		return PackedVector3Array([centro, destino]) if moviendo else PackedVector3Array()
	var r := PackedVector3Array([centro])
	r.append_array(_ruta_centro.slice(_tramo_centro))
	return r


## Saca una nave del grupo. Las demás no se mueven por ello: cada una conserva su
## puesto (queda el hueco), la orden que llevaba y las que tiene en cola. El hueco
## se cierra al volver a elegir formación o separación (`cambiar`).
func quitar(m: MotorNave) -> void:
	var i := motores.find(m)
	if i >= 0:
		_quitar_puesto(i)
		m.turno = 0
		_rezagadas.erase(m)
		_progreso.erase(m)
		_limites()


## Borra el puesto `i` de todas las listas que van en el orden de `motores`.
func _quitar_puesto(i: int) -> void:
	var n := motores.size()
	var listas: Array[Array] = [_locales, _ultimos, _correcciones, _planes, _finales]
	for orden in cola:
		listas.append(orden.puestos)
		listas.append(orden.planes)
	for lista in listas:
		if lista.size() == n:
			lista.remove_at(i)
	motores.remove_at(i)
	_con_hueco = true


## Las naves hundidas dejan su hueco, igual que las que salen con `quitar`.
func _quitar_hundidas() -> void:
	for i in range(motores.size() - 1, -1, -1):
		if not is_instance_valid(motores[i]):
			_quitar_puesto(i)
	for m in _rezagadas.keys():
		if not is_instance_valid(m):
			_rezagadas.erase(m)
	for m in _progreso.keys():
		if not is_instance_valid(m):
			_progreso.erase(m)
	_limites()


func _recalcular() -> void:
	motores.assign(motores.filter(func(m): return is_instance_valid(m)))
	_ultimos.clear()
	_correcciones.clear()
	_clave_finales = []
	_espejo = false
	_con_hueco = false
	_poner_puestos()
	_repartir(centro, rumbo)
	_limites()
	_planes.clear()
	for m in _rezagadas.keys():
		if not is_instance_valid(m) or not m in motores:
			_rezagadas.erase(m)
	_rehacer_cola()


## Los puestos de la formación para las naves en el orden en que están.
func _poner_puestos() -> void:
	var medidas := FormacionFlota.medidas_de(motores)
	separacion = maxf(separacion, FormacionFlota.separacion_minima(tipo, medidas))
	_locales = FormacionFlota.puestos(tipo, motores.size(), separacion, medidas)
	if _espejo:
		for i in _locales.size():
			_locales[i].x = -_locales[i].x


## En una media vuelta cada nave toma el puesto que le queda más cerca, sea de la talla
## que sea, menos la líder; y si así se mueven menos, la formación se pone en espejo.
## Devuelve si ha cambiado algo.
func _rehacer_formacion() -> bool:
	if _con_hueco:
		return _repartir(destino, rumbo_final)
	var antes := motores.duplicate()
	var espejo_antes := _espejo
	var separacion_antes := separacion
	var mejor := INF
	var orden: Array[MotorNave] = []
	var espejo := _espejo
	for otro: bool in [espejo_antes, not espejo_antes]:
		motores.assign(antes)
		_espejo = otro
		separacion = separacion_antes
		_poner_puestos()
		_repartir(centro, rumbo_final, true)
		_poner_puestos()
		var lejos := _lejos_de(rumbo_final)
		if lejos < mejor - 1.0:
			mejor = lejos
			orden = motores.duplicate()
			espejo = otro
	motores.assign(orden)
	_espejo = espejo
	separacion = separacion_antes
	_poner_puestos()
	_correcciones.clear()
	_ultimos.clear()
	_clave_finales = []
	_limites()
	return motores != antes or _espejo != espejo_antes


## Las órdenes en cola dependen de la formación, de cuántas son y de quién va en cada
## puesto.
func _rehacer_cola() -> void:
	var desde := destino
	var rumbo_antes := rumbo_final
	var antes: Array = puestos_finales() if not cola.is_empty() else []
	for orden in cola:
		_preparar_orden(orden, desde, rumbo_antes, antes)
		desde = orden.destino
		rumbo_antes = orden.rumbo
		antes = orden.puestos


## Entre naves iguales (o entre `todas`), cada una toma el puesto que le queda más a mano
## con la formación en `en` mirando a `rumbo_`, para que no se crucen. El puesto 1 no se cambia.
## Devuelve si alguna ha cambiado de puesto.
func _repartir(en: Vector3, rumbo_: float, todas := false) -> bool:
	var puestos := _crudos(en, rumbo_)
	var coste := func(m: MotorNave, i: int) -> float:
		return Vector2(m.nave.global_position.x - puestos[i].x, m.nave.global_position.z - puestos[i].z).length_squared()
	var alguna := false
	var cambio := true
	while cambio:
		cambio = false
		for i in range(1, motores.size()):
			for j in range(1, i):
				var a := motores[i]
				var b := motores[j]
				if (todas or a.tamano == b.tamano) and coste.call(a, j) + coste.call(b, i) < coste.call(a, i) + coste.call(b, j) - 1.0:
					motores[i] = b
					motores[j] = a
					cambio = true
					alguna = true
	for i in motores.size():
		motores[i].turno = i
	return alguna


## Cambia la marcha (SIGILO o TODA) sin tocar el destino ni las rutas.
func poner_marcha(f: float) -> void:
	marcha = f
	for m in motores:
		m.marcha = f
	_limites()


## Enciende o apaga la sobremarcha de todo el grupo. No se enciende si alguna
## nave tiene el motor recalentado (devuelve false).
func poner_sobremarcha(si: bool) -> bool:
	if si and motores.any(func(m): return m.recalentado):
		return false
	sobremarcha = si
	for m in motores:
		m.poner_sobremarcha(si)
	_limites()
	return true


## Calor del motor más caliente del grupo (0 a 1) y si alguno está recalentado.
func calor() -> float:
	var c := 0.0
	for m in motores:
		c = maxf(c, m.calor / MotorNave.CALOR_MAX)
	return c


func recalentado() -> bool:
	return motores.any(func(m): return m.recalentado)


## Velocidad, aceleración y giro de la formación: los de la nave más lenta, a la
## marcha del grupo.
func _limites() -> void:
	_vel_max = INF
	_acel = INF
	_giro_max = INF
	for i in motores.size():
		var m := motores[i]
		m.marcha = marcha
		m.turno = i
		var v := m.velocidad_max * m.factor()
		_vel_max = minf(_vel_max, v * MARCHA)
		_acel = minf(_acel, m.aceleracion)
		_giro_max = minf(_giro_max, deg_to_rad(m.giro_grados_s) * HOLGURA_GIRO)
		var r := Vector2(_locales[i].x, _locales[i].z).length() if i < _locales.size() else 0.0
		if r > 1.0:
			# Al girar la formación, las de fuera recorren más: que les alcance.
			_giro_max = minf(_giro_max, v * HOLGURA_GIRO / r)
	if motores.is_empty():
		_vel_max = 0.0
	# Si la líder se hundió o se fue, no hay ninguna en el centro con la que girar.
	var hay_lider := not motores.is_empty() and not _locales.is_empty() and Vector2(_locales[0].x, _locales[0].z).length() < 1.0
	_giro_lider = deg_to_rad(motores[0].giro_grados_s) if hay_lider else _giro_max


func _centrar_en_la_mayor() -> void:
	centro = motores[0].nave.global_position
	centro.y = 0.0
	destino = centro


func _mandar_libres(rutas_naves := {}) -> void:
	var finales := puestos_mundo(destino, rumbo_final)
	for i in motores.size():
		var m := motores[i]
		if rutas_naves.has(m):
			m.ir_por(rutas_naves[m], rumbo_final)
		else:
			m.ir_a(finales[i], rumbo_final)
	centro = destino
	rumbo = rumbo_final
	velocidad = 0.0
	moviendo = false
	_ruta_centro = PackedVector3Array()
	_ultimos.clear()
	_correcciones.clear()
	_planes.clear()
	_rezagadas.clear()


func _physics_process(delta: float) -> void:
	_vigilar_sobremarcha()
	paso(delta)
	atender_cola(delta)


## Si una nave se recalentó (su motor apagó la sobremarcha), se apaga para
## todo el grupo y la formación vuelve a la marcha que tenía.
func _vigilar_sobremarcha() -> void:
	if sobremarcha and motores.any(func(m): return is_instance_valid(m) and not m.sobremarcha):
		sobremarcha = false
		for m in motores:
			if is_instance_valid(m):
				m.sobremarcha = false
		_limites()


## Si el grupo terminó la orden que tenía, saca la siguiente de la cola.
func atender_cola(delta: float) -> void:
	if cola.is_empty() or motores.is_empty():
		_atascado = 0.0
		return
	# Si las que faltan llevan 4 s paradas (algo les tapa el puesto), se pasa
	# igual a la siguiente orden para que la cola no se quede colgada.
	var paradas := not moviendo and motores.all(func(m): return absf(m.velocidad) < 0.3)
	_atascado = _atascado + delta if paradas else 0.0
	if not ocupado() or _atascado > 4.0:
		_atascado = 0.0
		var orden: Dictionary = cola.pop_front()
		mover_a(orden.destino, orden.rumbo, orden.get("marcha", NAN))


func paso(delta: float) -> void:
	if motores.is_empty() or not en_formacion:
		return
	if motores.any(func(m): return not is_instance_valid(m)):
		_quitar_hundidas()
		if motores.is_empty():
			return
	# Con ruta, el centro va de punto en punto; el último es el destino.
	var punto := destino
	var intermedio := false
	if moviendo and _ruta_centro.size() > 1:
		while _tramo_centro < _ruta_centro.size() - 1 and MotorNave.distancia_plana(centro, _ruta_centro[_tramo_centro]) < RECODO:
			_tramo_centro += 1
		if _tramo_centro < _ruta_centro.size() - 1:
			punto = _ruta_centro[_tramo_centro]
			intermedio = true
	var hacia := punto - centro
	hacia.y = 0.0
	var d := hacia.length()
	_avance = hacia.normalized()
	# Lo que falta de verdad, para frenar a tiempo al final de la ruta.
	var queda := d
	if intermedio:
		var resto := PackedVector3Array([centro])
		resto.append_array(_ruta_centro.slice(_tramo_centro))
		resto[resto.size() - 1] = destino
		queda = RutasMapa.largo(resto)
	# Rumbo que busca la formación: el de la marcha (o el contrario, de popa)
	# mientras falta camino, el final al llegar.
	var buscado := rumbo_final
	var en_marcha := moviendo and (intermedio or queda > _metros_de_giro(MotorNave.rumbo_de(hacia * _sentido)))
	if en_marcha:
		if _sentido != _sentidos[_tramo_centro]:
			# Hay que parar para arrancar al revés.
			_sentido = -_sentido
			velocidad = 0.0
		buscado = MotorNave.rumbo_de(hacia * _sentido)
	var error := wrapf(buscado - rumbo, -PI, PI)
	# En marcha, al paso de la líder; al llegar, despacio, para acabar formadas.
	var giro_tope := _giro_lider if en_marcha else _giro_max
	_giro_actual = clampf(error / maxf(delta, 0.001), -giro_tope, giro_tope)
	rumbo = wrapf(rumbo + _giro_actual * delta, -PI, PI)
	_rumbo_lento = rotate_toward(_rumbo_lento, rumbo, _giro_max * delta)
	# Velocidad: esperar a las que no han llegado a su puesto, frenar al llegar
	# y aflojar en los recodos lo mismo que afloja la líder al girar.
	var objetivo := 0.0
	if moviendo:
		var espera := clampf(1.0 - (_retraso(hacia.normalized()) - separacion * 0.3) / separacion, ESPERA_MINIMA, 1.0)
		# Si una no puede llegar (roca en medio), a los 6 s se marcha sin ella.
		_esperando = _esperando + delta if espera <= ESPERA_MINIMA else 0.0
		if _esperando > 6.0:
			espera = 1.0
		var de_frente := clampf(cos(error), MotorNave.PASO_EN_GIRO, 1.0) if en_marcha else 1.0
		objetivo = minf(_vel_max, sqrt(2.0 * _acel * queda)) * espera * de_frente
	velocidad = move_toward(velocidad, objetivo, _acel * delta)
	if moviendo:
		if d > 0.01:
			centro += hacia / d * minf(velocidad * delta, d)
		if not intermedio and d < 0.5:
			centro = destino
			velocidad = 0.0
			moviendo = false
	var vel_centro := hacia.normalized() * velocidad if d > 0.01 else Vector3.ZERO
	var b := Basis(Vector3.UP, rumbo)
	# Corregir los puestos por la roca cuesta: se hace 5 veces por segundo y
	# entre medias se reutiliza la corrección sobre los puestos que se mueven.
	var crudos := _crudos(centro, rumbo)
	_t_ajuste -= delta
	if _t_ajuste <= 0.0 or _correcciones.size() != motores.size():
		_t_ajuste = 0.2
		# Con la formación quieta la corrección no cambia: así, si sale una nave,
		# las que están junto a la roca no saltan al sitio que deja libre.
		var sitio := Vector3(centro.x, rumbo, centro.z)
		if _correcciones.size() != motores.size() or not sitio.is_equal_approx(_sitio_ajuste):
			_sitio_ajuste = sitio
			_correcciones.clear()
			var ajustados := puestos_mundo()
			for i in motores.size():
				_correcciones.append(ajustados[i] - crudos[i])
		for i in motores.size():
			crudos[i] += _correcciones[i]
		_ultimos = crudos
		_vigilar_rezagadas(hacia)
	else:
		for i in motores.size():
			crudos[i] += _correcciones[i]
		_ultimos = crudos
	var finales := puestos_finales()
	for i in motores.size():
		var r := b * _locales[i]
		var p := _ultimos[i]
		# Velocidad del puesto: la del centro. Al girar para llegar, más la del giro
		# (ω × r); en un recodo no: cada una lo corta por su cuenta.
		var v := vel_centro
		if not en_marcha:
			v += Vector3(_giro_actual * r.z, 0.0, -_giro_actual * r.x)
		var m := motores[i]
		if _rezagadas.has(m):
			var repaso: Array = _rezagadas[m]
			repaso[0] += delta
			# Con el puesto quieto sigue la ruta que lleva: medirla otra vez a media
			# maniobra le cambiaba la proa por la popa y no salía de la roca.
			var movido := MotorNave.distancia_plana(p, repaso[1]) > MotorNave.LLEGADA
			if repaso[0] >= (REPASO if movido else REPASO_QUIETA):
				repaso[0] = 0.0
				repaso[1] = p
				var ruta := RutasMapa.de(_mapa()).ruta(m.nave.global_position, p, m.holgura())
				if ruta.size() > 1:
					m.ir_por(ruta, rumbo)
				else:
					m.ir_a(p, rumbo)
			continue
		if moviendo and MotorNave.distancia_plana(finales[i], m.nave.global_position) < MotorNave.LLEGADA + m.largo * 0.5:
			# Ya está en su sitio, o a un paso: espera ahí a las demás.
			m.seguir(finales[i], Vector3.ZERO, rumbo_final)
			continue
		if moviendo:
			p = _hacia_el_final(i, p, v, finales[i], hacia.normalized(), intermedio)
		m.seguir(p, v, rumbo)
