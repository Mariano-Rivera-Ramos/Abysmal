## Generador de explosiones: una sola puerta para todo lo que estalla bajo el
## agua (golpes directos, torpedos, minas, derribos, secundarias). Lee una
## receta (ExplosionDef) y la arma con las piezas que ya existen:
##   Destello (fogonazo) · ExplosionSubmarina (pulso de burbuja y onda) ·
##   ImplosionHelada (disco que se llena, se desploma y deja escarcha) · ImpactoCasco (chispazo, vapor y metal) · columna de burbujas que sube
##   (en espera) · y una cadena de secundarias.
##
## Lo que cambia al detonar:
##   escala            tamaño de esta detonación (1 = el de la receta). Para
##                     la caída con la distancia del tirador, usa
##                     escala_a_distancia(arma, distancia).
##   color             el del arma o el elemento (negro = el de la receta).
##   normal            hacia fuera del casco: hacia ahí saltan las gotas.
##   distancia_casco   metros entre la carga y el casco más cercano (-1 =
##                     no se sabe). Lejos del casco no hay metal: solo agua.
##
## Uso:
##   GeneradorExplosiones.detonar(mundo, punto, ExplosionDef.preset(ExplosionDef.Detonacion.MINA))
##   GeneradorExplosiones.detonar(mundo, punto, GeneradorExplosiones.receta_arma(arma, ExplosionDef.Detonacion.CONTACTO), escala, color, -direccion)
class_name GeneradorExplosiones
extends Node3D

const SONIDO_DERRIBO := preload("res://datos/sonidos/torpedo_derribado.tres")

var receta: ExplosionDef
var escala := 1.0
var color := Color.BLACK
var normal := Vector3.UP
var distancia_casco := -1.0
## Punto de la detonación en el mundo (se fija antes de entrar al árbol).
var punto := Vector3.ZERO

var _t := 0.0
var _cadena: Array[float] = []
var _rng := RandomNumberGenerator.new()

static var _recetas_arma := {}


## Detona `receta` en `pos` (coordenadas del mundo) bajo `padre`. Devuelve el
## nodo del generador, que se borra solo cuando acaba la cadena.
static func detonar(padre: Node, pos: Vector3, receta_: ExplosionDef, escala_: float = 1.0, color_: Color = Color.BLACK, normal_: Vector3 = Vector3.UP, distancia_casco_: float = -1.0) -> GeneradorExplosiones:
	var g := GeneradorExplosiones.new()
	g.receta = receta_
	g.escala = maxf(escala_, 0.01)
	g.color = color_
	g.normal = normal_.normalized() if normal_.length() > 0.01 else Vector3.UP
	g.distancia_casco = distancia_casco_
	g.punto = pos
	padre.add_child(g)
	g.global_position = pos
	return g


## Receta para el proyectil de un arma: tamaño y luz salen del ProyectilDef;
## las piezas, de la forma de detonar. Se guarda para no crearla en cada tiro.
static func receta_arma(arma: ArmaDef, tipo: ExplosionDef.Detonacion) -> ExplosionDef:
	var clave := "%d_%d" % [arma.get_instance_id(), tipo]
	if _recetas_arma.has(clave):
		return _recetas_arma[clave]
	var d := ExplosionDef.preset(tipo)
	var p := arma.proyectil
	if p != null:
		d.nombre = "%s (%s)" % [p.nombre, d.nombre]
		d.radio = maxf(p.radio_explosion, 0.5)
		d.luz_por_metro = p.radio_luz_impacto / d.radio
		d.duracion_luz = p.duracion_luz_impacto
		d.sonido = p.sonido
		if tipo == ExplosionDef.Detonacion.DERRIBO:
			d.sonido = SONIDO_DERRIBO
			d.radio *= 0.45
			d.luz_por_metro *= 1.1
			d.duracion_luz = minf(d.duracion_luz, 1.0)
	_recetas_arma[clave] = d
	return d


## Escala de una detonación a `distancia` metros del tirador: la misma caída
## que la luz del impacto (biblia: el ataque pierde fuerza con la distancia).
static func escala_a_distancia(arma: ArmaDef, distancia: float) -> float:
	if arma == null or arma.proyectil == null or arma.proyectil.radio_luz_impacto <= 0.0:
		return 1.0
	return arma.radio_luz_a_distancia(distancia) / arma.proyectil.radio_luz_impacto


