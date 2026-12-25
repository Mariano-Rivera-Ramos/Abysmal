## Explosión submarina: un estallido de luz, la onda de presión, la burbuja
## de gas que crece y se deshace al comprimirse (atlas renderizado en Blender,
## herramientas/blender/efectos_armas.py), y burbujas sueltas que se quedan
## subiendo como las de las estelas. Sin el atlas, usa la bola de espuma de shader.
## Con `de_humo`, en vez de la burbuja sale una nube de humo que se deshace.
class_name ExplosionSubmarina
extends Node3D

const SHADER := preload("res://nucleo/combate/explosion.gdshader")
const SHADER_ONDA := preload("res://nucleo/combate/onda_choque.gdshader")
const RUTA_ATLAS := "res://datos/efectos/explosion.png"
## Lado del cuadro del atlas respecto al radio de la burbuja en su máximo.
const LADO_ATLAS := 2.8
## El atlas sigue con un rebote que no se usa: la bola se va mientras se comprime
## y quedan solo las burbujas sueltas. Parte del atlas en la que empieza a
## borrarse y en la que ya no está.
const INICIO_BORRADO := 0.44
const FIN_BOLA := 0.49
## Parte del atlas en la que la bola empieza a comprimirse, y cuántas veces más
## despacio que en el atlas va desde ahí: a su ritmo casi no se veía.
const INICIO_CONTRACCION := 0.35
const LENTITUD_CONTRACCION := 1.8
## Lo que dura la bola, en veces lo que duraría el atlas entero.
const DURACION_BOLA := INICIO_CONTRACCION + (FIN_BOLA - INICIO_CONTRACCION) * LENTITUD_CONTRACCION

var radio := 4.0
var color_nucleo := Color(1.0, 0.45, 0.2)
var radio_luz := 30.0
var duracion_luz := 1.0
var con_brasas := true
## Ajustes de GeneradorExplosiones (1 = como siempre).
var con_onda := true
var de_humo := false
var escala_onda := 1.0
var escala_duracion := 1.0
var escala_burbujas := 1.0

var _t := 0.0
var _vida_bola := 1.0
var _bola: MeshInstance3D
## Solo sin atlas.
var _mat: ShaderMaterial
var _luz: OmniLight3D
var _energia := 8.0
var _atlas := false
var _vida_burbujas := 3.0
## null si no lleva onda o si la pone Effekseer (su anillo).
var _onda: MeshInstance3D
var _mat_onda: ShaderMaterial
var _semilla := randf() * TAU
## Radio de los datos, sin ESCALA_ESTALLIDOS: de él salen la duración, la luz y
## cuántas partículas suelta.
var _radio_base := 4.0
## La esfera de la onda, una para todas (fabricar una por explosión costaba 0,7 ms).
static var _malla_onda: SphereMesh
var _lanzado := false


func _ready() -> void:
	_radio_base = radio
	radio *= EfectosArmas.ESCALA_ESTALLIDOS
	# Las grandes duran más: una burbuja de 80 m tarda en deshacerse.
	_vida_bola = clampf(0.7 + sqrt(_radio_base) * 0.35, 0.8, 6.0) * escala_duracion
	_vida_burbujas = _vida_bola * 3.0
	_atlas = not de_humo and ResourceLoader.exists(RUTA_ATLAS)
	if de_humo:
		_bola = EfectosArmas.malla_humo(color_nucleo, maxf(radio * 0.6, 0.5), radio * 0.6)
		_bola.scale = Vector3.ONE * radio * LADO_ATLAS
		_bola.extra_cull_margin = radio * 2.0
	elif _atlas:
		# El atlas entero dura algo más que la bola vieja; aquí, solo hasta FIN_BOLA.
		_vida_bola *= 1.8 * DURACION_BOLA
		_bola = EfectosArmas.malla_atlas(RUTA_ATLAS, 8, 8, color_nucleo, 2.4 + minf(radio, 40.0) * 0.02, maxf(radio * 0.6, 0.5), radio * 0.6)
		_bola.scale = Vector3.ONE * radio * LADO_ATLAS
		_bola.extra_cull_margin = radio * 2.0
	else:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.set_shader_parameter("color_nucleo", color_nucleo)
		_mat.set_shader_parameter("semilla", randf() * 10.0)
		var esfera := SphereMesh.new()
		esfera.radius = 1.0
		esfera.height = 2.0
		esfera.radial_segments = 32
		esfera.rings = 16
		_bola = EfectosArmas.malla_sin_sombra(esfera, _mat)
		_bola.scale = Vector3.ONE * radio * 0.15
	add_child(_bola)
	if con_onda and not EfectosEffekseer.disponible():
		_crear_onda()
	_energia = 6.0 + minf(_radio_base, 40.0) * 0.2
	_luz = EfectosArmas.luz(color_nucleo.lerp(Color.WHITE, 0.35), radio_luz, _energia, 1.4)
	add_child(_luz)
	FocoLuz.seguir(_luz, 20.0, 3.0, Vector3.UP * clampf(_radio_base * 1.5, 8.0, 60.0), 1.6)


