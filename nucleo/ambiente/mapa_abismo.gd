## Mapa de batalla del Abismo. El tablero es plano (altura 0): las naves no
## cambian de profundidad, y la roca da la variedad táctica (rutas, cuellos de
## botella, roca que tapa el sonar y la línea de visión).
##
## Dos modos:
## - FONDO_ABISAL (por defecto): el mapa es un trozo del fondo de una trinchera
##   gigantesca. Empieza abierto y sus hijos Formacion* (mesetas, agujas, crestas)
##   levantan roca. Las paredes de la trinchera quedan en los bordes. El botón
##   «Esbozar mapa» propone un borrador con formaciones al azar.
## - ROCA_MACIZA: empieza como roca y TallaTrinchera / TallaLlanura abren hueco.
##
## En los dos modos, TallaTrinchera y TallaLlanura abren paso a través de la roca.
## El relieve se regenera solo al cambiar algo.
@tool
@icon("res://nucleo/ambiente/iconos/mapa_abismo.svg")
class_name MapaAbismo
extends Node3D

const MATERIAL_ROCA := preload("res://nucleo/ambiente/roca_abismo.tres")
const PUNTOS_POR_TROZO := 64

enum Modo { FONDO_ABISAL, ROCA_MACIZA }
## Mapas justos para los dos bandos: ESPEJO refleja una mitad en la otra (oeste y
## este) y GIRO les da media vuelta, así cada bando ve lo mismo a su izquierda.
enum Simetria { NINGUNA, ESPEJO, GIRO }
enum Paredes { NINGUNA, NORTE_Y_SUR, ESTE_Y_OESTE, NORTE, SUR }

@export_tool_button("Regenerar relieve", "Reload") var _boton_regenerar := regenerar
@export_tool_button("Esbozar mapa", "RandomNumberGenerator") var _boton_esbozar := esbozar
@export_tool_button("Volcar a Terrain3D", "Terrain") var _boton_volcar := volcar_a_terrain3d

@export var modo: Modo = Modo.FONDO_ABISAL:
	set(v):
		modo = v
		pedir_regeneracion()

## Tamaño del tablero en metros (X, Z). Referencia: la escucha pasiva llega a
## ~1.500 m y un ping se oye a 2.200 m (biblia/juego/sonar-y-vision.md).
@export var tamano: Vector2 = Vector2(5000, 5000):
	set(v):
		tamano = v
		pedir_regeneracion()
## Metros entre puntos del relieve. Menos = más detalle y más lento.
@export_range(2.0, 50.0, 0.5, "suffix:m") var resolucion: float = 10.0:
	set(v):
		resolucion = v
		pedir_regeneracion()
@export var semilla: int = 0:
	set(v):
		semilla = v
		pedir_regeneracion()
## Junta las dos mitades del relieve para que sean iguales: basta con poner
## formaciones en una. No mueve las zonas de atmósfera ni las luces.
@export var simetria: Simetria = Simetria.NINGUNA:
	set(v):
		simetria = v
		pedir_regeneracion()
## Regenera solo al tocar las tallas en el editor.
@export var auto_regenerar: bool = true

@export_group("Bordes")
## Paredes de la trinchera gigantesca en los bordes del mapa (solo en fondo abisal).
@export var paredes: Paredes = Paredes.NORTE_Y_SUR:
	set(v):
		paredes = v
		pedir_regeneracion()
@export_range(50.0, 3000.0, 1.0, "suffix:m") var ancho_paredes: float = 350.0:
	set(v):
		ancho_paredes = v
		pedir_regeneracion()
@export_range(50.0, 3000.0, 1.0, "suffix:m") var altura_paredes: float = 600.0:
	set(v):
		altura_paredes = v
		pedir_regeneracion()

