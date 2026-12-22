## Todas las burbujas, chispas y gotas de los estallidos en dos emisores
## compartidos. Un emisor por estallido costaba caro aunque soltase pocas
## partículas: con 20 explosiones por segundo había más de cien a la vez.
##
## Uso: se describe la ráfaga con un CPUParticles3D, como siempre
## (EfectosArmas.burbujas o chispas), y se suelta. No hay que añadirlo a la
## escena; se borra solo.
##
##   RafagasParticulas.soltar(nodo, EfectosArmas.chispas(40, 0.5, 20.0, 0.3, color))
##
## Vale para ráfagas de una vez que nacen en un punto o una esfera. Las estelas
## (disparos, torpedos) siguen con su propio emisor.
class_name RafagasParticulas
extends GPUParticles3D

const SHADER := preload("res://nucleo/combate/rafagas.gdshader")
const FILAS := 8
const RAMPAS := 64
## [partículas por hueco, huecos]. Si se llenan, desaparecen las más antiguas.
const TAMANO_BURBUJAS := [20, 2048]
const TAMANO_CHISPAS := [8, 640]

## Apagar para comparar con un emisor por estallido.
static var activo := true
static var _burbujas: RafagasParticulas
static var _chispas: RafagasParticulas

var _por_hueco := 20
var _huecos := 0
var _siguiente := 0
var _ahora := 0.0
## Instante en el que muere la última partícula: después, el emisor descansa.
var _hasta := 0.0
var _mat: ShaderMaterial
var _datos := PackedFloat32Array()
var _textura: ImageTexture
var _sucio := false
var _filas_rampa := {}
var _imagen_rampas: Image
var _textura_rampas: ImageTexture


## Suelta la ráfaga `p` donde está `donde`, con `p.direction` en el mundo.
static func soltar(donde: Node3D, p: CPUParticles3D) -> void:
	if not activo:
		var g := EfectosArmas.a_gpu(p, EfectosArmas.caja(p.emission_sphere_radius + p.initial_velocity_max * 3.0 + 10.0))
		donde.add_child(g)
		g.emitting = true
		return
	var es_burbuja := p.material_override is ShaderMaterial
	var r := _burbujas if es_burbuja else _chispas
	if not is_instance_valid(r) or r.is_queued_for_deletion():
		r = RafagasParticulas.new()
		if es_burbuja:
			_burbujas = r
			r._montar(TAMANO_BURBUJAS, p.mesh, p.material_override, p.scale_amount_curve)
		else:
			_chispas = r
			r._montar(TAMANO_CHISPAS, p.mesh, EfectosArmas.material_aditivo(Color.WHITE, 1.0), null)
		# En la escena del estallido, para que se vaya con ella.
		var padre: Node = donde
		while padre.get_parent() and padre.get_parent() != donde.get_tree().root:
			padre = padre.get_parent()
		padre.add_child(r)
	r._anotar(donde.global_position, p)
	p.free()


func _montar(medidas: Array, malla: Mesh, material: Material, curva: Curve) -> void:
	name = "Rafagas"
	_por_hueco = medidas[0]
	_huecos = medidas[1]
	top_level = true
	amount = _por_hueco * _huecos
	lifetime = 3600.0
	explosiveness = 1.0
	fixed_fps = 0
	interpolate = false
	local_coords = true
	draw_pass_1 = malla
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_aabb = AABB(Vector3.ONE * -50000.0, Vector3.ONE * 100000.0)
	# Es un solo objeto para toda la batalla: se dibuja antes que los demás
	# efectos, y así la bola de fuego tapa sus burbujas, como antes.
	sorting_offset = -100000.0
	_datos.resize(_huecos * FILAS * 4)
	_textura = ImageTexture.create_from_image(_imagen())
	_imagen_rampas = Image.create(256, RAMPAS, false, Image.FORMAT_RGBAF)
	_textura_rampas = ImageTexture.create_from_image(_imagen_rampas)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("datos", _textura)
	_mat.set_shader_parameter("rampas", _textura_rampas)
	_mat.set_shader_parameter("por_hueco", _por_hueco)
	if curva:
		var ct := CurveTexture.new()
		ct.curve = curva
		_mat.set_shader_parameter("curva_tamano", ct)
	process_material = _mat


func _ready() -> void:
	# Después de los estallidos: lo que sueltan sale en este mismo fotograma.
	process_priority = 900


func _process(delta: float) -> void:
	_ahora += delta
	visible = _ahora < _hasta
	if not visible:
		return
	if _sucio:
		_sucio = false
		_textura.update(_imagen())
	_mat.set_shader_parameter("ahora", _ahora)


func _imagen() -> Image:
	return Image.create_from_data(_huecos, FILAS, false, Image.FORMAT_RGBAF, _datos.to_byte_array())


func _anotar(pos: Vector3, p: CPUParticles3D) -> void:
	var rampa := _fila_rampa(p.color_ramp)
	var tinte := Color.WHITE
	if p.material_override is StandardMaterial3D:
		tinte = (p.material_override as StandardMaterial3D).albedo_color.srgb_to_linear()
	var dir := p.direction.normalized()
	var radio := p.emission_sphere_radius if p.emission_shape == CPUParticles3D.EMISSION_SHAPE_SPHERE else 0.0
	var total := mini(p.amount, _por_hueco * _huecos)
	# Cómo afloja el freno con la vida (EfectosArmas.frenar_y_subir).
	var afloja := Vector3(0.0, 1.0, 1.0)
	if p.damping_curve and p.damping_curve.point_count == 2:
		var fin := p.damping_curve.get_point_position(1)
		afloja = Vector3(p.damping_curve.get_point_position(0).x, fin.x, fin.y)
	var semilla := randf_range(1.0, 1000.0)
	var primera := 0
	while primera < total:
		var usa := mini(_por_hueco, total - primera)
		_poner(0, pos.x, pos.y, pos.z, _ahora)
		_poner(1, dir.x, dir.y, dir.z, deg_to_rad(p.spread))
		_poner(2, p.gravity.x, p.gravity.y, p.gravity.z, p.lifetime)
		_poner(3, p.initial_velocity_min, p.initial_velocity_max, p.damping_min, p.damping_max)
		_poner(4, p.scale_amount_min, p.scale_amount_max, radio, usa)
		_poner(5, primera, total, p.explosiveness, rampa)
		_poner(6, tinte.r, tinte.g, tinte.b, semilla)
		_poner(7, afloja.x, afloja.y, afloja.z, 0.0)
		primera += usa
		_siguiente = (_siguiente + 1) % _huecos
	_hasta = maxf(_hasta, _ahora + p.lifetime * (2.0 - p.explosiveness) + 0.1)
	_sucio = true


func _poner(fila: int, x: float, y: float, z: float, w: float) -> void:
	var i := (fila * _huecos + _siguiente) * 4
	_datos[i] = x
	_datos[i + 1] = y
	_datos[i + 2] = z
	_datos[i + 3] = w


## Fila de `rampas` con ese degradado. Hay pocos: uno por color de arma.
func _fila_rampa(g: Gradient) -> int:
	var clave := [g.colors, g.offsets].hash()
	if not _filas_rampa.has(clave):
		var fila := _filas_rampa.size() % RAMPAS
		if _filas_rampa.size() >= RAMPAS:
			_filas_rampa.clear()
			fila = 0
		for i in 256:
			_imagen_rampas.set_pixel(i, fila, g.sample(i / 255.0))
		_textura_rampas.update(_imagen_rampas)
		_filas_rampa[clave] = fila
	return _filas_rampa[clave]
