## Base de lo que se talla en un MapaAbismo alrededor de un punto: las formaciones
## de roca que se levantan sobre el fondo (modo fondo abisal) y las llanuras que se
## abren en la roca. Cada una sabe tallarse en el generador. Las que siguen una
## curva parten de TallaCurva.
@tool
class_name Formacion
extends Node3D

@export var semilla: int = 0:
	set(v):
		semilla = v
		_avisar()


func _enter_tree() -> void:
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_avisar()


## Cada formación lo implementa.
func tallar(_gen: GeneradorRelieve, _al_mapa: Transform3D) -> void:
	pass


func _avisar() -> void:
	avisar_al_mapa(self)


## Pide al mapa del que cuelga `talla` que se regenere.
static func avisar_al_mapa(talla: Node) -> void:
	var padre := talla.get_parent()
	if padre and padre.has_method(&"pedir_regeneracion"):
		padre.pedir_regeneracion()


## Centro (X, Z) y giro de la formación en coordenadas del mapa.
func _centro_y_giro(al_mapa: Transform3D) -> Array:
	var t := global_transform if is_inside_tree() else transform
	var l := al_mapa * t
	var eje := l.basis.x
	return [Vector2(l.origin.x, l.origin.z), atan2(eje.z, eje.x), l.basis.get_scale()]


## Contorno orgánico: radios por ángulo con ruido fractal y forma de elipse.
## `alargamiento` estira la elipse a lo largo del eje X propio (girado `giro`).
static func radios_organicos(s: int, radio: float, irregularidad: float, alargamiento: float = 1.0, giro: float = 0.0, n: int = 72) -> PackedFloat32Array:
	var ruido := FastNoiseLite.new()
	ruido.seed = s
	ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ruido.frequency = 0.5
	ruido.fractal_octaves = 3
	ruido.fractal_gain = 0.4
	# Deformación del dominio: lóbulos y entrantes en vez de picos de estrella.
	ruido.domain_warp_enabled = true
	ruido.domain_warp_amplitude = 0.8
	ruido.domain_warp_frequency = 0.4
	var a := radio * sqrt(maxf(alargamiento, 0.1))
	var b := radio / sqrt(maxf(alargamiento, 0.1))
	var radios := PackedFloat32Array()
	for k in n:
		var ang := TAU * k / n
		var th := ang - giro
		var r_elipse := a * b / sqrt(pow(b * cos(th), 2) + pow(a * sin(th), 2))
		# Ruido leído sobre un círculo: el contorno cierra sin costura.
		var v := ruido.get_noise_2d(cos(ang) * 1.5, sin(ang) * 1.5)
		radios.append(maxf(r_elipse * (1.0 + v * irregularidad * 1.4), radio * 0.2))
	return radios