@export_group("Esbozo")
## Semilla del esbozo. Cambiarla y pulsar «Esbozar mapa» da otro borrador.
@export var semilla_esbozo: int = 1
@export_range(0, 30, 1) var mesetas: int = 5
@export_range(0, 30, 1) var grupos_agujas: int = 4
@export_range(0, 20, 1) var crestas: int = 2
## Puntos de despliegue de los bandos (X, Z). Deben quedar libres y conectados.
@export var despliegues: PackedVector2Array = PackedVector2Array([Vector2(-2000, 0), Vector2(2000, 0)])
## Radio libre de roca alrededor de cada despliegue.
@export_range(50.0, 2000.0, 1.0, "suffix:m") var radio_despliegue: float = 450.0

@export_group("Paredes")
@export_range(0.0, 2000.0, 1.0, "suffix:m") var altura_borde: float = 90.0:
	set(v):
		altura_borde = v
		pedir_regeneracion()
@export_range(0.0, 3000.0, 1.0, "suffix:m") var altura_max: float = 220.0:
	set(v):
		altura_max = v
		pedir_regeneracion()
## Metros que tarda la pared en subir. Cerca de la resolución = vertical.
@export_range(1.0, 200.0, 0.5, "suffix:m") var ancho_acantilado: float = 15.0:
	set(v):
		ancho_acantilado = v
		pedir_regeneracion()
@export_range(10.0, 3000.0, 1.0, "suffix:m") var fondo_repisas: float = 300.0:
	set(v):
		fondo_repisas = v
		pedir_regeneracion()
@export_range(0, 12, 1) var repisas: int = 3:
	set(v):
		repisas = v
		pedir_regeneracion()
@export_range(0.0, 200.0, 0.5, "suffix:m") var rugosidad_borde: float = 18.0:
	set(v):
		rugosidad_borde = v
		pedir_regeneracion()
@export_range(0.0, 200.0, 0.5, "suffix:m") var rugosidad_roca: float = 14.0:
	set(v):
		rugosidad_roca = v
		pedir_regeneracion()

@export_group("Suelo")
@export_range(0.0, 20.0, 0.1, "suffix:m") var relieve_suelo: float = 3.0:
	set(v):
		relieve_suelo = v
		pedir_regeneracion()
@export_range(0.0, 60.0, 0.5, "suffix:m") var altura_talud: float = 6.0:
	set(v):
		altura_talud = v
		pedir_regeneracion()
@export_range(0.0, 300.0, 1.0, "suffix:m") var ancho_talud: float = 25.0:
	set(v):
		ancho_talud = v
		pedir_regeneracion()

@export_group("Terrain3D")
## Terreno de Terrain3D donde se volcó el borrador. Si está puesto, el mapa deja
## de dibujar su propia malla y la navegación se lee de las alturas del terreno,
## así lo que se esculpa a mano cuenta para el juego.
@export var terreno: Node3D:
	set(v):
		terreno = v
		pedir_regeneracion()
## Metros entre vértices del terreno de Terrain3D (más fino que el borrador).
@export_range(0.5, 20.0, 0.25, "suffix:m") var espaciado_terreno: float = 2.5
## Por debajo de esta altura el fondo es navegable.
@export_range(1.0, 200.0, 0.5, "suffix:m") var umbral_navegable: float = 25.0

@export_group("Salida")
@export var material_roca: Material = MATERIAL_ROCA:
	set(v):
		material_roca = v
		pedir_regeneracion()
## Crea colisión (HeightMapShape3D) para las naves y los rayos de visión.
@export var crear_colision: bool = true
## Las paredes tapan la línea de visión (dificultad Staff). Capa física.
@export_flags_3d_physics var capa_colision: int = 1

## Resultado de la última generación (navegabilidad, alturas, distancias).
var relieve: GeneradorRelieve
## Problemas encontrados en la última generación (vacío = todo bien).
var avisos: PackedStringArray = []
## Milisegundos que tardó la última generación.
var ultima_duracion_ms: int = 0

signal regenerado
## La roca bajó en `zona` (rectángulo X, Z del mundo): hay que releer alturas.
signal relieve_mordido(zona: Rect2)
## Además, algún punto de roca pasó a ser navegable: cambian las rutas.
signal brecha_abierta(zona: Rect2)

var _contenedor: Node3D
var _pendiente := false
var _espera := 0.0
var _mordido := false
## Hay mordiscos desde la última vez que se generó.
var _danado := false
var _brecha := false
var _zona_mordida := Rect2()
var _trozos_sucios := {}


