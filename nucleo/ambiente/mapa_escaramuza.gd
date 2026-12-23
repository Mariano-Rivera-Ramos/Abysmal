## Mapa de escaramuza: un trozo de fondo abisal generado a partir de una semilla,
## igual para los dos bandos, como los mapas de StarCraft. Tú sales al oeste y el
## enemigo al este. La misma semilla, simetría y tamaño dan siempre el mismo mapa.
##
## Todos llevan las mismas piezas, colocadas al azar en la mitad oeste (la otra
## mitad la pone MapaAbismo.simetria):
##   - una cresta delante de cada salida, con la entrada en medio y los costados
##     abiertos: el sitio donde se defiende
##   - algo en el centro que parte el mapa en varias rutas: una meseta con un
##     chasmo (atajo para naves pequeñas), un bosque de agujas o dos mesetas con
##     una sima en medio
##   - mesetas y agujas sueltas en los flancos, y una fumarola por bando
##
## Un mapa solo vale si por él pasa un Crisol de una salida a la otra por
## RUTAS_MIN caminos distintos o más. Si no, se prueba otro reparto.
##
## Lleva los nodos que esperan las escenas de batalla (Atmosfera y Relieve).
##
## Uso:
##   var m := MapaEscaramuza.crear(7, MapaAbismo.Simetria.GIRO, 4600.0)
##   add_child(m)            # aquí se genera el relieve de verdad
##   m.salida_propia, m.salida_enemiga, m.boceto, m.rutas
class_name MapaEscaramuza
extends Node3D

enum Centro { MESETA_CON_CHASMO, AGUJAS, DOS_MESETAS }

## Lado del mapa en metros.
const TAMANOS := {"Pequeño": 3600.0, "Mediano": 4600.0, "Grande": 5600.0}
const RUTAS_MIN := 2
## Hueco mínimo hasta la roca por el que se cuenta una ruta (cabe un Crisol).
const HOLGURA_RUTA := 50.0
## Metros entre puntos del boceto con el que se comprueba cada reparto.
const RESOLUCION_BOCETO := 25.0
## Repartos que se prueban. Los últimos van sin piezas sueltas en los flancos.
const INTENTOS := 12
const INTENTOS_SIN_FLANCOS := 3
## Radio sin roca alrededor de cada salida: ahí se forma la flota.
const RADIO_SALIDA := 480.0
## Distancia de la cresta que protege cada salida.
const RADIO_CRESTA := 640.0

var relieve: MapaAbismo
var salida_propia := Vector3.ZERO
var salida_enemiga := Vector3.ZERO
var centro: Centro
## Fumarolas del mapa: una por bando.
var fumarolas: Array[Vector3] = []
## Planta del mapa a baja resolución (para dibujarlo antes de jugarlo).
var boceto: GeneradorRelieve
## Caminos distintos entre las dos mitades por los que pasa un Crisol.
var rutas := 0

var _medio := 0.0
var _rng := RandomNumberGenerator.new()
## Sitios ya usados en las dos mitades: x, z y radio.
var _ocupados: Array[Vector3] = []


static func crear(semilla: int, simetria: MapaAbismo.Simetria, lado: float) -> MapaEscaramuza:
	var m := MapaEscaramuza.new()
	m._medio = lado * 0.5
	var atmosfera := Atmosfera.new()
	atmosfera.name = "Atmosfera"
	atmosfera.perfil_base = preload("res://datos/atmosferas/trinchera.tres")
	m.add_child(atmosfera)
	m.relieve = MapaAbismo.new()
	m.relieve.name = "Relieve"
	m.relieve.simetria = simetria
	m.relieve.tamano = Vector2(lado, lado)
	m.relieve.semilla = semilla
	m.add_child(m.relieve)
	for intento in INTENTOS:
		m._rng.seed = hash([semilla, simetria, intento])
		m._repartir(intento < INTENTOS - INTENTOS_SIN_FLANCOS)
		if m._es_justo():
			break
	# El boceto dejó las curvas con su paso: ponerles ya el del relieve evita que
	# el mapa se genere dos veces al entrar en la escena.
	for hijo in m.relieve.get_children():
		if hijo is TallaCurva:
			hijo.curve.bake_interval = m.relieve.resolucion
	m.relieve.despliegues = PackedVector2Array([_plano(m.salida_propia), _plano(m.salida_enemiga)])
	m._vestir()
	return m


## El mismo sitio para el otro bando.
func gemelo(p: Vector3) -> Vector3:
	return Vector3(-p.x, p.y, -p.z if relieve.simetria == MapaAbismo.Simetria.GIRO else p.z)


# --- Reparto de las piezas ------------------------------------------------------

