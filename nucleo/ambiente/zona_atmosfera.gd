## Zona circular del tablero con su propia atmósfera (una fumarola viva, una zona
## muerta, la boca de una sima...). El nodo Atmosfera mezcla su perfil cuando el
## foco de la cámara entra en ella.
@tool
@icon("res://nucleo/ambiente/iconos/zona_atmosfera.svg")
class_name ZonaAtmosfera
extends Node3D

const GRUPO := &"zonas_atmosfera"

@export var perfil: PerfilAtmosfera:
	set(v):
		perfil = v
		_dibujar_aro()
## Radio en metros donde la zona manda del todo.
@export_range(1.0, 5000.0, 1.0, "suffix:m") var radio: float = 250.0:
	set(v):
		radio = v
		_dibujar_aro()
## Metros de transición hacia fuera del radio.
@export_range(0.0, 5000.0, 1.0, "suffix:m") var borde: float = 200.0:
	set(v):
		borde = v
		_dibujar_aro()
## Cuánto manda como máximo (1 = todo el perfil).
@export_range(0.0, 1.0, 0.01) var intensidad: float = 1.0

var _aro: MeshInstance3D


func _enter_tree() -> void:
	add_to_group(GRUPO)
	_dibujar_aro()


## Peso de la zona (0 a 1) en un punto del mundo. Solo cuenta el plano XZ.
func peso_en(punto: Vector3) -> float:
	var centro := global_position if is_inside_tree() else position
	var d := Vector2(punto.x - centro.x, punto.z - centro.z).length()
	if d <= radio:
		return intensidad
	if borde <= 0.0:
		return 0.0
	return intensidad * (1.0 - smoothstep(radio, radio + borde, d))


## En el editor dibuja dos aros: el radio y el final del borde.
func _dibujar_aro() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _aro == null:
		_aro = MeshInstance3D.new()
		_aro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_aro, false, Node.INTERNAL_MODE_BACK)
	var m := ImmediateMesh.new()
	var color := Color(0.4, 1.0, 0.7)
	if perfil:
		color = perfil.color_motas
	for r in [radio, radio + borde]:
		m.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		m.surface_set_color(color)
		for i in 65:
			var a := TAU * i / 64.0
			m.surface_add_vertex(Vector3(cos(a) * r, 2.0, sin(a) * r))
		m.surface_end()
		color.a = 0.35
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	_aro.mesh = m
	_aro.material_override = mat