func _ready() -> void:
	regenerar()
	if not Engine.is_editor_hint():
		# La roca de este mapa para disparos, torpedos, explosiones y sonar.
		RocaBatalla.mapa = self


func _exit_tree() -> void:
	if RocaBatalla.mapa == self:
		RocaBatalla.mapa = null


func _process(delta: float) -> void:
	if _mordido:
		_aplicar_mordiscos()
	if not _pendiente:
		return
	_espera -= delta
	if _espera <= 0.0:
		_pendiente = false
		regenerar()


# --- La roca se deja morder -----------------------------------------------------
# Ver biblia/tecnologia/armas.md. Un impacto fuerte (torpedo, Aliento) baja la
# pared en un cuenco. Es un mapa de alturas: se muerde desde arriba, no se
# abren cuevas. Si un punto de roca baja del umbral navegable se abre una
# brecha: pasan las naves y los disparos, y cambia la línea de visión.

## Baja la roca alrededor de `punto`: `profundidad` metros en el centro, nada
## en el borde de `radio`. Los cambios se aplican al final del fotograma
## (varios mordiscos seguidos se juntan). Devuelve si tocó roca.
func morder(punto: Vector3, radio: float, profundidad: float) -> bool:
	if radio <= 0.0 or profundidad <= 0.0:
		return false
	var zona := Rect2(punto.x - radio, punto.z - radio, radio * 2.0, radio * 2.0)
	if _usa_terreno():
		var r := PuenteTerrain3D.morder(terreno, punto, radio, profundidad, global_position.y, umbral_navegable)
		if r.cambio:
			_anotar_mordisco(zona, r.abre)
		return r.cambio
	if relieve == null:
		return false
	var g := relieve
	var l := global_transform.affine_inverse() * punto
	var c := (Vector2(l.x, l.z) - g.origen) / g.resolucion
	var rc := radio / g.resolucion
	var alturas := g.alturas
	var abierto := g.abierto
	var cambio := false
	var abre := false
	for y in range(maxi(int(floor(c.y - rc)), 0), mini(int(ceil(c.y + rc)), g.puntos.y - 1) + 1):
		for x in range(maxi(int(floor(c.x - rc)), 0), mini(int(ceil(c.x + rc)), g.puntos.x - 1) + 1):
			var d := Vector2(x, y).distance_to(c) / rc
			if d > 1.0:
				continue
			var i := g.indice(x, y)
			if abierto[i] == 1:
				continue
			var nueva := maxf(alturas[i] - profundidad * (1.0 - d * d), 0.0)
			if nueva == alturas[i]:
				continue
			alturas[i] = nueva
			cambio = true
			if nueva < umbral_navegable:
				abierto[i] = 1
				abre = true
			# Un vértice del borde de un trozo es también del trozo vecino.
			for ty in [floori(y / float(PUNTOS_POR_TROZO)), floori((y - 1) / float(PUNTOS_POR_TROZO))]:
				for tx in [floori(x / float(PUNTOS_POR_TROZO)), floori((x - 1) / float(PUNTOS_POR_TROZO))]:
					_trozos_sucios[Vector2i(maxi(tx, 0), maxi(ty, 0))] = true
	if not cambio:
		return false
	g.alturas = alturas
	g.abierto = abierto
	_anotar_mordisco(zona, abre)
	return true


func _anotar_mordisco(zona: Rect2, abre: bool) -> void:
	_zona_mordida = zona if not _mordido else _zona_mordida.merge(zona)
	_mordido = true
	_danado = true
	_brecha = _brecha or abre


