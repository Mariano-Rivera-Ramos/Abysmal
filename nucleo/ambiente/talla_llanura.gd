## Abre una llanura abisal o una cuenca dentro de un MapaAbismo: un espacio ancho
## y sin paredes, de forma irregular. Muévela y escálala desde el editor.
@tool
@icon("res://nucleo/ambiente/iconos/talla_llanura.svg")
class_name TallaLlanura
extends Node3D

## Radio medio en metros.
@export_range(20.0, 5000.0, 1.0, "suffix:m") var radio: float = 400.0:
	set(v):
		radio = v
		_avisar()
## 0 = círculo; 1 = muy irregular.
@export_range(0.0, 0.9, 0.01) var irregularidad: float = 0.35:
	set(v):
		irregularidad = v
		_avisar()
@export var semilla: int = 0:
	set(v):
		semilla = v
		_avisar()


func _enter_tree() -> void:
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_avisar()


func tallar(gen: GeneradorRelieve, al_mapa: Transform3D) -> void:
	var t := global_transform if is_inside_tree() else transform
	var local := al_mapa * t.origin
	var escala := t.basis.get_scale()
	var r_base := radio * maxf(escala.x, escala.z)
	var ruido := FastNoiseLite.new()
	ruido.seed = semilla
	ruido.frequency = 0.9
	var radios := PackedFloat32Array()
	var n := 48
	for k in n:
		var a := TAU * k / n
		# Ruido sobre el círculo para que el contorno cierre sin costura.
		var v := ruido.get_noise_2d(cos(a), sin(a))
		radios.append(r_base * (1.0 + v * irregularidad))
	gen.estampar_radial(Vector2(local.x, local.z), radios)


func _avisar() -> void:
	var padre := get_parent()
	if padre and padre.has_method(&"pedir_regeneracion"):
		padre.pedir_regeneracion()