func _repartir(con_flancos: bool) -> void:
	for hijo in relieve.get_children():
		relieve.remove_child(hijo)
		hijo.free()
	_ocupados.clear()
	fumarolas.clear()
	salida_propia = Vector3(-_medio * 0.64, 0, _rng.randf_range(-0.28, 0.28) * _medio)
	salida_enemiga = gemelo(salida_propia)
	_ocupar(Vector2(salida_propia.x, salida_propia.z), RADIO_SALIDA)
	_cresta_de_la_salida()
	centro = _rng.randi_range(0, Centro.size() - 1) as Centro
	_piezas_del_centro()
	var f = _hueco(170.0)
	if f != null:
		fumarolas.append(Vector3(f.x, 0, f.y))
		fumarolas.append(gemelo(fumarolas[0]))
	if not con_flancos:
		return
	for k in _rng.randi_range(2, 4):
		var r := _rng.randf_range(0.09, 0.17) * _medio
		var p = _hueco(r * 1.2)
		if p != null:
			_meseta(p, r, _rng.randf_range(110.0, 260.0), _rng.randf_range(1.0, 2.2), _rng.randf() * TAU)
	for k in _rng.randi_range(1, 2):
		var r := _rng.randf_range(0.07, 0.12) * _medio
		var p = _hueco(r)
		if p != null:
			_agujas(p, r, _rng.randi_range(4, 8))


## Dos brazos de roca delante de la salida, con la entrada entre ellos.
func _cresta_de_la_salida() -> void:
	for lado: float in [-1.0, 1.0]:
		var desde := _rng.randf_range(22.0, 32.0)
		var hasta := desde + _rng.randf_range(30.0, 42.0)
		var c := FormacionCresta.new()
		c.semilla = _rng.randi()
		c.ancho = _rng.randf_range(110.0, 150.0)
		c.altura = _rng.randf_range(110.0, 190.0)
		c.pasos = 0.0
		var curva := Curve3D.new()
		for i in 5:
			var a := deg_to_rad(lerpf(desde, hasta, i / 4.0)) * lado
			var p := salida_propia + Vector3(cos(a), 0, sin(a)) * RADIO_CRESTA
			curva.add_point(p)
			_ocupar(Vector2(p.x, p.z), c.ancho * 0.7)
		c.curve = curva
		relieve.add_child(c)


func _piezas_del_centro() -> void:
	match centro:
		Centro.MESETA_CON_CHASMO:
			# Alargada de norte a sur, con un atajo estrecho que la cruza.
			var r := _rng.randf_range(0.2, 0.25) * _medio
			_meseta(Vector2.ZERO, r, _rng.randf_range(200.0, 300.0), _rng.randf_range(1.6, 2.1), PI * 0.5 + _rng.randf_range(-0.3, 0.3))
			var t := TallaTrinchera.new()
			t.tipo = TallaTrinchera.Tipo.CHASMO
			t.ancho = 80.0
			t.semilla = _rng.randi()
			var curva := Curve3D.new()
			curva.add_point(Vector3(-r * 1.4, 0, _rng.randf_range(-0.35, 0.35) * r))
			curva.add_point(Vector3.ZERO)
			t.curve = curva
			relieve.add_child(t)
			_ocupar(Vector2(0, 0), r * 1.5)
		Centro.AGUJAS:
			var r := _rng.randf_range(0.26, 0.34) * _medio
			_agujas(Vector2.ZERO, r, _rng.randi_range(6, 9))
			_ocupar(Vector2(0, 0), r)
		Centro.DOS_MESETAS:
			var r := _rng.randf_range(0.17, 0.22) * _medio
			var d := r + _rng.randf_range(0.14, 0.2) * _medio
			# Con media vuelta, la del sur la pone la simetría.
			for z: float in ([d] if relieve.simetria == MapaAbismo.Simetria.GIRO else [d, -d]):
				_meseta(Vector2(0, z), r, _rng.randf_range(150.0, 260.0), _rng.randf_range(1.0, 1.4), _rng.randf() * TAU)
			for z: float in [d, -d]:
				_ocupar(Vector2(0, z), r * 1.2)
			# El centro queda libre para la sima.
			_ocupar(Vector2(0, 0), 260.0)


func _meseta(p: Vector2, radio: float, altura: float, alargamiento: float, giro: float) -> void:
	var m := FormacionMeseta.new()
	m.semilla = _rng.randi()
	m.radio = radio
	m.altura = altura
	m.alargamiento = alargamiento
	m.position = Vector3(p.x, 0, p.y)
	m.rotation.y = giro
	relieve.add_child(m)


func _agujas(p: Vector2, radio: float, cantidad: int) -> void:
	var a := FormacionAgujas.new()
	a.semilla = _rng.randi()
	a.radio_grupo = radio
	a.cantidad = cantidad
	a.position = Vector3(p.x, 0, p.y)
	relieve.add_child(a)


