## Fogonazo: una esfera que suma luz y una luz puntual que se apagan rápido.
## Su tamaño no depende de la distancia al blanco (biblia: armas).
class_name Destello
extends Node3D

var tamano := 1.0
var color := Color(1.0, 0.4, 0.15)
var alcance_luz := 20.0
var duracion := 0.12
var energia_luz := 4.0

var _t := 0.0
var _malla: MeshInstance3D
var _luz: OmniLight3D


func _ready() -> void:
	_malla = MeshInstance3D.new()
	var esfera := SphereMesh.new()
	esfera.radius = 0.5
	esfera.height = 1.0
	esfera.radial_segments = 12
	esfera.rings = 6
	_malla.mesh = esfera
	_malla.material_override = EfectosArmas.material_aditivo(color, 3.0)
	_malla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_malla.scale = Vector3.ONE * tamano
	add_child(_malla)
	_luz = OmniLight3D.new()
	_luz.light_color = color
	_luz.omni_range = alcance_luz
	_luz.light_energy = energia_luz
	_luz.shadow_enabled = false
	SistemaVision.luz_reveladora(_luz)
	add_child(_luz)


func _process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / duracion, 0.0, 1.0)
	var queda := 1.0 - k
	_malla.scale = Vector3.ONE * tamano * (0.6 + 0.6 * k)
	_malla.transparency = k
	_luz.light_energy = energia_luz * queda * queda
	if k >= 1.0:
		queue_free()
