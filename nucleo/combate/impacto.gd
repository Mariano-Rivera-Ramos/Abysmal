## Impacto de un disparo en un casco: chispazo del color del arma, chorro de
## vapor que se abre (el agua hierve contra el metal), gotas de metal fundido
## que salen disparadas y caen apagándose, y burbujas que suben. El vapor y el
## metal vienen de un atlas renderizado en Blender
## (herramientas/blender/efectos_armas.py); las partículas le dan volumen.
class_name ImpactoCasco
extends Node3D

const SHADER_ATLAS := preload("res://nucleo/combate/efecto_atlas.gdshader")
const RUTA_ATLAS := "res://datos/efectos/impacto.png"
## Lado del cuadro del atlas respecto al radio del impacto.
const LADO_ATLAS := 3.0
const COLOR_METAL := Color(1.0, 0.5, 0.18)

var radio := 4.0
var color := Color(1.0, 0.45, 0.2)
var radio_luz := 30.0
var duracion_luz := 0.8
## Hacia dónde salen las gotas (la normal aproximada del casco: de vuelta al tirador).
var normal := Vector3.UP
## Contra la roca no hay metal fundido: chispas y polvo (efecto de Effekseer).
var contra_roca := false

var _t := 0.0
var _vida := 1.0
var _cuadro: MeshInstance3D
var _mat: ShaderMaterial
var _luz: OmniLight3D
var _energia := 6.0
var _semilla := randf() * TAU
var _effekseer_lanzado := false

static var _malla_gota: SphereMesh


static func hay_atlas() -> bool:
	return ResourceLoader.exists(RUTA_ATLAS)


func _ready() -> void:
	_vida = clampf(0.7 + sqrt(radio) * 0.2, 0.7, 2.0)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER_ATLAS
	_mat.set_shader_parameter("atlas", EfectosArmas.textura(RUTA_ATLAS))
	_mat.set_shader_parameter("columnas", 8)
	_mat.set_shader_parameter("filas", 4)
	_mat.set_shader_parameter("color_nucleo", color)
	_mat.set_shader_parameter("energia_calor", 3.0)
	_mat.set_shader_parameter("color_metal", COLOR_METAL)
	_mat.set_shader_parameter("suavizado", maxf(radio * 0.5, 0.3))
	_mat.set_shader_parameter("adelanto", radio * 0.5)
	_cuadro = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_cuadro.mesh = quad
	_cuadro.material_override = _mat
	_cuadro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cuadro.scale = Vector3.ONE * radio * LADO_ATLAS
	_cuadro.extra_cull_margin = radio * 2.0
	add_child(_cuadro)
	_luz = OmniLight3D.new()
	_luz.light_color = color.lerp(Color.WHITE, 0.3)
	_luz.omni_range = radio_luz
	_luz.omni_attenuation = 1.6
	_luz.shadow_enabled = false
	_energia = 5.0 + minf(radio, 20.0) * 0.2
	_luz.light_energy = _energia
	SistemaVision.luz_reveladora(_luz)
	add_child(_luz)
	FocoLuz.seguir(_luz, 10.0, 2.5, (normal + Vector3.UP).normalized() * clampf(radio * 2.0, 6.0, 25.0), 2.0)
	# Chispas del color del arma: muy rápidas.
	var c := EfectosArmas.chispas(clampi(int(radio * 4.0), 6, 60), 0.35, radio * 5.0, clampf(radio * 0.04, 0.05, 0.5), color)
	var cg := EfectosArmas.a_gpu(c, EfectosArmas.caja(radio * 6.0))
	add_child(cg)
	cg.emitting = true
	# Gotas de metal fundido: salen hacia el tirador, el agua las frena y caen.
	var gotas := EfectosArmas.a_gpu(_gotas(), EfectosArmas.caja(radio * 8.0))
	# La dirección va en el giro del emisor: así todos los impactos comparten el
	# material de proceso, en vez de fabricar y guardar uno por cada dirección.
	gotas.basis = Basis.IDENTITY if normal.is_equal_approx(Vector3.UP) else Basis(_giro_desde_arriba(normal))
	add_child(gotas)
	gotas.emitting = true
	# Vapor que sube: burbujas calientes del color del arma.
	var b := EfectosArmas.burbujas(clampi(int(radio * 6.0), 8, 90), 2.5, clampf(radio * 0.08, 0.1, 1.2), color * 0.7)
	b.one_shot = true
	b.explosiveness = 0.9
	b.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	b.emission_sphere_radius = radio * 0.3
	b.spread = 180.0
	b.initial_velocity_min = radio * 0.5
	b.initial_velocity_max = radio * 1.6
	b.damping_min = radio * 1.2
	b.damping_max = radio * 2.5
	var bg := EfectosArmas.a_gpu(b, EfectosArmas.caja(radio * 6.0))
	add_child(bg)
	bg.emitting = true


static func _giro_desde_arriba(n: Vector3) -> Quaternion:
	if n.dot(Vector3.UP) < -0.999:
		return Quaternion(Vector3.RIGHT, PI)
	return Quaternion(Vector3.UP, n)


func _gotas() -> CPUParticles3D:
	if _malla_gota == null:
		_malla_gota = SphereMesh.new()
		_malla_gota.radial_segments = 6
		_malla_gota.rings = 3
		_malla_gota.radius = 0.5
		_malla_gota.height = 1.0
	var p := CPUParticles3D.new()
	p.amount = clampi(int(radio * 2.5), 5, 40)
	p.lifetime = 1.6
	p.one_shot = true
	p.explosiveness = 0.95
	p.mesh = _malla_gota
	p.material_override = EfectosArmas.material_aditivo(COLOR_METAL, 3.0)
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = radio * 1.5
	p.initial_velocity_max = radio * 4.0
	p.damping_min = radio * 1.5
	p.damping_max = radio * 3.0
	# El metal pesa más que el agua: cae despacio.
	p.gravity = Vector3(0.0, -radio * 0.8, 0.0)
	p.scale_amount_min = clampf(radio * 0.02, 0.04, 0.3)
	p.scale_amount_max = clampf(radio * 0.05, 0.08, 0.6)
	var rampa := Gradient.new()
	rampa.set_color(0, Color(1.0, 0.95, 0.8, 1.0))
	rampa.set_color(1, Color(0.25, 0.02, 0.0, 0.0))
	rampa.add_point(0.25, Color(1.0, 0.55, 0.2, 1.0))
	rampa.add_point(0.6, Color(0.6, 0.12, 0.02, 0.8))
	p.color_ramp = rampa
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _process(delta: float) -> void:
	if not _effekseer_lanzado:
		_effekseer_lanzado = true
		EfectosEffekseer.lanzar(get_parent(), "chispazo_roca" if contra_roca else "impacto", global_position, radio, color, Vector3.ZERO, normal)
	_t += delta
	var k := clampf(_t / _vida, 0.0, 1.0)
	_mat.set_shader_parameter("progreso", k)
	_cuadro.visible = k < 1.0
	_cuadro.position.y = radio * 0.25 * k * k
	_luz.light_energy = EfectosArmas.energia_luz(_t, duracion_luz, _energia, _semilla)
	_luz.light_color = EfectosArmas.color_luz(color.lerp(Color.WHITE, 0.3), _t, duracion_luz)
	_luz.visible = _luz.light_energy > 0.001
	if _t > 2.8:
		queue_free()