func _ocupar(p: Vector2, r: float) -> void:
	var g := gemelo(Vector3(p.x, 0, p.y))
	_ocupados.append(Vector3(p.x, p.y, r))
	_ocupados.append(Vector3(g.x, g.z, r))


## Un sitio libre de la mitad oeste para algo de radio `r` (Vector2), y lo deja
## ocupado. null si no encuentra.
func _hueco(r: float) -> Variant:
	for i in 40:
		var p := Vector2(_rng.randf_range(-0.92, -0.08), _rng.randf_range(-0.74, 0.74)) * _medio
		if _ocupados.all(func(o: Vector3) -> bool: return p.distance_to(Vector2(o.x, o.y)) >= r + o.z):
			_ocupar(p, r)
			return p
	return null


# --- Comprobación ---------------------------------------------------------------

func _es_justo() -> bool:
	boceto = relieve.planta(RESOLUCION_BOCETO)
	var region := boceto.region_conectada(_plano(salida_propia), HOLGURA_RUTA)
	rutas = _contar_rutas(region)
	var p := boceto.punto_de(_plano(salida_enemiga))
	# Las formaciones son irregulares y pueden pasarse del radio reservado.
	if fumarolas.any(func(f: Vector3) -> bool: return not boceto.es_navegable(_plano(f))):
		return false
	return region[boceto.indice(p.x, p.y)] == 1 and rutas >= RUTAS_MIN


## Tramos separados del eje norte-sur a los que se llega desde la salida.
func _contar_rutas(region: PackedByteArray) -> int:
	var x := (boceto.puntos.x - 1) / 2
	var n := 0
	var antes := 0
	for y in boceto.puntos.y:
		var ahora := region[boceto.indice(x, y)]
		if ahora == 1 and antes == 0:
			n += 1
		antes = ahora
	return n


static func _plano(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


# --- Atmósfera y luces ----------------------------------------------------------

func _vestir() -> void:
	for i in fumarolas.size():
		_zona(preload("res://datos/atmosferas/fumarola_viva.tres"), fumarolas[i], 260.0)
		add_child(FumarolaProvisional.crear(fumarolas[i]))
		_luces(LucesAmbiente.Tipo.TAPETE_DE_VIDA, fumarolas[i], 14, 260.0, 45.0, 80.0)
	if centro == Centro.DOS_MESETAS:
		_zona(preload("res://datos/atmosferas/sima.tres"), Vector3.ZERO, 260.0)
		_luces(LucesAmbiente.Tipo.GEMAS_EN_BRUTO, Vector3.ZERO, 10, 220.0, 50.0, 60.0)
	elif centro == Centro.MESETA_CON_CHASMO:
		_zona(preload("res://datos/atmosferas/chasmo.tres"), Vector3.ZERO, 160.0)
		_luces(LucesAmbiente.Tipo.VIDA_DE_ROCA, Vector3.ZERO, 8, 300.0, 25.0, 45.0)
	else:
		_luces(LucesAmbiente.Tipo.VIDA_DE_ROCA, Vector3.ZERO, 10, 420.0, 25.0, 55.0)


func _zona(perfil: PerfilAtmosfera, pos: Vector3, radio: float) -> void:
	var z := ZonaAtmosfera.new()
	z.perfil = perfil
	z.radio = radio
	z.borde = radio
	z.position = pos
	add_child(z)


func _luces(tipo: LucesAmbiente.Tipo, pos: Vector3, cantidad: int, radio: float, energia: float, alcance: float) -> void:
	var l := LucesAmbiente.new()
	l.tipo = tipo
	l.mapa = relieve
	l.cantidad = cantidad
	l.radio = radio
	l.energia = energia
	l.alcance = alcance
	l.semilla = relieve.semilla + get_child_count()
	l.position = pos
	add_child(l)


# --- Dibujo ---------------------------------------------------------------------

## El mapa visto desde arriba, un píxel por punto del boceto.
func imagen(agua := Color(0.03, 0.06, 0.075), roca := Color(0.2, 0.27, 0.29)) -> Image:
	var img := Image.create_empty(boceto.puntos.x, boceto.puntos.y, false, Image.FORMAT_RGBA8)
	for y in boceto.puntos.y:
		for x in boceto.puntos.x:
			var i := boceto.indice(x, y)
			# La roca, más clara hacia dentro.
			var c := agua if boceto.abierto[i] == 1 else roca.darkened(0.45 * (1.0 - clampf(boceto.dist_a_abierto[i] / 150.0, 0.0, 1.0)))
			img.set_pixel(x, y, c)
	return img
