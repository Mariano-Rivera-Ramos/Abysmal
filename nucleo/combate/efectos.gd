## Piezas visuales compartidas por las armas: burbujas, destellos y
## explosiones submarinas. Las explosiones de todas las facciones parten de
## la misma bola de burbujas (referencia explosion-submarina.png); cada
## elemento la tiñe con su color y le añade lo suyo (el fuego, brasas).
class_name EfectosArmas
extends RefCounted

const SHADER_BURBUJA := preload("res://nucleo/combate/burbuja.gdshader")

static var _mat_burbuja: ShaderMaterial
static var _malla_burbuja: QuadMesh
static var _malla_chispa: SphereMesh
static var _mats_aditivos := {}


static func material_burbuja() -> ShaderMaterial:
	if _mat_burbuja == null:
		_mat_burbuja = ShaderMaterial.new()
		_mat_burbuja.shader = SHADER_BURBUJA
	return _mat_burbuja


## Material que solo suma luz: trazos, destellos y chispas.
static func material_aditivo(color: Color, energia: float) -> StandardMaterial3D:
	var clave := "%s_%.2f" % [color.to_html(), energia]
	if _mats_aditivos.has(clave):
		return _mats_aditivos[clave]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(color.r * energia, color.g * energia, color.b * energia, 1.0)
	_mats_aditivos[clave] = m
	return m


## Emisor de burbujas en coordenadas del mundo: se quedan donde nacen y suben.
## `calor` es el color con el que brillan al nacer (negro = burbuja fría).
static func burbujas(cantidad: int, vida: float, tamano: float, calor: Color = Color.BLACK) -> CPUParticles3D:
	if _malla_burbuja == null:
		_malla_burbuja = QuadMesh.new()
	var p := CPUParticles3D.new()
	p.amount = maxi(cantidad, 1)
	p.lifetime = vida
	p.mesh = _malla_burbuja
	p.material_override = material_burbuja()
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 0.2 * tamano
	p.initial_velocity_max = 1.2 * tamano
	p.gravity = Vector3(0.0, 1.5 * tamano, 0.0)
	p.damping_min = 0.5 * tamano
	p.damping_max = 1.5 * tamano
	p.scale_amount_min = tamano * 0.35
	p.scale_amount_max = tamano
	var escala := Curve.new()
	escala.add_point(Vector2(0.0, 0.5))
	escala.add_point(Vector2(0.15, 1.0))
	escala.add_point(Vector2(0.85, 1.1))
	escala.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = escala
	var rampa := Gradient.new()
	rampa.set_color(0, Color(calor.r, calor.g, calor.b, 0.9))
	rampa.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	rampa.add_point(0.12, Color(calor.r * 0.3, calor.g * 0.3, calor.b * 0.3, 0.75))
	rampa.add_point(0.4, Color(0.0, 0.0, 0.0, 0.6))
	p.color_ramp = rampa
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Chispas o brasas que salen disparadas y se apagan enseguida.
static func chispas(cantidad: int, vida: float, velocidad: float, tamano: float, color: Color) -> CPUParticles3D:
	if _malla_chispa == null:
		_malla_chispa = SphereMesh.new()
		_malla_chispa.radial_segments = 6
		_malla_chispa.rings = 3
		_malla_chispa.radius = 0.5
		_malla_chispa.height = 1.0
	var p := CPUParticles3D.new()
	p.amount = maxi(cantidad, 1)
	p.lifetime = vida
	p.one_shot = true
	p.explosiveness = 1.0
	p.mesh = _malla_chispa
	p.material_override = material_aditivo(color, 4.0)
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = velocidad * 0.4
	p.initial_velocity_max = velocidad
	p.damping_min = velocidad * 0.8
	p.damping_max = velocidad * 1.6
	p.scale_amount_min = tamano * 0.4
	p.scale_amount_max = tamano
	var rampa := Gradient.new()
	rampa.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	rampa.set_color(1, Color(0.3, 0.0, 0.0, 0.0))
	p.color_ramp = rampa
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Una explosión submarina en `pos`. `elemento_color` tiñe el núcleo.
static func explosion(padre: Node, pos: Vector3, radio: float, elemento_color: Color, radio_luz: float, duracion_luz: float, con_brasas: bool = true) -> ExplosionSubmarina:
	var e := ExplosionSubmarina.new()
	e.radio = radio
	e.color_nucleo = elemento_color
	e.radio_luz = radio_luz
	e.duracion_luz = duracion_luz
	e.con_brasas = con_brasas
	padre.add_child(e)
	e.global_position = pos
	return e


## Un destello corto: fogonazo de cañón, chispazo, brillo de carga.
static func destello(padre: Node, pos: Vector3, tamano: float, color: Color, alcance_luz: float, duracion: float, energia_luz: float = 4.0) -> Destello:
	var d := Destello.new()
	d.tamano = tamano
	d.color = color
	d.alcance_luz = alcance_luz
	d.duracion = duracion
	d.energia_luz = energia_luz
	padre.add_child(d)
	d.global_position = pos
	return d


## Se borra sola cuando acaba de emitir.
static func soltar_y_borrar(emisor: CPUParticles3D, despues: float) -> void:
	emisor.emitting = false
	var t := emisor.get_tree().create_timer(despues)
	t.timeout.connect(emisor.queue_free)
