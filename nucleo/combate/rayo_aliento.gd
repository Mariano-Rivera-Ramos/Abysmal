## El Aliento de Batis en el agua: un rayo de lava que corre hasta el punto
## elegido, colapsa en una bola de luz y burbujas y estalla. La bola ilumina
## la zona unos segundos. `llego` avisa en el momento de la explosión.
class_name RayoAliento
extends Node3D

signal llego(punto: Vector3)

const SHADER_LAVA := preload("res://nucleo/combate/lava.gdshader")
const SHADER_RESPLANDOR := preload("res://nucleo/combate/resplandor_haz.gdshader")
## Radio del resplandor tenue respecto al del rayo.
const RESPLANDOR := 3.5
const T_AVANCE := 0.45
const T_FIJO := 1.6
const T_COLAPSO := 2.3

var desde := Vector3.ZERO
var hasta := Vector3.FORWARD
var ancho := 20.0
var radio_explosion := 80.0
var radio_luz := 260.0
var duracion_luz := 5.0
var color := Color(1.0, 0.35, 0.08)

var _t := 0.0
var _largo := 1.0
var _haz: MeshInstance3D
var _mat: ShaderMaterial
var _alma: MeshInstance3D
var _resplandor: MeshInstance3D
var _mat_resplandor: ShaderMaterial
var _luces: Array[OmniLight3D] = []
var _hervor: CPUParticles3D
var _bola: Destello
var _estallo := false


func _ready() -> void:
	global_position = desde
	_largo = maxf(desde.distance_to(hasta), 1.0)
	look_at(hasta, Vector3.UP)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER_LAVA
	_haz = _cilindro(ancho * 0.5, _mat)
	_alma = _cilindro(ancho * 0.12, EfectosArmas.material_aditivo(Color(1.0, 0.6, 0.25), 0.8))
	# Una línea tenue alrededor del rayo: el agua que brilla a su paso.
	_mat_resplandor = ShaderMaterial.new()
	_mat_resplandor.shader = SHADER_RESPLANDOR
	_mat_resplandor.set_shader_parameter("color", color)
	_mat_resplandor.set_shader_parameter("punta", ancho * 2.5)
	_resplandor = _cilindro(ancho * 0.5 * RESPLANDOR, _mat_resplandor)
	# Luces a lo largo del rayo: alumbra todo lo que pasa cerca.
	for i in 6:
		var l := OmniLight3D.new()
		l.light_color = color
		l.omni_range = ancho * 4.0
		l.light_energy = 0.0
		l.position.z = -_largo * (i + 0.5) / 6.0
		SistemaVision.luz_reveladora(l)
		add_child(l)
		_luces.append(l)
		# Foco visual (no abre más niebla): el rayo alumbra cascos y roca cercanos.
		FocoLuz.seguir(l, 8.0, 2.0, Vector3.ZERO, 1.5, true)
	# El agua hierve a lo largo del rayo.
	_hervor = EfectosArmas.burbujas(int(clampf(_largo * 1.5, 200.0, 2500.0)), 4.0, ancho * 0.12, color)
	_hervor.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_hervor.emission_box_extents = Vector3(ancho * 0.45, ancho * 0.45, _largo * 0.5)
	_hervor.position.z = -_largo * 0.5
	_hervor.spread = 180.0
	_hervor.initial_velocity_max = ancho * 0.4
	add_child(_hervor)
	_hervor.emitting = true
	EfectosArmas.destello(get_parent(), desde, ancho * 1.4, Color(1.0, 0.75, 0.4), ancho * 12.0, 0.5, 10.0)


func _cilindro(radio: float, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radio
	c.bottom_radius = radio
	c.height = 1.0
	c.radial_segments = 24
	c.rings = 1
	c.cap_top = false
	c.cap_bottom = false
	m.mesh = c
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.rotation_degrees.x = -90.0
	add_child(m)
	return m


## Coloca el tramo visible del rayo entre `ini` y `fin` (en metros desde la boca).
func _tramo(ini: float, fin: float, grosor: float) -> void:
	var largo := maxf(fin - ini, 0.01)
	_mat_resplandor.set_shader_parameter("largo", largo)
	for m in [_haz, _alma, _resplandor]:
		m.position.z = -(ini + largo * 0.5)
		m.scale = Vector3(grosor, largo, grosor)


func _process(delta: float) -> void:
	_t += delta
	if _t < T_AVANCE:
		var k := _t / T_AVANCE
		_tramo(0.0, _largo * k, 0.6 + 0.4 * k)
		_encender_luces(_largo * k, 1.0)
	elif _t < T_FIJO:
		var parpadeo := 0.9 + 0.1 * sin(_t * 40.0)
		_tramo(0.0, _largo, parpadeo)
		_encender_luces(_largo, parpadeo)
	elif _t < T_COLAPSO:
		# El rayo se recoge hacia el punto y se acumula en una bola de luz.
		var k := (_t - T_FIJO) / (T_COLAPSO - T_FIJO)
		var e := k * k
		_tramo(_largo * e, _largo, 1.0 - 0.7 * k)
		_encender_luces(_largo, 1.0 - k)
		_hervor.emitting = false
		if _bola == null:
			_bola = EfectosArmas.destello(get_parent(), hasta, ancho, Color(1.0, 0.7, 0.35), radio_luz * 0.5, (T_COLAPSO - T_FIJO) + 0.25, 12.0)
		if is_instance_valid(_bola):
			_bola.tamano = ancho * (1.0 + 2.5 * k)
	elif not _estallo:
		_estallo = true
		_haz.visible = false
		_alma.visible = false
		_resplandor.visible = false
		for l in _luces:
			l.light_energy = 0.0
		EfectosArmas.explosion(get_parent(), hasta, radio_explosion * 0.75, Color(1.0, 0.42, 0.1), radio_luz, duracion_luz)
		llego.emit(hasta)
	elif _t > T_COLAPSO + 5.0:
		queue_free()
	_mat.set_shader_parameter("opacidad", 1.0)


func _encender_luces(hasta_metros: float, f: float) -> void:
	_mat_resplandor.set_shader_parameter("intensidad", f)
	for l in _luces:
		l.light_energy = 6.0 * f if -l.position.z <= hasta_metros else 0.0