func _aplicar_mordiscos() -> void:
	var zona := _zona_mordida
	var brecha := _brecha
	_mordido = false
	_brecha = false
	if not _usa_terreno() and relieve and is_instance_valid(_contenedor):
		for t: Vector2i in _trozos_sucios:
			var mi := _contenedor.get_node_or_null("Trozo_%d_%d" % [t.x, t.y]) as MeshInstance3D
			if mi:
				mi.mesh = _malla_trozo(relieve, t.x * PUNTOS_POR_TROZO, t.y * PUNTOS_POR_TROZO)
		var cuerpo := _contenedor.get_node_or_null("Colision")
		if cuerpo and cuerpo.get_child_count() > 0:
			var forma := (cuerpo.get_child(0) as CollisionShape3D).shape as HeightMapShape3D
			if forma:
				forma.map_data = relieve.alturas
	_trozos_sucios.clear()
	relieve_mordido.emit(zona)
	if brecha:
		brecha_abierta.emit(zona)


## Deja la roca sin mordiscos. En Terrain3D no: el terreno esculpido no se puede volver a generar.
func reparar() -> void:
	if not _danado or _usa_terreno():
		return
	_mordido = false
	_brecha = false
	_trozos_sucios.clear()
	regenerar()
	relieve_mordido.emit(Rect2(global_position.x - tamano.x * 0.5, global_position.z - tamano.y * 0.5, tamano.x, tamano.y))


## Pide regenerar dentro de un momento (agrupa muchos cambios seguidos).
func pedir_regeneracion() -> void:
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not auto_regenerar:
		return
	_pendiente = true
	_espera = 0.35


## Talla todo de nuevo y reconstruye la malla y la colisión.
func regenerar() -> void:
	var t0 := Time.get_ticks_msec()
	relieve = generar_relieve()
	_construir()
	_danado = false
	ultima_duracion_ms = Time.get_ticks_msec() - t0
	regenerado.emit()


## Calcula el relieve sin crear nodos.
func generar_relieve() -> GeneradorRelieve:
	var g := planta(resolucion)
	g.calcular_alturas()
	if simetria != Simetria.NINGUNA:
		g.simetrizar_alturas(simetria == Simetria.GIRO)
	avisos = validar(g)
	return g


## Solo la planta: dónde hay roca y a qué distancia, sin alturas ni avisos. Con
## una resolución gruesa sirve de boceto rápido.
func planta(resolucion_: float) -> GeneradorRelieve:
	var g := GeneradorRelieve.new()
	g.altura_borde = altura_borde
	g.altura_max = altura_max
	g.ancho_acantilado = ancho_acantilado
	g.fondo_repisas = fondo_repisas
	g.repisas = repisas
	g.rugosidad_borde = rugosidad_borde
	g.rugosidad_roca = rugosidad_roca
	g.relieve_suelo = relieve_suelo
	g.altura_talud = altura_talud
	g.ancho_talud = ancho_talud
	g.semilla = semilla
	var fondo := modo == Modo.FONDO_ABISAL
	g.preparar(tamano, resolucion_, fondo)
	if fondo:
		_levantar_paredes(g)
	var al_mapa := global_transform.affine_inverse() if is_inside_tree() else Transform3D.IDENTITY
	# Primero la roca, después lo que abre paso a través de ella.
	for hijo in get_children():
		if hijo.has_method(&"tallar") and not _abre_paso(hijo):
			hijo.tallar(g, al_mapa)
	if simetria != Simetria.NINGUNA:
		g.simetrizar(simetria == Simetria.GIRO)
	for hijo in get_children():
		if hijo.has_method(&"tallar") and _abre_paso(hijo):
			hijo.tallar(g, al_mapa)
	if simetria != Simetria.NINGUNA:
		g.simetrizar(simetria == Simetria.GIRO, true)
	g.calcular_distancias()
	return g


## Comprueba que el mapa se pueda jugar: despliegues libres y conectados.
func validar(g: GeneradorRelieve) -> PackedStringArray:
	var r := PackedStringArray()
	for k in despliegues.size():
		if not g.es_navegable(despliegues[k]):
			r.append("El despliegue %d está dentro de la roca." % (k + 1))
	if despliegues.size() >= 2 and r.is_empty():
		var region := g.region_conectada(despliegues[0])
		for k in range(1, despliegues.size()):
			var p := g.punto_de(despliegues[k])
			if region[g.indice(p.x, p.y)] == 0:
				r.append("No se puede llegar navegando del despliegue 1 al %d." % (k + 1))
	var f := g.fraccion_navegable()
	if f < 0.35:
		r.append("Solo el %d %% del mapa es navegable: demasiado cerrado." % int(f * 100))
	for a in r:
		push_warning("[Abysmal] %s: %s" % [name, a])
	return r


