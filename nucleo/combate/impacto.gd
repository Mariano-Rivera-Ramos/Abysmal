## Impacto de un disparo en un casco: chispazo del color del arma, chorro de
## vapor que se abre (el agua hierve contra el metal), gotas de metal fundido
## que salen disparadas y caen apagándose, y burbujas que suben. El vapor y el
## metal vienen de un atlas renderizado en Blender
## (herramientas/blender/efectos_armas.py); las partículas le dan volumen.
class_name ImpactoCasco
extends Node3D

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
var _lanzado := false
## Radio de los datos, sin ESCALA_ESTALLIDOS (ver ExplosionSubmarina).
var _radio_base := 4.0

static var _malla_gota: SphereMesh


static func hay_atlas() -> bool:
	return ResourceLoader.exists(RUTA_ATLAS)


func _ready() -> void:
	_radio_base = radio
	radio *= EfectosArmas.ESCALA_ESTALLIDOS
	_vida = clampf(0.7 + sqrt(_radio_base) * 0.2, 0.7, 2.0)
	_mat = EfectosArmas.material_atlas(RUTA_ATLAS, 8, 4, color, 3.0, maxf(radio * 0.5, 0.3), radio * 0.5)
	_mat.set_shader_parameter("color_metal", COLOR_METAL)
	_cuadro = EfectosArmas.malla_sin_sombra(QuadMesh.new(), _mat)
	_cuadro.scale = Vector3.ONE * radio * LADO_ATLAS
	_cuadro.extra_cull_margin = radio * 2.0
	add_child(_cuadro)
	_energia = 5.0 + minf(_radio_base, 20.0) * 0.2
	_luz = EfectosArmas.luz(color.lerp(Color.WHITE, 0.3), radio_luz, _energia, 1.6)
	add_child(_luz)
	FocoLuz.seguir(_luz, 10.0, 2.5, (normal + Vector3.UP).normalized() * clampf(_radio_base * 2.0, 6.0, 25.0), 2.0)


func _soltar_particulas() -> void:
	# Chispas del color del arma: muy rápidas.
	RafagasParticulas.soltar(self, EfectosArmas.chispas(clampi(int(_radio_base * 4.0), 6, 60), 0.35, radio * 5.0, clampf(radio * 0.04, 0.05, 0.5), color))
	# Gotas de metal fundido: salen hacia el tirador, el agua las frena y caen.
	RafagasParticulas.soltar(self, _gotas())
	# Vapor que sube: burbujas calientes del color del arma.
	var b := EfectosArmas.burbujas_estallido(clampi(int(_radio_base * 6.0), 8, 90), 2.5, clampf(radio * 0.08, 0.1, 1.2), color * 0.7,
			0.9, radio, radio * 0.3, Vector2(0.5, 1.6), Vector2(1.2, 2.5))
	RafagasParticulas.soltar(self, b, EfectosArmas.subida_burbujas(b.scale_amount_max))


func _gotas() -> CPUParticles3D:
	if _malla_gota == null:
		_malla_gota = SphereMesh.new()
		_malla_gota.radial_segments = 6
		_malla_gota.rings = 3
		_malla_gota.radius = 0.5
		_malla_gota.height = 1.0
	var p := CPUParticles3D.new()
	p.amount = clampi(int(_radio_base * 2.5), 5, 40)
	p.lifetime = 1.6
	p.one_shot = true
	p.explosiveness = 0.95
	p.mesh = _malla_gota
	p.material_override = EfectosArmas.material_aditivo(COLOR_METAL, 3.0)
	p.local_coords = false
	p.direction = normal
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
	if not _lanzado:
		_lanzado = true
		_soltar_particulas()
		EfectosEffekseer.lanzar(get_parent(), "chispazo_roca" if contra_roca else "impacto", global_position, radio, color, Vector3.ZERO, normal)
	_t += delta
	var k := clampf(_t / _vida, 0.0, 1.0)
	_mat.set_shader_parameter("progreso", k)
	_cuadro.visible = k < 1.0
	_cuadro.position.y = radio * 0.25 * k * k
	_luz.light_energy = EfectosArmas.energia_luz(_t, duracion_luz, _energia, _semilla)
	_luz.light_color = EfectosArmas.color_luz(color.lerp(Color.WHITE, 0.3), _t, duracion_luz)
	_luz.visible = _luz.light_energy > 0.001
	if _t > (maxf(_vida, duracion_luz) + 0.2 if RafagasParticulas.activo else 2.8):
		queue_free()
