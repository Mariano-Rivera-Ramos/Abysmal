## Mapa de escaramuza: un trozo de fondo abisal generado a partir de una semilla,
## igual para los dos bandos, como los mapas de StarCraft. Tú sales al oeste y el
## enemigo al este. La misma semilla, simetría y tamaño dan siempre el mismo mapa.
##
## Cada número cae en uno de los seis tipos de mapa (Centro), y encima se reparten
## al azar, en la mitad oeste (la otra la pone MapaAbismo.simetria):
##   - la roca que protege cada salida: dos brazos con la puerta en medio, un
##     escudo que se rodea por los lados o un solo brazo (Defensa)
##   - el centro, que decide por dónde se llega al enemigo
##   - mesetas y agujas sueltas en los flancos, más cuanto mayor es el mapa
##   - una fumarola por bando, cerca de su salida, y a veces una apagada
##
## Un mapa solo vale si por él pasa un Crisol de una salida a la otra por
## RUTAS_MIN caminos distintos o más, si cada salida está despejada y si se llega
## a las fumarolas. Si no, se prueba otro reparto.
##
## Lleva los nodos que esperan las escenas de batalla (Atmosfera y Relieve).
##
## Uso:
##   var m := MapaEscaramuza.crear(7, MapaAbismo.Simetria.GIRO, 4600.0)
##   add_child(m)            # aquí se genera el relieve de verdad
##   m.salida_propia, m.salida_enemiga, m.boceto, m.rutas
class_name MapaEscaramuza
extends Node3D

enum Centro {
	## Una meseta larga con un chasmo que la cruza: rodear o atajar por lo estrecho.
	MESETA_CON_CHASMO,
	## Un bosque de agujas alrededor de un peñasco: sitio para emboscadas.
	AGUJAS,
	## Dos mesetas con una sima en medio: tres rutas anchas.
	DOS_MESETAS,
	## Cuatro mesetas en corro alrededor de una sima, con cuatro entradas.
	ANILLO,
	## Una cresta de pared a pared con un paso ancho y dos estrechos.
	MURALLA,
	## Dos crestas a lo largo que hacen tres corredores.
	CORREDORES,
}
enum Defensa { PUERTA, ESCUDO, BRAZO }

const NOMBRES := {
	Centro.MESETA_CON_CHASMO: "Meseta partida",
	Centro.AGUJAS: "Bosque de agujas",
	Centro.DOS_MESETAS: "Las dos mesetas",
	Centro.ANILLO: "El anillo",
	Centro.MURALLA: "La muralla",
	Centro.CORREDORES: "Tres corredores",
}

## Lado del mapa en metros.
const TAMANOS := {"Pequeño": 3600.0, "Mediano": 4600.0, "Grande": 5600.0}
const RUTAS_MIN := 2
## Hueco mínimo hasta la roca por el que se cuenta una ruta (cabe un Crisol).
const HOLGURA_RUTA := 50.0
## Dos pasos cuentan como rutas distintas si los separa al menos esto (con la
## holgura de los dos lados incluida). Una aguja suelta no hace otra ruta.
const SEPARACION_RUTAS := 200.0
## Metros entre puntos del boceto con el que se comprueba cada reparto.
const RESOLUCION_BOCETO := 25.0
## Repartos que se prueban. Los últimos van sin piezas sueltas en los flancos.
const INTENTOS := 16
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
## Fumarolas apagadas (zonas muertas): ninguna o una por bando.
var fumarolas_muertas: Array[Vector3] = []
## Planta del mapa a baja resolución (para dibujarlo antes de jugarlo).
var boceto: GeneradorRelieve
## Caminos distintos entre las dos mitades por los que pasa un Crisol.
var rutas := 0
## Repartos que hubo que probar, y si el que quedó cumple todo.
var intentos := 0
var valido := false

var _medio := 0.0
var _rng := RandomNumberGenerator.new()
## Sitios ya usados en las dos mitades: x, z y radio.
var _ocupados: Array[Vector3] = []