static func _abre_paso(n: Node) -> bool:
	return n is TallaTrinchera or n is TallaLlanura


## Paredes de la trinchera gigantesca en los bordes, con el contorno irregular.
func _levantar_paredes(g: GeneradorRelieve) -> void:
	if paredes == Paredes.NINGUNA:
		return
	var ruido := FastNoiseLite.new()
	ruido.seed = semilla + 101
	ruido.frequency = 1.0 / 600.0
	ruido.fractal_octaves = 4
	var lados: Array[int] = []
	match paredes:
		Paredes.NORTE_Y_SUR: lados = [0, 1]
		Paredes.ESTE_Y_OESTE: lados = [2, 3]
		Paredes.NORTE: lados = [0]
		Paredes.SUR: lados = [1]
	var medio := tamano * 0.5
	var paso := maxf(g.resolucion * 2.0, 20.0)
	for lado in lados:
		var largo := tamano.x if lado < 2 else tamano.y
		var n := int(ceil(largo / paso))
		for k in n + 1:
			var t := -largo * 0.5 + k * paso
			var entrada := ancho_paredes * (1.0 + 0.6 * ruido.get_noise_1d(t + lado * 5000.0))
			var r := maxf(entrada, g.resolucion)
			var p: Vector2
			match lado:
				0: p = Vector2(t, -medio.y)
				1: p = Vector2(t, medio.y)
				2: p = Vector2(medio.x, t)
				3: p = Vector2(-medio.x, t)
			g.estampar_roca_disco(p, r, altura_paredes, ancho_paredes)


## Borra las formaciones del esbozo anterior y propone otras al azar. Respeta las
## formaciones puestas a mano. Prueba varias semillas hasta que el mapa sea válido.
func esbozar() -> void:
	for hijo in get_children():
		if hijo.is_in_group(&"esbozo"):
			remove_child(hijo)
			hijo.queue_free()
	var duenio := owner if owner else self
	if Engine.is_editor_hint() and is_inside_tree() and get_tree().edited_scene_root:
		duenio = get_tree().edited_scene_root
	for intento in 12:
		var nuevas := _formaciones_al_azar(semilla_esbozo + intento * 1000)
		for f in nuevas:
			add_child(f)
			f.owner = duenio
			f.add_to_group(&"esbozo", true)
		var g := generar_relieve()
		if g.fraccion_navegable() > 0.0 and avisos.is_empty():
			break
		for f in nuevas:
			remove_child(f)
			f.free()
	regenerar()