## Onda de presión: se abre muy rápido y apenas se ve su borde.
func _crear_onda() -> void:
	_mat_onda = ShaderMaterial.new()
	_mat_onda.shader = SHADER_ONDA
	_mat_onda.set_shader_parameter("color", Color(0.7, 0.8, 0.85).lerp(color_nucleo, 0.25))
	if _malla_onda == null:
		_malla_onda = SphereMesh.new()
		_malla_onda.radius = 1.0
		_malla_onda.height = 2.0
		_malla_onda.radial_segments = 64
		_malla_onda.rings = 32
	_onda = EfectosArmas.malla_sin_sombra(_malla_onda, _mat_onda)
	_onda.scale = Vector3.ONE * radio * 0.3
	add_child(_onda)


func _process(delta: float) -> void:
	if not _lanzado:
		# Aquí y no en _ready, que corre antes de que se le dé su posición.
		_lanzado = true
		_soltar_particulas()
		if not de_humo:
			EfectosEffekseer.lanzar(get_parent(), "explosion", global_position, radio, color_nucleo, Vector3.ZERO, Vector3.ZERO, 1.0 / maxf(escala_duracion, 0.2))
	_t += delta
	var k := clampf(_t / _vida_bola, 0.0, 1.0)
	if _onda:
		var ko := clampf(_t / 0.35, 0.0, 1.0)
		_onda.visible = ko < 1.0
		_onda.scale = Vector3.ONE * radio * (0.3 + 3.2 * escala_onda * (1.0 - pow(1.0 - ko, 2.0)))
		_mat_onda.set_shader_parameter("intensidad", 0.5 * pow(1.0 - ko, 1.5))
	if de_humo:
		_bola.set_instance_shader_parameter(&"progreso", k)
		_bola.position.y = radio * 0.6 * k
		_bola.visible = k < 1.0
	elif _atlas:
		# El atlas ya trae el crecimiento y el colapso; aquí solo sube y se borra.
		var p := k * DURACION_BOLA
		if p > INICIO_CONTRACCION:
			p = INICIO_CONTRACCION + (p - INICIO_CONTRACCION) / LENTITUD_CONTRACCION
		_bola.set_instance_shader_parameter(&"progreso", p)
		if p > INICIO_BORRADO:
			_bola.set_instance_shader_parameter(&"opacidad", 1.0 - smoothstep(INICIO_BORRADO, FIN_BOLA, p))
		_bola.position.y = radio * 0.5 * p * p
		_bola.visible = k < 1.0
	else:
		_animar_bola(k)
	if _luz:
		var kl := clampf(_t / maxf(duracion_luz, 0.05), 0.0, 1.0)
		_luz.light_energy = EfectosArmas.energia_luz(_t, duracion_luz, _energia, _semilla)
		_luz.light_color = EfectosArmas.color_luz(color_nucleo.lerp(Color.WHITE, 0.35), _t, duracion_luz)
		_luz.omni_range = radio_luz * (0.6 + 0.4 * (1.0 - kl))
		_luz.visible = _luz.light_energy > 0.001
		if kl >= 1.0:
			# Se apaga antes que la bola: fuera, y con ella su foco, para que ni el
			# gestor de luces ni la niebla la sigan mirando.
			_luz.queue_free()
			_luz = null
	# Las burbujas ya no son hijas suyas: puede irse antes que ellas.
	var espera := _vida_bola if RafagasParticulas.activo else maxf(_vida_bola, _vida_burbujas) + 0.5
	if _t > espera and _luz == null:
		queue_free()


func _soltar_particulas() -> void:
	# Burbujas que escapan de la bola y se quedan subiendo.
	var cantidad := clampi(int(_radio_base * 18.0 * escala_burbujas), 8, 900)
	var b := EfectosArmas.burbujas_estallido(cantidad, _vida_burbujas, clampf(radio * 0.12, 0.15, 6.0), color_nucleo * 0.6,
			0.85, radio, radio * 0.6, Vector2(0.6, 2.0), Vector2(1.0, 2.5))
	RafagasParticulas.soltar(self, b, EfectosArmas.subida_burbujas(b.scale_amount_max))
	if con_brasas:
		RafagasParticulas.soltar(self, EfectosArmas.chispas(clampi(int(_radio_base * 6.0), 10, 200), 0.6, radio * 4.0, clampf(radio * 0.05, 0.08, 2.5), color_nucleo))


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
