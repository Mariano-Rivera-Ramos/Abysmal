## Explosión submarina: un estallido de luz, una bola de espuma de burbujas
## que crece, se enfría y sube, y burbujas sueltas que quedan flotando.
class_name ExplosionSubmarina
extends Node3D

const SHADER := preload("res://nucleo/combate/explosion.gdshader")

var radio := 4.0
var color_nucleo := Color(1.0, 0.45, 0.2)
var radio_luz := 30.0
var duracion_luz := 1.0
var con_brasas := true

var _t := 0.0
var _vida_bola := 1.0
var _bola: MeshInstance3D
var _mat: ShaderMaterial
var _luz: OmniLight3D
var _energia := 8.0


func _ready() -> void:
	# Las grandes duran más: una burbuja de 80 m tarda en deshacerse.
	_vida_bola = clampf(0.7 + sqrt(radio) * 0.35, 0.8, 6.0)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("color_nucleo", color_nucleo)
	_mat.set_shader_parameter("semilla", randf() * 10.0)
	_bola = MeshInstance3D.new()
	var esfera := SphereMesh.new()
	esfera.radius = 1.0
	esfera.height = 2.0
	esfera.radial_segments = 32
	esfera.rings = 16
	_bola.mesh = esfera
	_bola.material_override = _mat
	_bola.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bola.scale = Vector3.ONE * radio * 0.15
	add_child(_bola)
	_luz = OmniLight3D.new()
	_luz.light_color = color_nucleo.lerp(Color.WHITE, 0.35)
	_luz.omni_range = radio_luz
	_luz.omni_attenuation = 1.4
	_luz.shadow_enabled = false
	_energia = 6.0 + minf(radio, 40.0) * 0.2
	_luz.light_energy = _energia
	SistemaVision.luz_reveladora(_luz)
	add_child(_luz)
	# Burbujas que escapan de la bola y se quedan subiendo.
	var cantidad := clampi(int(radio * 18.0), 24, 600)
	var b := EfectosArmas.burbujas(cantidad, _vida_bola * 3.0, clampf(radio * 0.12, 0.15, 6.0), color_nucleo * 0.6)
	b.one_shot = true
	b.explosiveness = 0.85
	b.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	b.emission_sphere_radius = radio * 0.6
	b.direction = Vector3.UP
	b.spread = 180.0
	b.initial_velocity_min = radio * 0.6
	b.initial_velocity_max = radio * 2.0
	b.damping_min = radio * 1.0
	b.damping_max = radio * 2.5
	add_child(b)
	b.emitting = true
	if con_brasas:
		var c := EfectosArmas.chispas(clampi(int(radio * 6.0), 10, 200), 0.6, radio * 4.0, clampf(radio * 0.05, 0.08, 2.5), color_nucleo)
		add_child(c)
		c.emitting = true


func _process(delta: float) -> void:
	_t += delta
	# Estallido: la bola se infla casi al instante y luego crece despacio.
	var k := clampf(_t / _vida_bola, 0.0, 1.0)
	var inflado := 1.0 - pow(1.0 - clampf(_t / 0.12, 0.0, 1.0), 3.0)
	var s := radio * (0.15 + 0.7 * inflado + 0.3 * k)
	_bola.scale = Vector3(s, s * (1.0 - 0.1 * k), s)
	_bola.position.y = radio * 0.4 * k * k
	_mat.set_shader_parameter("progreso", k)
	_mat.set_shader_parameter("calor", pow(1.0 - k, 2.5) * 1.5)
	_mat.set_shader_parameter("opacidad", 1.0 - smoothstep(0.55, 1.0, k))
	_bola.visible = k < 1.0
	var kl := clampf(_t / maxf(duracion_luz, 0.05), 0.0, 1.0)
	_luz.light_energy = _energia * pow(1.0 - kl, 2.0)
	_luz.omni_range = radio_luz * (0.6 + 0.4 * (1.0 - kl))
	if _t > _vida_bola * 4.0 + 0.5:
		queue_free()