## `tipo` fuerza un valor de Centro; con -1 lo decide la semilla.
static func crear(semilla: int, simetria: MapaAbismo.Simetria, lado: float, tipo: int = -1) -> MapaEscaramuza:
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
	m.centro = (tipo if tipo >= 0 else tipo_de(semilla)) as Centro
	for intento in INTENTOS:
		m._rng.seed = hash([semilla, simetria, intento])
		m._repartir(intento < INTENTOS - INTENTOS_SIN_FLANCOS)
		m.intentos = intento + 1
		m.valido = m._es_justo()
		if m.valido:
			break
	if not m.valido:
		push_warning("[Abysmal] El mapa de escaramuza %d no cumple todo tras %d repartos." % [semilla, INTENTOS])
	# El boceto dejó las curvas con su paso: ponerles ya el del relieve evita que
	# el mapa se genere dos veces al entrar en la escena.
	for hijo in m.relieve.get_children():
		if hijo is TallaCurva:
			hijo.curve.bake_interval = m.relieve.resolucion
	m.relieve.despliegues = PackedVector2Array([_plano(m.salida_propia), _plano(m.salida_enemiga)])
	m._vestir()
	return m


## El tipo de mapa que toca a una semilla, igual en todos los tamaños y simetrías.
static func tipo_de(semilla: int) -> Centro:
	var azar := RandomNumberGenerator.new()
	azar.seed = hash([semilla, "tipo"])
	return azar.randi_range(0, Centro.size() - 1) as Centro


func nombre() -> String:
	return NOMBRES[centro]


func _es_giro() -> bool:
	return relieve.simetria == MapaAbismo.Simetria.GIRO


## Los lados (norte, sur) que hay que poner a mano: con media vuelta, el otro lo
## pone la simetría.
func _lados() -> Array[float]:
	if _es_giro():
		return [1.0]
	return [1.0, -1.0]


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
	fumarolas_muertas.clear()
	# Con media vuelta las salidas pueden irse hacia esquinas opuestas.
	var desvio := 0.42 if _es_giro() else 0.28
	salida_propia = Vector3(-_medio * 0.66, 0, _rng.randf_range(-desvio, desvio) * _medio)
	salida_enemiga = gemelo(salida_propia)
	_ocupar(_plano(salida_propia), RADIO_SALIDA)
	# En el anillo, la meseta de poniente ya hace de escudo.
	if centro != Centro.ANILLO:
		_defensa_de_la_salida()
	_piezas_del_centro()
	var f = _hueco(170.0, -0.35)
	if f != null:
		fumarolas.append(Vector3(f.x, 0, f.y))
		fumarolas.append(gemelo(fumarolas[0]))
	if not con_flancos:
		return
	if _rng.randf() < 0.5:
		var z = _hueco(170.0)
		if z != null:
			fumarolas_muertas.append(Vector3(z.x, 0, z.y))
			fumarolas_muertas.append(gemelo(fumarolas_muertas[0]))
	# Un mapa grande lleva más piezas, no solo más grandes.
	var escala := _medio / 2300.0
	for k in roundi(_rng.randi_range(2, 4) * escala):
		var r := _rng.randf_range(200.0, 380.0) * lerpf(1.0, escala, 0.5)
		var p = _hueco(r * 1.2)
		if p != null:
			_meseta(p, r, _rng.randf_range(110.0, 260.0), _rng.randf_range(1.0, 2.2), _rng.randf() * TAU)
	for k in roundi(_rng.randi_range(1, 3) * escala):
		var r := _rng.randf_range(160.0, 280.0)
		var p = _hueco(r)
		if p != null:
			_agujas(p, r, _rng.randi_range(4, 8))


## La roca delante de la salida, mirando a medias hacia el centro del mapa.
func _defensa_de_la_salida() -> void:
	var rumbo := 0.5 * atan2(-salida_propia.z, -salida_propia.x)
	match _rng.randi_range(0, Defensa.size() - 1):
		Defensa.PUERTA:
			for lado: float in [-1.0, 1.0]:
				var desde := _rng.randf_range(22.0, 32.0)
				_brazo(rumbo, desde * lado, (desde + _rng.randf_range(30.0, 42.0)) * lado)
		Defensa.ESCUDO:
			var ancho := _rng.randf_range(24.0, 34.0)
			_brazo(rumbo, -ancho, ancho)
		Defensa.BRAZO:
			var lado := -1.0 if _rng.randf() < 0.5 else 1.0
			_brazo(rumbo, -14.0 * lado, _rng.randf_range(56.0, 72.0) * lado)