func _formaciones_al_azar(s: int) -> Array[Node3D]:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var medio := tamano * 0.5 - Vector2(300, 300)
	var ocupados: Array[Vector3] = []  # x, z, radio
	var lista: Array[Node3D] = []
	var libre := func(p: Vector2, r: float) -> bool:
		for d in despliegues:
			if p.distance_to(d) < radio_despliegue + r:
				return false
		for o in ocupados:
			if p.distance_to(Vector2(o.x, o.y)) < (r + o.z) * 0.85:
				return false
		return true
	var colocar := func(r: float) -> Variant:
		for _i in 40:
			var p := Vector2(rng.randf_range(-medio.x, medio.x), rng.randf_range(-medio.y, medio.y))
			if libre.call(p, r):
				ocupados.append(Vector3(p.x, p.y, r))
				return p
		return null
	for k in mesetas:
		var r := rng.randf_range(250.0, 650.0)
		var p = colocar.call(r)
		if p == null:
			continue
		var m := FormacionMeseta.new()
		m.name = "Meseta%d" % (k + 1)
		m.radio = r
		m.altura = rng.randf_range(110.0, 320.0)
		m.alargamiento = rng.randf_range(1.0, 3.2)
		m.irregularidad = rng.randf_range(0.3, 0.6)
		m.semilla = rng.randi()
		m.position = Vector3(p.x, 0, p.y)
		m.rotation.y = rng.randf() * TAU
		lista.append(m)
	for k in grupos_agujas:
		var r := rng.randf_range(120.0, 320.0)
		var p = colocar.call(r)
		if p == null:
			continue
		var a := FormacionAgujas.new()
		a.name = "Agujas%d" % (k + 1)
		a.radio_grupo = r
		a.cantidad = rng.randi_range(4, 12)
		a.semilla = rng.randi()
		a.position = Vector3(p.x, 0, p.y)
		lista.append(a)
	for k in crestas:
		var largo := rng.randf_range(900.0, 2200.0)
		var p = colocar.call(largo * 0.35)
		if p == null:
			continue
		var c := FormacionCresta.new()
		c.name = "Cresta%d" % (k + 1)
		c.semilla = rng.randi()
		c.altura = rng.randf_range(100.0, 220.0)
		c.ancho = rng.randf_range(110.0, 220.0)
		c.pasos = rng.randf_range(0.2, 0.5)
		var curva := Curve3D.new()
		var dir := Vector2.from_angle(rng.randf() * TAU)
		var normal := Vector2(-dir.y, dir.x)
		for i in 4:
			var t := (i / 3.0 - 0.5) * largo
			var q: Vector2 = dir * t + normal * rng.randf_range(-0.15, 0.15) * largo
			curva.add_point(Vector3(q.x, 0, q.y), Vector3(-dir.x, 0, -dir.y) * largo * 0.12, Vector3(dir.x, 0, dir.y) * largo * 0.12)
		c.curve = curva
		c.position = Vector3(p.x, 0, p.y)
		lista.append(c)
	return lista


## ¿Se puede navegar en este punto del mundo?
func es_navegable(punto_mundo: Vector3) -> bool:
	if _usa_terreno():
		var h := PuenteTerrain3D.altura(terreno, punto_mundo)
		return not is_nan(h) and h - global_position.y < umbral_navegable
	if relieve == null:
		return false
	var l := global_transform.affine_inverse() * punto_mundo
	return relieve.es_navegable(Vector2(l.x, l.z))


## Metros de `desde` a la primera roca camino de `hasta`, o INF si no hay. Solo
## con relieve propio (`mide_roca`); Terrain3D no guarda las distancias.
func metros_hasta_roca(desde: Vector3, hasta: Vector3, paso_min: float) -> float:
	var al_mapa := global_transform.affine_inverse()
	var a := al_mapa * desde
	var b := al_mapa * hasta
	var parte := relieve.parte_hasta_roca(Vector2(a.x, a.z), Vector2(b.x, b.z), paso_min)
	return INF if parte == INF else parte * desde.distance_to(hasta)


func mide_roca() -> bool:
	return relieve != null and not _usa_terreno()


## Altura del relieve bajo un punto del mundo.
func altura_en(punto_mundo: Vector3) -> float:
	if _usa_terreno():
		return PuenteTerrain3D.altura(terreno, punto_mundo)
	if relieve == null:
		return 0.0
	var l := global_transform.affine_inverse() * punto_mundo
	return relieve.altura_en(Vector2(l.x, l.z)) + global_position.y


func _usa_terreno() -> bool:
	return is_instance_valid(terreno) and PuenteTerrain3D.disponible()


## Vuelca el borrador en un nodo Terrain3D hijo (lo crea si no existe) para
## esculpirlo y pintarlo a mano. Sobrescribe el terreno: lo esculpido se pierde.
## `directorio` vacío: res://escenas/mapas/terreno_<escena>.
func volcar_a_terrain3d(directorio: String = "") -> void:
	if not PuenteTerrain3D.disponible():
		push_error("[Abysmal] Instala Terrain3D desde AssetLib para volcar el mapa.")
		return
	if not is_instance_valid(terreno):
		var raiz := owner if owner else self
		var dir := directorio
		if dir.is_empty():
			dir = "res://escenas/mapas/terreno_%s" % (raiz.name.to_snake_case() if raiz != self else name.to_snake_case())
		var t := PuenteTerrain3D.crear_terreno("Terreno", dir, espaciado_terreno)
		add_child(t)
		t.owner = get_tree().edited_scene_root if Engine.is_editor_hint() and is_inside_tree() and get_tree().edited_scene_root else raiz
		terreno = t
	relieve = generar_relieve()
	PuenteTerrain3D.volcar(self, terreno)
	PuenteTerrain3D.guardar(terreno)
	_construir()
	print("[Abysmal] Mapa volcado a Terrain3D. Ya se puede esculpir y pintar.")


