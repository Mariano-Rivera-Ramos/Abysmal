## Implosión del flak de Hadal: la gema vacía se rompe y se traga el calor de alrededor,
## que cae en espiral. En el centro, un anillo se rellena de fuera hacia dentro y, lleno,
## se desploma hasta un punto que salta en chispas y deja una nube de nieve y copos.
class_name ImplosionHelada
extends Node3D

const SHADER := preload("res://nucleo/combate/implosion.gdshader")
const RUTA_RUIDO := "res://datos/efectos/ruido_implosion.tres"
## Partes de la vida en las que el disco está lleno y se desploma, y en la que salta en chispas.
const LLENO := 0.32
const REVENTON := 0.5

## Hasta dónde llega el dibujo: el área que daña, sin ESCALA_ESTALLIDOS.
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
var _cuadro: MeshInstance3D
var _luz: OmniLight3D

## Un material por color, compartido.
static var _materiales := {}


func _ready() -> void:
	_vida = clampf(1.17 + sqrt(radio) * 0.13, 1.3, 2.6) * escala_duracion
	_cuadro = EfectosArmas.cuadro_a_camara(_material(color), maxf(radio * 0.4, 0.5), radio * 0.4)
	_cuadro.set_instance_shader_parameter(&"semilla", randf())
	_cuadro.scale = Vector3.ONE * radio * 2.0
	_cuadro.extra_cull_margin = radio
	add_child(_cuadro)
	_luz = EfectosArmas.luz(color, radio_luz, 3.0, 1.4)
	add_child(_luz)


static func _material(c: Color) -> ShaderMaterial:
	if not _materiales.has(c):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("ruido", EfectosArmas.textura(RUTA_RUIDO))
		m.set_shader_parameter("color_nucleo", c)
		m.set_shader_parameter("lleno", LLENO)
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
		# Crece según se llena y se apaga al desplomarse.
		_luz.light_energy = lerpf(1.0, 4.0, k / LLENO) if k < LLENO else lerpf(4.0, 1.5, (k - LLENO) / (REVENTON - LLENO))
		return
	if not _reventada:
		_reventada = true
		_luz.light_color = color.lerp(Color.WHITE, 0.5)
		_soltar_particulas()
	_luz.light_energy = 9.0 * pow(1.0 - (k - REVENTON) / (1.0 - REVENTON), 4.0)


func _soltar_particulas() -> void:
	var b := EfectosArmas.burbujas_estallido(clampi(int(radio * 4.0 * escala_burbujas), 8, 200), 3.0, clampf(radio * 0.03, 0.15, 1.2), color * 0.6,
			0.9, radio, radio * 0.2, Vector2(0.5, 1.4), Vector2(1.0, 2.5))
	RafagasParticulas.soltar(self, b, EfectosArmas.subida_burbujas(b.scale_amount_max))
	RafagasParticulas.soltar(self, EfectosArmas.copos(clampi(int(radio), 12, 40), radio, color), EfectosArmas.CAIDA_COPOS)
