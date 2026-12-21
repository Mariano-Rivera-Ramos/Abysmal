## Pone la atmósfera del Abismo en una escena: entorno, luz de lectura, nieve
## marina y motas bioluminiscentes. Mezcla las ZonaAtmosfera según dónde mire la
## cámara. Funciona igual en el editor y en el juego.
@tool
@icon("res://nucleo/ambiente/iconos/atmosfera.svg")
class_name Atmosfera
extends Node3D

@export var perfil_base: PerfilAtmosfera:
	set(v):
		if perfil_base and perfil_base.changed.is_connected(_marcar_cambio):
			perfil_base.changed.disconnect(_marcar_cambio)
		perfil_base = v
		if perfil_base:
			perfil_base.changed.connect(_marcar_cambio)
		_marcar_cambio()
## Si se activa, ignora las zonas y muestra solo este perfil (para la vitrina).
@export var perfil_forzado: PerfilAtmosfera:
	set(v):
		perfil_forzado = v
		_marcar_cambio()
## Mezclar las ZonaAtmosfera de la escena.
@export var usar_zonas: bool = true
## Caja (semiejes, en metros) alrededor de la cámara donde nacen las partículas.
@export var volumen_particulas: Vector3 = Vector3(120, 60, 120)
## Cámara a seguir. Vacío: la cámara activa del viewport (o la del editor).
@export var camara: Camera3D
## Prueba (Abisal): la luz general (la de lectura direccional y la ambiente) cambia
## a `color_luz_natural` y se multiplica por `luz_general_natural`. Lo demás lo alumbran las luces del mundo (gemas,
## motores, fogonazos, explosiones...). El fondo y la niebla de distancia siguen igual.
@export var solo_luz_natural: bool = false:
	set(v):
		solo_luz_natural = v
		_marcar_cambio()
## Cuánta luz general del perfil queda con `solo_luz_natural` (0 = nada, 1 = la
## del perfil). Con `color_luz_natural`, medida para que el suelo abierto del
## Abisal salga verde azulado, RGB (7, 28, 31) en pantalla.
@export_range(0.0, 6.0, 0.01) var luz_general_natural: float = 1.8:
	set(v):
		luz_general_natural = v
		_marcar_cambio()
@export var color_luz_natural: Color = Color(0.26, 0.45, 0.48):
	set(v):
		color_luz_natural = v
		_marcar_cambio()

var perfil_actual: PerfilAtmosfera

var _entorno: WorldEnvironment
var _luz: DirectionalLight3D
var _nieve: GPUParticles3D
var _motas: GPUParticles3D
var _pesos: PackedFloat32Array = []
var _sucio := true


func _ready() -> void:
	_crear_nodos()
	_marcar_cambio()


var _reloj_editor := 0.0


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		# En el editor, retocar un perfil en el inspector no avisa: se reaplica a menudo.
		_reloj_editor += delta
		if _reloj_editor > 0.5:
			_reloj_editor = 0.0
			_sucio = true
	var cam := _camara_activa()
	var foco := _foco_de(cam)
	if cam:
		_nieve.global_position = cam.global_position
		_motas.global_position = foco + Vector3(0, volumen_particulas.y * 0.5, 0)
	if _sucio or _pesos_cambiaron(foco):
		_sucio = false
		_actualizar_perfil()
	if cam and perfil_actual and _entorno:
		perfil_actual.ajustar_niebla_a_distancia(_entorno.environment, cam.global_position.distance_to(foco))


## Perfil resultante en un punto: el base mezclado con cada zona según su peso.
func perfil_en(punto: Vector3) -> PerfilAtmosfera:
	if perfil_forzado:
		return perfil_forzado
	var p := perfil_base if perfil_base else PerfilAtmosfera.new()
	if not usar_zonas or not is_inside_tree():
		return p
	for zona in get_tree().get_nodes_in_group(ZonaAtmosfera.GRUPO):
		if zona.perfil == null:
			continue
		var w: float = zona.peso_en(punto)
		if w > 0.001:
			p = PerfilAtmosfera.mezclar(p, zona.perfil, w)
	return p


func _marcar_cambio() -> void:
	_sucio = true


func _pesos_cambiaron(foco: Vector3) -> bool:
	if not usar_zonas or perfil_forzado:
		return false
	var zonas := get_tree().get_nodes_in_group(ZonaAtmosfera.GRUPO)
	var nuevos := PackedFloat32Array()
	for z in zonas:
		nuevos.append(z.peso_en(foco))
	var cambio := nuevos.size() != _pesos.size()
	if not cambio:
		for i in nuevos.size():
			if absf(nuevos[i] - _pesos[i]) > 0.01:
				cambio = true
				break
	if cambio:
		_pesos = nuevos
		_foco_mezcla = foco
	return cambio


var _foco_mezcla := Vector3.ZERO


func _actualizar_perfil() -> void:
	perfil_actual = perfil_en(_foco_mezcla)
	_aplicar(perfil_actual)


