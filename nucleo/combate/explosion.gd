## Explosión submarina: un estallido de luz, la onda de presión, la burbuja
## de gas que crece, colapsa y rebota rota en una nube de burbujas (atlas
## renderizado en Blender, herramientas/blender/efectos_armas.py), y burbujas
## sueltas que suben como las de las estelas. Sin el atlas, usa la bola de espuma de shader.
class_name ExplosionSubmarina
extends Node3D

const SHADER := preload("res://nucleo/combate/explosion.gdshader")
const SHADER_ATLAS := preload("res://nucleo/combate/efecto_atlas.gdshader")
const SHADER_ONDA := preload("res://nucleo/combate/onda_choque.gdshader")
const RUTA_ATLAS := "res://datos/efectos/explosion.png"
## Lado del cuadro del atlas respecto al radio de la burbuja en su máximo.
const LADO_ATLAS := 2.8

var radio := 4.0
var color_nucleo := Color(1.0, 0.45, 0.2)
var radio_luz := 30.0
var duracion_luz := 1.0
var con_brasas := true
## Ajustes de GeneradorExplosiones (1 = como siempre).
var con_onda := true
var escala_onda := 1.0
var escala_duracion := 1.0
var escala_burbujas := 1.0

var _t := 0.0
var _vida_bola := 1.0
var _bola: MeshInstance3D
var _mat: ShaderMaterial
var _luz: OmniLight3D
var _energia := 8.0
var _atlas := false
var _vida_burbujas := 3.0
var _onda: MeshInstance3D
var _mat_onda: ShaderMaterial
var _semilla := randf() * TAU
## La esfera de la onda, una para todas (fabricar una por explosión costaba 0,7 ms).
static var _malla_onda: SphereMesh
var _lanzado := false


func _ready() -> void:
	# Las grandes duran más: una burbuja de 80 m tarda en deshacerse.
	_vida_bola = clampf(0.7 + sqrt(radio) * 0.35, 0.8, 6.0) * escala_duracion
	_vida_burbujas = _vida_bola * 3.0
	_atlas = ResourceLoader.exists(RUTA_ATLAS)
	_mat = ShaderMaterial.new()
	_bola = MeshInstance3D.new()
	if _atlas:
		# El pulso entero (crece, colapsa, rebota) dura algo más que la bola vieja.
		_vida_bola *= 1.8
		_mat.shader = SHADER_ATLAS
		_mat.set_shader_parameter("atlas", EfectosArmas.textura(RUTA_ATLAS))
		_mat.set_shader_parameter("columnas", 8)
		_mat.set_shader_parameter("filas", 8)
		_mat.set_shader_parameter("color_nucleo", color_nucleo)
		_mat.set_shader_parameter("energia_calor", 2.4 + minf(radio, 40.0) * 0.02)
		_mat.set_shader_parameter("suavizado", maxf(radio * 0.6, 0.5))
		_mat.set_shader_parameter("adelanto", radio * 0.6)
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		_bola.mesh = quad
		_bola.scale = Vector3.ONE * radio * LADO_ATLAS
		_bola.extra_cull_margin = radio * 2.0
	else:
		_mat.shader = SHADER
		_mat.set_shader_parameter("color_nucleo", color_nucleo)
		_mat.set_shader_parameter("semilla", randf() * 10.0)
		var esfera := SphereMesh.new()
		esfera.radius = 1.0
		esfera.height = 2.0
		esfera.radial_segments = 32
		esfera.rings = 16
		_bola.mesh = esfera
		_bola.scale = Vector3.ONE * radio * 0.15
	_bola.material_override = _mat
	_bola.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bola)
	# Onda de presión: se abre muy rápido y apenas se ve su borde.
	_mat_onda = ShaderMaterial.new()
	_mat_onda.shader = SHADER_ONDA
	_mat_onda.set_shader_parameter("color", Color(0.7, 0.8, 0.85).lerp(color_nucleo, 0.25))
	_onda = MeshInstance3D.new()
	if _malla_onda == null:
		_malla_onda = SphereMesh.new()
		_malla_onda.radius = 1.0
		_malla_onda.height = 2.0
		_malla_onda.radial_segments = 64
		_malla_onda.rings = 32
	_onda.mesh = _malla_onda
	_onda.material_override = _mat_onda
	_onda.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_onda.scale = Vector3.ONE * radio * 0.3
	_onda.visible = con_onda
	add_child(_onda)
	_luz = OmniLight3D.new()
	_luz.light_color = color_nucleo.lerp(Color.WHITE, 0.35)
	_luz.omni_range = radio_luz
	_luz.omni_attenuation = 1.4
	_luz.shadow_enabled = false
	_energia = 6.0 + minf(radio, 40.0) * 0.2
	_luz.light_energy = _energia
	SistemaVision.luz_reveladora(_luz)
	add_child(_luz)
	FocoLuz.seguir(_luz, 20.0, 3.0, Vector3.UP * clampf(radio * 1.5, 8.0, 60.0), 1.6)