## Un arco de roca alrededor de la salida, entre dos ángulos en grados.
func _brazo(rumbo: float, desde: float, hasta: float) -> void:
	var puntos: Array[Vector3] = []
	for i in 5:
		var a := rumbo + deg_to_rad(lerpf(desde, hasta, i / 4.0))
		puntos.append(salida_propia + Vector3(cos(a), 0, sin(a)) * RADIO_CRESTA)
	_cresta(puntos, _rng.randf_range(110.0, 150.0), _rng.randf_range(110.0, 190.0))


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
			_ocupar(Vector2.ZERO, r * 1.5)
		Centro.AGUJAS:
			var r := _rng.randf_range(0.26, 0.34) * _medio
			# El peñasco parte el paso aunque las agujas caigan todas a un lado.
			_meseta(Vector2.ZERO, _rng.randf_range(0.07, 0.1) * _medio, _rng.randf_range(220.0, 320.0), _rng.randf_range(1.0, 1.6), _rng.randf() * TAU)
			_agujas(Vector2.ZERO, r, roundi(_rng.randi_range(6, 9) * _medio / 2300.0))
			_ocupar(Vector2.ZERO, r)
		Centro.DOS_MESETAS:
			var r := _rng.randf_range(0.17, 0.22) * _medio
			var d := r + _rng.randf_range(0.14, 0.2) * _medio
			for lado: float in _lados():
				_meseta(Vector2(0, d * lado), r, _rng.randf_range(150.0, 260.0), _rng.randf_range(1.0, 1.4), _rng.randf() * TAU)
			for z: float in [d, -d]:
				_ocupar(Vector2(0, z), r * 1.2)
			# El centro queda libre para la sima.
			_ocupar(Vector2.ZERO, 260.0)
		Centro.ANILLO:
			var r := _rng.randf_range(0.1, 0.125) * _medio
			var d := _rng.randf_range(0.29, 0.33) * _medio
			var largo := _rng.randf_range(1.3, 1.7)
			for lado: float in _lados():
				_meseta(Vector2(0, d * lado), r, _rng.randf_range(150.0, 280.0), largo, 0.0)
			_meseta(Vector2(-d, 0), r, _rng.randf_range(150.0, 280.0), largo, PI * 0.5)
			_ocupar(Vector2.ZERO, d + r)
		Centro.MURALLA:
			var ancho := maxf(_rng.randf_range(0.065, 0.085) * _medio, 130.0)
			var medio_paso := _rng.randf_range(130.0, 190.0)
			for lado: float in _lados():
				var paso := _rng.randf_range(0.42, 0.5) * _medio
				var estrecho := _rng.randf_range(95.0, 115.0)
				# Cada tramo se alarga medio ancho por sus dos puntas.
				_tramo_de_muralla(medio_paso + ancho * 0.5, paso - estrecho - ancho * 0.5, lado, ancho)
				_tramo_de_muralla(paso + estrecho + ancho * 0.5, _medio, lado, ancho)
				# Nada tapona el paso estrecho.
				_ocupar(Vector2(0, paso * lado), 330.0)
			_ocupar(Vector2.ZERO, 420.0)
		Centro.CORREDORES:
			var ancho := maxf(_rng.randf_range(0.055, 0.075) * _medio, 120.0)
			# Empiezan pasada la defensa de la salida.
			var desde := minf(salida_propia.x + RADIO_CRESTA + 260.0, -300.0)
			for lado: float in [1.0, -1.0]:
				# Las dos mitades se juntan en el eje también con media vuelta.
				var d := _medio * 0.29
				var fuera := d * _rng.randf_range(0.95, 1.3)
				var a := Vector3(desde, 0, fuera * lado)
				var b := Vector3(0, 0, d * lado)
				if a.distance_to(b) > 800.0:
					# Un hueco para cambiar de corredor.
					var h := _rng.randf_range(0.35, 0.5)
					var medio_hueco := (110.0 + ancho * 0.5) / a.distance_to(b)
					_cresta([a, a.lerp(b, h - medio_hueco)], ancho, _rng.randf_range(130.0, 230.0))
					_cresta([a.lerp(b, h + medio_hueco), b], ancho, _rng.randf_range(130.0, 230.0))
				else:
					_cresta([a, b], ancho, _rng.randf_range(130.0, 230.0))
			_ocupar(Vector2.ZERO, 200.0)


