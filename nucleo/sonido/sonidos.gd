## Los sonidos de una escena: un grupo de voces que se reutilizan, con un tope para
## que una batalla grande no las acumule sin fin. Cuando están todas ocupadas, la que
## menos se oye deja su sitio si lo nuevo suena más.
##
##   Sonidos.tocar(nodo, punto, load("res://datos/sonidos/torpedo.tres"))
##
## Se oyen desde la cámara y se paran con la escena. En las pantallitas del glosario
## (SubViewport) no suenan: su mundo no tiene oyente.
class_name Sonidos
extends Node3D

const MAX_VOCES := 24
## De ellas, las que pueden ser disparos: así no les quitan el sitio a las explosiones.
const MAX_DISPAROS := 8
const BUS_DISPAROS := &"Disparos"
const BUS_SONAR := &"Sonar"
const CANON_LIGERO := preload("res://datos/sonidos/canon_ligero.tres")
const CANON_PESADO := preload("res://datos/sonidos/canon_pesado.tres")
const TORPEDO := preload("res://datos/sonidos/torpedo.tres")

var _voces: Array[AudioStreamPlayer3D] = []


## Toca `sonido` en `punto`, en la escena de `donde`. `revienta_en`: segundos que
## faltan para que reviente lo que se ve (-1 = ya); si es menos de lo que tarda la
## toma, empieza por en medio para que el golpe caiga a la vez.
static func tocar(donde: Node3D, punto: Vector3, sonido: SonidoDef, revienta_en := -1.0) -> void:
	if sonido == null or sonido.tomas.is_empty():
		return
	var escena := EfectosArmas.escena_de(donde)
	var s := escena.get_node_or_null(^"Sonidos") as Sonidos
	if s == null:
		s = Sonidos.new()
		s.name = "Sonidos"
		escena.add_child(s)
		AjustesBatalla.aplicar_volumen()
	s._tocar(punto, sonido, maxf(sonido.golpe - revienta_en / Engine.time_scale, 0.0) if revienta_en >= 0.0 else 0.0)


## El sonido de una explosión de `radio` metros que no trae el suyo.
static func de_explosion(radio: float) -> SonidoDef:
	if radio < 14.0:
		return CANON_LIGERO
	return CANON_PESADO if radio < 22.0 else TORPEDO


func _tocar(punto: Vector3, sonido: SonidoDef, desde: float) -> void:
	var camara := get_viewport().get_camera_3d()
	var oido := camara.global_position if camara else punto
	var voz := _voz_para(_fuerza(sonido.volumen, sonido.metros_pleno, oido.distance_to(punto)), oido, sonido.bus)
	if voz == null:
		return
	voz.stream = sonido.otra_toma()
	voz.bus = sonido.bus
	voz.volume_db = sonido.volumen
	# El tope incluye el volumen: así, de cerca, no pasa del suyo.
	voz.max_db = sonido.volumen
	voz.unit_size = sonido.metros_pleno
	voz.global_position = punto
	voz.play(desde)


## Una voz libre o, sin ninguna, la que menos se oye desde `oido` si es menos que
## `fuerza`. Con el cupo de disparos lleno, un disparo solo le quita el sitio a otro.
## Al ping no se le corta: solo hay uno cada varios segundos y avisa de algo.
func _voz_para(fuerza: float, oido: Vector3, bus: StringName) -> AudioStreamPlayer3D:
	var disparos := _voces.filter(func(v: AudioStreamPlayer3D) -> bool: return v.playing and v.bus == BUS_DISPAROS)
	var sin_cupo := bus == BUS_DISPAROS and disparos.size() >= MAX_DISPAROS
	var floja: AudioStreamPlayer3D = null
	var menos := fuerza
	for v: AudioStreamPlayer3D in (disparos if sin_cupo else _voces):
		if not v.playing:
			return v
		if v.bus == BUS_SONAR:
			continue
		# Todas se van apagando: cuenta lo que les queda.
		var queda := 1.0 - v.get_playback_position() / maxf(v.stream.get_length(), 0.01)
		var f := _fuerza(v.volume_db, v.unit_size, oido.distance_to(v.global_position)) * queda
		if f < menos:
			menos = f
			floja = v
	if sin_cupo or _voces.size() >= MAX_VOCES:
		return floja
	var nueva := AudioStreamPlayer3D.new()
	# Sin el filtro de agudos con la distancia: las tomas ya suenan a través del agua.
	nueva.attenuation_filter_cutoff_hz = 20500.0
	nueva.panning_strength = 0.6
	add_child(nueva)
	_voces.append(nueva)
	return nueva


## Cuánto se oye a `metros` (1 = 0 dB).
static func _fuerza(volumen: float, metros_pleno: float, metros: float) -> float:
	return db_to_linear(volumen) * minf(1.0, metros_pleno / maxf(metros, 1.0))
