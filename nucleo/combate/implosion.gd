## Implosión del flak de Hadal: la gema vacía se rompe y se traga el calor y la luz de
## alrededor (núcleo negro y hebras que caen hacia él); cuando se llena, revienta en
## una explosión pequeña que deja copos de escarcha.
class_name ImplosionHelada
extends Node3D

const SHADER := preload("res://nucleo/combate/implosion.gdshader")
const RUTA_RUIDO := "res://datos/efectos/ruido_implosion.tres"
## Lado del cuadro respecto al radio.
const LADO := 2.1
## Parte de la vida en la que deja de tragar y revienta.
const REVENTON := 0.55

var radio := 10.0
var color := Color(0.2, 0.13, 1.0)
var radio_luz := 30.0
## Segundos que su luz abre la niebla. La del reventón, después, es solo para el ojo.
var duracion_luz := 0.8
var escala_duracion := 1.0
var escala_burbujas := 1.0

var _t := 0.0
var _vida := 1.4
var _reventada := false
## Radio de los datos, sin ESCALA_ESTALLIDOS (ver ExplosionSubmarina).
var _radio_base := 10.0
var _cuadro: MeshInstance3D
var _luz: OmniLight3D

## Un material por color, compartido.
static var _materiales := {}


func _ready() -> void:
	_radio_base = radio
	radio *= EfectosArmas.ESCALA_ESTALLIDOS
	_vida = clampf(0.9 + sqrt(_radio_base) * 0.15, 1.0, 2.0) * escala_duracion
	_cuadro = EfectosArmas.cuadro_a_camara(_material(color), maxf(radio * 0.6, 0.5), radio * 0.6)
	_cuadro.set_instance_shader_parameter(&"semilla", randf())
	_cuadro.scale = Vector3.ONE * radio * LADO
	_cuadro.extra_cull_margin = radio * 2.0
	add_child(_cuadro)
	_luz = EfectosArmas.luz(color, radio_luz, 3.0, 1.4)
	add_child(_luz)


static func _material(c: Color) -> ShaderMaterial:
	if not _materiales.has(c):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("ruido", EfectosArmas.textura(RUTA_RUIDO))
		m.set_shader_parameter("color_nucleo", c)
		m.set_shader_parameter("reventon", REVENTON)
		_materiales[c] = m
	return _materiales[c]


func _process(delta: float) -> void:
	_t += delta
	var k := _t / _vida
	if k >= 1.0:
		queue_free()
		return
	_cuadro.set_instance_shader_parameter(&"progreso", k)
	if _t >= duracion_luz and _luz.is_in_group(SistemaVision.GRUPO_LUZ):
		_luz.remove_from_group(SistemaVision.GRUPO_LUZ)
	if k < REVENTON:
		# Se va quedando sin luz según traga.
		_luz.light_energy = lerpf(3.0, 1.0, k / REVENTON)
		return
	if not _reventada:
		_reventada = true
		_luz.light_color = color.lerp(Color.WHITE, 0.5)
		_soltar_particulas()
	_luz.light_energy = 9.0 * pow(1.0 - (k - REVENTON) / (1.0 - REVENTON), 4.0)


func _soltar_particulas() -> void:
	var b := EfectosArmas.burbujas_estallido(clampi(int(_radio_base * 9.0 * escala_burbujas), 8, 200), 3.0, clampf(radio * 0.06, 0.15, 1.5), color * 0.6,
			0.9, radio, radio * 0.2, Vector2(0.5, 1.4), Vector2(1.0, 2.5))
	RafagasParticulas.soltar(self, b, EfectosArmas.subida_burbujas(b.scale_amount_max))
	RafagasParticulas.soltar(self, EfectosArmas.copos(clampi(int(_radio_base * 2.0), 12, 40), radio, color), EfectosArmas.CAIDA_COPOS)