func _process(delta: float) -> void:
	if not _lanzado:
		# Aquí y no en _ready, que corre antes de que se le dé su posición.
		_lanzado = true
		_soltar_particulas()
		EfectosEffekseer.lanzar(get_parent(), "explosion", global_position, radio, color_nucleo, Vector3.ZERO, Vector3.ZERO, 1.0 / maxf(escala_duracion, 0.2))
	_t += delta
	var k := clampf(_t / _vida_bola, 0.0, 1.0)
	var ko := clampf(_t / 0.35, 0.0, 1.0)
	# Con Effekseer, la onda es su anillo: una sola.
	_onda.visible = con_onda and ko < 1.0 and not EfectosEffekseer.disponible()
	if _onda.visible:
		_onda.scale = Vector3.ONE * radio * (0.3 + 3.2 * escala_onda * (1.0 - pow(1.0 - ko, 2.0)))
		_mat_onda.set_shader_parameter("intensidad", 0.5 * pow(1.0 - ko, 1.5))
	if _atlas:
		# El atlas ya trae el crecimiento, el colapso y el rebote; aquí solo sube.
		_mat.set_shader_parameter("progreso", k)
		_mat.set_shader_parameter("opacidad", 1.0 - smoothstep(0.9, 1.0, k))
		_bola.position.y = radio * 0.5 * k * k
		_bola.visible = k < 1.0
	else:
		_animar_bola(k)
	var kl := clampf(_t / maxf(duracion_luz, 0.05), 0.0, 1.0)
	_luz.light_energy = EfectosArmas.energia_luz(_t, duracion_luz, _energia, _semilla)
	_luz.light_color = EfectosArmas.color_luz(color_nucleo.lerp(Color.WHITE, 0.35), _t, duracion_luz)
	_luz.omni_range = radio_luz * (0.6 + 0.4 * (1.0 - kl))
	_luz.visible = _luz.light_energy > 0.001
	# Las burbujas ya no son hijas suyas: puede irse antes que ellas.
	var espera := _vida_bola if RafagasParticulas.activo else maxf(_vida_bola, _vida_burbujas)
	if _t > maxf(espera, duracion_luz) + 0.5:
		queue_free()


func _soltar_particulas() -> void:
	# Burbujas que escapan de la bola y se quedan subiendo.
	var cantidad := clampi(int(radio * 18.0 * escala_burbujas), 8, 900)
	var b := EfectosArmas.burbujas(cantidad, _vida_burbujas, clampf(radio * 0.12, 0.15, 6.0), color_nucleo * 0.6)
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
	RafagasParticulas.soltar(self, b, EfectosArmas.subida_burbujas(b.scale_amount_max))
	if con_brasas:
		RafagasParticulas.soltar(self, EfectosArmas.chispas(clampi(int(radio * 6.0), 10, 200), 0.6, radio * 4.0, clampf(radio * 0.05, 0.08, 2.5), color_nucleo))


## Bola de espuma de shader (sin atlas).
func _animar_bola(k: float) -> void:
	# Estallido: la bola se infla casi al instante y luego crece despacio.
	var inflado := 1.0 - pow(1.0 - clampf(_t / 0.12, 0.0, 1.0), 3.0)
	var s := radio * (0.15 + 0.7 * inflado + 0.3 * k)
	_bola.scale = Vector3(s, s * (1.0 - 0.1 * k), s)
	_bola.position.y = radio * 0.4 * k * k
	_mat.set_shader_parameter("progreso", k)
	_mat.set_shader_parameter("calor", pow(1.0 - k, 2.5) * 1.5)
	_mat.set_shader_parameter("opacidad", 1.0 - smoothstep(0.55, 1.0, k))
	_bola.visible = k < 1.0