func _construir() -> void:
	if _contenedor:
		_contenedor.free()
	_contenedor = Node3D.new()
	_contenedor.name = "Relieve"
	add_child(_contenedor, false, Node.INTERNAL_MODE_BACK)
	if _usa_terreno():
		return
	var g := relieve
	var trozos_x := int(ceil(float(g.puntos.x - 1) / PUNTOS_POR_TROZO))
	var trozos_y := int(ceil(float(g.puntos.y - 1) / PUNTOS_POR_TROZO))
	for ty in trozos_y:
		for tx in trozos_x:
			var mi := MeshInstance3D.new()
			mi.name = "Trozo_%d_%d" % [tx, ty]
			mi.mesh = _malla_trozo(g, tx * PUNTOS_POR_TROZO, ty * PUNTOS_POR_TROZO)
			mi.material_override = material_roca
			_contenedor.add_child(mi)
	if crear_colision:
		_construir_colision(g)


func _malla_trozo(g: GeneradorRelieve, x0: int, y0: int) -> ArrayMesh:
	var x1 := mini(x0 + PUNTOS_POR_TROZO, g.puntos.x - 1)
	var y1 := mini(y0 + PUNTOS_POR_TROZO, g.puntos.y - 1)
	var w := x1 - x0 + 1
	var h := y1 - y0 + 1
	var verts := PackedVector3Array()
	var normales := PackedVector3Array()
	var colores := PackedColorArray()
	var uvs := PackedVector2Array()
	verts.resize(w * h)
	normales.resize(w * h)
	colores.resize(w * h)
	uvs.resize(w * h)
	var r := g.resolucion
	for y in h:
		for x in w:
			var gx := x0 + x
			var gy := y0 + y
			var i := y * w + x
			var gi := g.indice(gx, gy)
			verts[i] = Vector3(g.origen.x + gx * r, g.alturas[gi], g.origen.y + gy * r)
			# Normal por diferencias centrales.
			var hl := g.alturas[g.indice(maxi(gx - 1, 0), gy)]
			var hr := g.alturas[g.indice(mini(gx + 1, g.puntos.x - 1), gy)]
			var hd := g.alturas[g.indice(gx, maxi(gy - 1, 0))]
			var hu := g.alturas[g.indice(gx, mini(gy + 1, g.puntos.y - 1))]
			normales[i] = Vector3(hl - hr, 2.0 * r, hd - hu).normalized()
			colores[i] = Color(g.veta[gi], 0.0, 0.0, 1.0)
			uvs[i] = Vector2(gx, gy) * r * 0.01
	var indices := PackedInt32Array()
	for y in h - 1:
		for x in w - 1:
			var a := y * w + x
			var b := a + 1
			var c := a + w
			var d := c + 1
			indices.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normales
	arrays[Mesh.ARRAY_COLOR] = colores
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return malla


func _construir_colision(g: GeneradorRelieve) -> void:
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "Colision"
	cuerpo.collision_layer = capa_colision
	cuerpo.collision_mask = 0
	var forma := HeightMapShape3D.new()
	forma.map_width = g.puntos.x
	forma.map_depth = g.puntos.y
	forma.map_data = g.alturas
	var cs := CollisionShape3D.new()
	cs.shape = forma
	# HeightMapShape3D va centrado y con 1 m entre puntos: se escala a la resolución.
	cs.scale = Vector3(g.resolucion, 1.0, g.resolucion)
	cuerpo.add_child(cs)
	_contenedor.add_child(cuerpo)