func _aplicar(p: PerfilAtmosfera) -> void:
	if _entorno == null:
		return
	p.aplicar_a(_entorno.environment)
	_luz.light_color = color_luz_natural if solo_luz_natural else p.color_luz_lectura
	var parte := luz_general_natural if solo_luz_natural else 1.0
	_luz.light_energy = p.energia_luz_lectura * parte
	_luz.visible = _luz.light_energy > 0.0
	_entorno.environment.ambient_light_energy = p.energia_ambiente * parte
	if solo_luz_natural:
		_entorno.environment.ambient_light_color = color_luz_natural
	_configurar_nieve(p)
	_configurar_motas(p)


func _crear_nodos() -> void:
	if _entorno:
		return
	_entorno = WorldEnvironment.new()
	_entorno.name = "Entorno"
	_entorno.environment = Environment.new()
	add_child(_entorno, false, Node.INTERNAL_MODE_FRONT)

	_luz = DirectionalLight3D.new()
	_luz.name = "LuzLectura"
	_luz.rotation_degrees = Vector3(-70, 30, 0)
	_luz.shadow_enabled = true
	_luz.directional_shadow_max_distance = 1500.0
	add_child(_luz, false, Node.INTERNAL_MODE_FRONT)

	_nieve = _crear_particulas("NieveMarina", false)
	_motas = _crear_particulas("Motas", true)


func _crear_particulas(nombre_nodo: String, brillan: bool) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = nombre_nodo
	gp.local_coords = false
	gp.lifetime = 14.0 if not brillan else 9.0
	gp.preprocess = gp.lifetime
	gp.fixed_fps = 30
	gp.visibility_aabb = AABB(-volumen_particulas * 2.0, volumen_particulas * 4.0)
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = volumen_particulas
	pm.turbulence_enabled = true
	pm.turbulence_noise_scale = 6.0
	pm.turbulence_noise_speed_random = 0.3
	if brillan:
		# Las motas laten: aparecen, brillan un momento y se apagan.
		var curva := Curve.new()
		curva.add_point(Vector2(0.0, 0.0))
		curva.add_point(Vector2(0.25, 1.0))
		curva.add_point(Vector2(0.45, 0.15))
		curva.add_point(Vector2(0.7, 0.8))
		curva.add_point(Vector2(1.0, 0.0))
		var ct := CurveTexture.new()
		ct.curve = curva
		pm.scale_curve = ct
		pm.turbulence_influence_min = 0.05
		pm.turbulence_influence_max = 0.15
	else:
		pm.turbulence_influence_min = 0.02
		pm.turbulence_influence_max = 0.08
		pm.scale_min = 0.4
		pm.scale_max = 1.3
	gp.process_material = pm

	var quad := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _textura_punto()
	if brillan:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = mat
	gp.draw_pass_1 = quad
	add_child(gp, false, Node.INTERNAL_MODE_FRONT)
	return gp


func _configurar_nieve(p: PerfilAtmosfera) -> void:
	_poner_cantidad(_nieve, p.cantidad_nieve)
	var pm: ParticleProcessMaterial = _nieve.process_material
	pm.emission_box_extents = volumen_particulas
	pm.gravity = Vector3(p.corriente.x, -p.caida_nieve, p.corriente.z)
	pm.color = p.color_nieve
	(_nieve.draw_pass_1 as QuadMesh).size = Vector2.ONE * p.tamano_nieve


func _configurar_motas(p: PerfilAtmosfera) -> void:
	_poner_cantidad(_motas, p.cantidad_motas)
	var pm: ParticleProcessMaterial = _motas.process_material
	pm.emission_box_extents = Vector3(volumen_particulas.x * 2.0, volumen_particulas.y * 0.5, volumen_particulas.z * 2.0)
	pm.gravity = p.corriente * 0.3
	var c := p.color_motas
	pm.color = Color(c.r * p.energia_motas, c.g * p.energia_motas, c.b * p.energia_motas, 1.0)
	(_motas.draw_pass_1 as QuadMesh).size = Vector2.ONE * p.tamano_motas


func _poner_cantidad(gp: GPUParticles3D, n: int) -> void:
	gp.emitting = n > 0
	if n > 0 and gp.amount != n:
		gp.amount = n


func _camara_activa() -> Camera3D:
	if camara:
		return camara
	if Engine.is_editor_hint():
		var ei = Engine.get_singleton(&"EditorInterface")
		if ei:
			var vp = ei.get_editor_viewport_3d(0)
			if vp:
				return vp.get_camera_3d()
		return null
	return get_viewport().get_camera_3d() if is_inside_tree() else null


## Punto del tablero (y = 0) al que mira la cámara.
func _foco_de(cam: Camera3D) -> Vector3:
	if cam == null:
		return global_position
	var origen := cam.global_position
	var dir := -cam.global_basis.z
	if dir.y < -0.05:
		return origen + dir * (-origen.y / dir.y)
	return Vector3(origen.x, 0.0, origen.z)


static var _punto: Texture2D


## Textura de punto suave, generada una vez.
static func _textura_punto() -> Texture2D:
	if _punto:
		return _punto
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 32
	t.height = 32
	_punto = t
	return _punto