## Un trozo de la muralla del eje, entre dos distancias al centro, con una onda
## suave y un peñasco encima para que no sea una regla. La onda no llega a sacarla
## del eje: por ahí se cuentan las rutas.
func _tramo_de_muralla(desde: float, hasta: float, lado: float, ancho: float) -> void:
	if hasta - desde < 60.0:
		return
	var onda := _rng.randf_range(-0.4, 0.4) * ancho
	var puntos: Array[Vector3] = []
	for i in 5:
		var t := i / 4.0
		puntos.append(Vector3(onda * sin(t * PI), 0, lerpf(desde, hasta, t) * lado))
	_cresta(puntos, ancho, _rng.randf_range(160.0, 260.0))
	var r := minf(ancho * _rng.randf_range(0.9, 1.3), (hasta - desde) * 0.35)
	_meseta(Vector2(0, lerpf(desde, hasta, _rng.randf_range(0.35, 0.65)) * lado), r, _rng.randf_range(200.0, 320.0), _rng.randf_range(1.0, 1.4), _rng.randf() * TAU)


## Una cresta sin huecos por unos puntos, y deja su sitio ocupado.
func _cresta(puntos: Array[Vector3], ancho: float, altura: float) -> void:
	var c := FormacionCresta.new()
	c.semilla = _rng.randi()
	c.ancho = ancho
	c.altura = altura
	c.pasos = 0.0
	c.irregularidad = 0.3
	var curva := Curve3D.new()
	for i in puntos.size():
		curva.add_point(puntos[i])
		if i > 0:
			var n := ceili(puntos[i - 1].distance_to(puntos[i]) / ancho)
			for k in n + 1:
				_ocupar(_plano(puntos[i - 1].lerp(puntos[i], float(k) / n)), ancho * 0.7)
	c.curve = curva
	relieve.add_child(c)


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
## ocupado. `x_max` lo acerca a la salida. null si no encuentra.
func _hueco(r: float, x_max := -0.08) -> Variant:
	for i in 40:
		var p := Vector2(_rng.randf_range(-0.92, x_max), _rng.randf_range(-0.74, 0.74)) * _medio
		if _ocupados.all(func(o: Vector3) -> bool: return p.distance_to(Vector2(o.x, o.y)) >= r + o.z):
			_ocupar(p, r)
			return p
	return null


# --- Comprobación ---------------------------------------------------------------

func _es_justo() -> bool:
	boceto = relieve.planta(RESOLUCION_BOCETO)
	var region := boceto.region_conectada(_plano(salida_propia), HOLGURA_RUTA)
	rutas = _contar_rutas(region)
	if rutas < RUTAS_MIN or fumarolas.is_empty():
		return false
	var s := boceto.punto_de(_plano(salida_propia))
	if boceto.dist_a_roca[boceto.indice(s.x, s.y)] < RADIO_SALIDA * 0.85:
		return false
	# Las formaciones son irregulares y pueden pasarse de su sitio reservado. Lo que
	# vale para un bando vale para el otro: el mapa es igual.
	for p: Vector3 in [salida_enemiga] + fumarolas + fumarolas_muertas:
		var q := boceto.punto_de(_plano(p))
		if region[boceto.indice(q.x, q.y)] == 0:
			return false
	return true


## Pasos separados del eje norte-sur a los que se llega desde la salida.
func _contar_rutas(region: PackedByteArray) -> int:
	var x := (boceto.puntos.x - 1) / 2
	var n := 0
	var ultimo := -INF
	for y in boceto.puntos.y:
		if region[boceto.indice(x, y)] == 0:
			continue
		if (y - ultimo) * boceto.resolucion > SEPARACION_RUTAS:
			n += 1
		ultimo = y
	return n


static func _plano(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


# --- Atmósfera y luces ----------------------------------------------------------

func _vestir() -> void:
	for i in fumarolas.size():
		_zona(preload("res://datos/atmosferas/fumarola_viva.tres"), fumarolas[i], 260.0)
		add_child(FumarolaProvisional.crear(fumarolas[i]))
		_luces(LucesAmbiente.Tipo.TAPETE_DE_VIDA, fumarolas[i], 14, 260.0, 45.0, 80.0)
	# Zona muerta: agua gris y ni una luz.
	for f: Vector3 in fumarolas_muertas:
		_zona(preload("res://datos/atmosferas/zona_muerta.tres"), f, 260.0)
		add_child(FumarolaProvisional.crear(f, false))
	if centro in [Centro.DOS_MESETAS, Centro.ANILLO]:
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