func _ready() -> void:
	if receta == null:
		receta = ExplosionDef.preset(ExplosionDef.Detonacion.CONTACTO)
	if color == Color.BLACK:
		color = receta.color
	_rng.randomize()
	var r := receta.radio * escala
	var radio_luz := r * receta.luz_por_metro
	var duracion_luz := receta.duracion_luz * clampf(sqrt(escala), 0.4, 2.0)
	var pos := punto
	var mundo := get_parent()
	var revienta_en := -1.0
	if receta.con_destello and receta.tamano_destello > 0.0:
		EfectosArmas.destello(mundo, pos, r * receta.tamano_destello * EfectosArmas.ESCALA_ESTALLIDOS, color, radio_luz * 0.4, clampf(0.08 + r * 0.004, 0.08, 0.3), 3.0)
	if receta.con_pulso:
		var e := ExplosionSubmarina.new()
		e.radio = r
		e.color_nucleo = color
		e.radio_luz = radio_luz
		e.duracion_luz = duracion_luz
		e.con_brasas = receta.con_brasas
		e.con_onda = receta.con_onda
		e.escala_onda = receta.escala_onda
		e.escala_duracion = receta.escala_duracion
		e.escala_burbujas = receta.escala_burbujas
		mundo.add_child(e)
		e.global_position = pos
	if receta.con_implosion:
		var im := ImplosionHelada.new()
		im.radio = r
		im.color = color
		im.radio_luz = radio_luz
		im.duracion_luz = duracion_luz
		im.escala_duracion = receta.escala_duracion
		im.escala_burbujas = receta.escala_burbujas
		mundo.add_child(im)
		im.global_position = pos
		revienta_en = im.segundos_hasta_reventar()
	if receta.con_metal and _pegada_al_casco(r) and ImpactoCasco.hay_atlas():
		var i := ImpactoCasco.new()
		# Con pulso, el metal es la parte del casco que salta; sin él, es todo.
		i.radio = r * (0.45 if receta.con_pulso else 1.0)
		i.color = color
		i.radio_luz = radio_luz * (0.35 if receta.con_pulso else 1.0)
		i.duracion_luz = duracion_luz * (0.5 if receta.con_pulso else 1.0)
		i.normal = normal
		mundo.add_child(i)
		i.global_position = pos
	elif receta.con_metal and not receta.con_pulso:
		# Sin atlas de impacto: una explosión pequeña como antes.
		EfectosArmas.explosion(mundo, pos, r, color, radio_luz, duracion_luz)
	if receta.con_columna and r >= receta.radio_min_columna:
		_burbujas_columna(mundo, pos, r)
	Sonidos.tocar(self, pos, receta.sonido if receta.sonido else Sonidos.de_explosion(r), revienta_en)
	SistemaVision.destello_revelador(pos, radio_luz, receta.segundos_revela)
	for k in receta.secundarias:
		_cadena.append(_rng.randf_range(0.15, 1.0) * receta.segundos_cadena)
	_cadena.sort()
	if _cadena.is_empty():
		set_process(false)
		queue_free.call_deferred()


## La carga está pegada al casco (o no se sabe): salta metal.
func _pegada_al_casco(r: float) -> bool:
	return distancia_casco < 0.0 or distancia_casco <= r * 0.35


## Único punto de llamada a la columna de burbujas que sube. El generador de
## burbujas ascendentes está en espera (PF: standby/burbujas-ascendentes/):
## por ahora no sale nada; al recuperarlo, aquí va
## EfectosArmas.burbujas_explosion(mundo, pos, r, color).
func _burbujas_columna(_mundo: Node, _pos: Vector3, _r: float) -> void:
	pass


func _process(delta: float) -> void:
	_t += delta
	while not _cadena.is_empty() and _t >= _cadena[0]:
		_cadena.pop_front()
		_secundaria()
	if _cadena.is_empty():
		queue_free()


func _secundaria() -> void:
	var d: ExplosionDef = receta.duplicate()
	d.secundarias = 0
	d.con_columna = receta.con_columna and _rng.randf() < 0.35
	d.radio_min_columna = 0.0
	d.segundos_revela = 0.2
	var s := _rng.randf_range(0.5, 1.0) * receta.escala_secundarias
	var c := receta.color_secundarias if receta.color_secundarias != Color.BLACK else color
	var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.4, 0.6), _rng.randf_range(-1, 1)).normalized()
	var off := dir * receta.radio * escala * receta.dispersion_cadena * _rng.randf_range(0.3, 1.0)
	detonar(get_parent(), punto + off, d, escala * s, c, dir, distancia_casco)
