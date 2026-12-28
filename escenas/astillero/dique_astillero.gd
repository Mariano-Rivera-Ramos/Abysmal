## El dique seco del astillero: la nave sobre sus cunas, las grúas con sus focos, la
## niebla a su medida y la cámara que gira alrededor. También los anillos que laten
## sobre los huecos.
##   dique.mostrar(diseno)            # o mostrar_con_zoom, que acerca la cámara poco a poco
##   dique.marcar(huecos)             # después de mostrar: los anillos cuelgan de la nave
##   dique.encendidos = [hueco]       # los que laten
##   dique.mover_camara(evento)       # arrastrar gira, la rueda acerca
class_name DiqueAstillero
extends Node3D

const BOTONES_GIRO := MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE
## Lo que tarda el zoom de `mostrar_con_zoom`.
const SEGUNDOS_ZOOM := 2.0
const GEMAS: EstadoGemaDef = preload("res://datos/estados_gema/funcionando.tres")

## Vaivén de la cámara alrededor de la nave: cuánto (radianes) y cada cuánto (s).
var vaiven := 0.05
var periodo_vaiven := 42.0
## Cuánto se aparta la nave del centro de la pantalla hacia la derecha, en
## distancias de la cámara.
var desvio := 0.0
var cabeceo := deg_to_rad(24.0)
var luz_trabajo: DirectionalLight3D
var camara: Camera3D
var nave: Node3D
## Lo que ocupa la nave a la vista.
var caja := AABB()
## Los huecos (HuecoNave) con el anillo encendido.
var encendidos: Array = []

var _dique: Node3D
## Los de las grúas, a estribor.
var _pilares: Array[MeshInstance3D] = []
var _entorno: Environment
var _marcas: Dictionary[HuecoNave, MeshInstance3D] = {}
var _guinada := deg_to_rad(-118.0)
var _distancia := 10.0
var _largo_niebla := 1.0
var _zoom: Tween
var _tiempo := 0.0


func _ready() -> void:
	_crear_entorno()


func mostrar(d: DisenoNave) -> void:
	if _zoom:
		_zoom.kill()
	if nave:
		nave.queue_free()
	_marcas.clear()
	nave = d.casco.modelo.instantiate()
	add_child(nave)
	caja = _caja_de(nave)
	if d.afinacion:
		AplicadorGemas.aplicar_a_todas(nave, d.afinacion, GEMAS)
	LucesNave.fijar(nave, LucesNave.GRUPO_LUCES, 1.0)
	LucesNave.fijar(nave, LucesNave.GRUPO_TOBERAS, 0.25)
	LucesNave.fijar(nave, LucesNave.GRUPO_BRASAS, 0.5)
	_construir_dique()
	_distancia = caja.size.length() * 1.4


## Cambia de nave sin mover la cámara y luego la acerca o la aleja hasta encuadrarla:
## así se nota cuánto más grande o más pequeña es que la anterior.
func mostrar_con_zoom(d: DisenoNave) -> void:
	var distancia := _distancia
	var niebla := _largo_niebla
	mostrar(d)
	# Desde muy cerca, la cámara quedaría dentro de una nave más grande.
	var casco: Variant = caja.intersects_segment(_mira() + _hacia_camara() * caja.size.length() * 2.0, _mira())
	if casco != null:
		distancia = maxf(distancia, _mira().distance_to(casco) * 1.05)
	# Se multiplica en vez de sumar: el ritmo se ve parejo de cerca y de lejos.
	var zoom := func(k: float, distancia_final: float, niebla_final: float) -> void:
		_distancia = distancia * pow(distancia_final / distancia, k)
		_ajustar_niebla(niebla * pow(niebla_final / niebla, k))
	zoom = zoom.bind(_distancia, _largo_niebla)
	zoom.call(0.0)
	_zoom = create_tween()
	_zoom.tween_method(zoom, 0.0, 1.0, SEGUNDOS_ZOOM).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Pone un anillo, apagado, sobre cada hueco de la nave a la vista.
func marcar(huecos: Array[HuecoNave]) -> void:
	var radio := caja.size.x * 0.12
	for h in huecos:
		var mi := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = radio * 0.8
		t.outer_radius = radio
		mi.mesh = t
		var mat := _emisivo(PiezasMenu.C_BRASA, 3.0)
		mat.no_depth_test = true
		mi.material_override = mat
		mi.position = h.punto
		mi.visible = false
		nave.add_child(mi)
		_marcas[h] = mi


func _process(delta: float) -> void:
	_tiempo += delta
	if not caja.has_volume():
		return
	camara.position = _mira() + _hacia_camara() * _distancia
	camara.look_at(_mira())
	camara.h_offset = -_distancia * desvio
	camara.far = _distancia * 20.0
	# Vista desde estribor, los pilares taparían la nave.
	for p in _pilares:
		p.transparency = smoothstep(-0.1, 0.3, _hacia_camara().x)
	for h in _marcas:
		var marca := _marcas[h]
		marca.visible = h in encendidos
		if marca.visible:
			marca.scale = Vector3.ONE * (1.0 + 0.15 * sin(_tiempo * 6.0))
			marca.look_at(camara.global_position, Vector3.UP)
			marca.rotate_object_local(Vector3.RIGHT, PI / 2.0)


## Arrastrar gira alrededor de la nave y la rueda acerca, salvo durante el zoom de un
## cambio de nave: la cámara aún está fuera de los topes de la nueva.
func mover_camara(evento: InputEvent) -> void:
	if evento is InputEventMouseButton and evento.pressed:
		if _zoom and _zoom.is_running():
			return
		if evento.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distancia = maxf(_distancia * 0.9, caja.size.length() * 0.5)
		elif evento.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distancia = minf(_distancia * 1.1, caja.size.length() * 2.5)
	elif evento is InputEventMouseMotion and evento.button_mask & BOTONES_GIRO:
		_guinada -= evento.relative.x * 0.006
		cabeceo = clampf(cabeceo + evento.relative.y * 0.004, deg_to_rad(5.0), deg_to_rad(70.0))


## Un poco por debajo de la nave: así queda encima de la barra de la flota.
func _mira() -> Vector3:
	return caja.get_center() - Vector3(0.0, caja.size.y * 0.3, 0.0)


## Dirección de la nave a la cámara, con su vaivén.
func _hacia_camara() -> Vector3:
	var guinada := _guinada + sin(_tiempo / periodo_vaiven * TAU) * vaiven
	return Vector3(cos(cabeceo) * sin(guinada), sin(cabeceo), cos(cabeceo) * cos(guinada))


## Caja de lo que se ve de la nave, sin las zonas ni las colisiones.
func _caja_de(raiz: Node) -> AABB:
	return CascoDef.caja_de_mallas(raiz, func(m: MeshInstance3D) -> bool:
		return m.visible and not m.name.begins_with("zona_") and not m.name.begins_with("col_"))


func _crear_entorno() -> void:
	var entorno := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.004, 0.012, 0.018)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.07, 0.11, 0.14)
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	e.glow_intensity = 1.1
	e.glow_bloom = 0.15
	e.fog_enabled = true
	e.fog_light_color = Color(0.02, 0.05, 0.065)
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.012
	e.volumetric_fog_albedo = Color(0.35, 0.5, 0.55)
	entorno.environment = e
	_entorno = e
	add_child(entorno)

	var luna := DirectionalLight3D.new()
	luna.light_color = Color(0.4, 0.62, 0.72)
	luna.light_energy = 0.3
	luna.rotation = Vector3(deg_to_rad(-55.0), deg_to_rad(30.0), 0.0)
	add_child(luna)

	# Luz de trabajo cálida desde el lado de la cámara (babor), para leer el casco.
	var trabajo := DirectionalLight3D.new()
	luz_trabajo = trabajo
	trabajo.light_color = Color(1.0, 0.78, 0.55)
	trabajo.light_energy = 0.85
	trabajo.rotation = Vector3(deg_to_rad(-35.0), deg_to_rad(-120.0), 0.0)
	add_child(trabajo)

	camara = Camera3D.new()
	camara.fov = 42.0
	add_child(camara)


func _metal(color: Color, rugosidad := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.85
	m.roughness = rugosidad
	return m


func _emisivo(color: Color, energia: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energia
	return m


func _caja_mesh(tam: Vector3, pos: Vector3, mat: Material, padre: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = tam
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	padre.add_child(mi)
	return mi


## Dique seco a la medida de la nave: suelo con rejilla, cunas, pórticos con
## focos ámbar y nieve marina. Todo apagado salvo los puntos de luz.
func _construir_dique() -> void:
	if _dique:
		_dique.queue_free()
	_dique = Node3D.new()
	add_child(_dique)
	var largo := maxf(caja.size.z, 4.0)
	var ancho := maxf(caja.size.x, 2.0)
	var alto := maxf(caja.size.y, 1.0)
	var suelo_y := caja.position.y - alto * 0.18
	_ajustar_niebla(largo)
	var metal := _metal(Color(0.07, 0.075, 0.08))
	var bronce := _metal(Color(0.3, 0.2, 0.11), 0.5)
	var viga := _metal(Color(0.03, 0.032, 0.035), 0.95)
	viga.metallic = 0.3

	# Suelo con rejilla tenue.
	var suelo := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	# Igual para todas: una nave pequeña vista de lejos no flota sobre un cuadradito.
	plano.size = Vector2(800.0, 800.0)
	suelo.mesh = plano
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform float paso = 1.0;
uniform vec3 linea : source_color = vec3(0.55, 0.32, 0.12);
varying vec3 mundo;
void vertex() { mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 g = abs(fract(mundo.xz / paso - 0.5) - 0.5) / fwidth(mundo.xz / paso);
	float l = 1.0 - min(min(g.x, g.y), 1.0);
	float lejos = smoothstep(paso * 30.0, paso * 4.0, length(mundo.xz));
	ALBEDO = vec3(0.025, 0.03, 0.032);
	METALLIC = 0.8;
	ROUGHNESS = 0.55;
	EMISSION = linea * l * 0.35 * lejos;
}
"""
	var mat_suelo := ShaderMaterial.new()
	mat_suelo.shader = sh
	mat_suelo.set_shader_parameter("paso", largo / 12.0)
	suelo.material_override = mat_suelo
	suelo.position = Vector3(0.0, suelo_y, caja.get_center().z)
	_dique.add_child(suelo)

	# Cunas bajo la quilla.
	var cz := caja.get_center().z
	for i in 5:
		var z := cz + lerpf(-0.36, 0.36, i / 4.0) * largo
		var h := caja.position.y + alto * 0.06 - suelo_y
		_caja_mesh(Vector3(ancho * 0.55, h, largo * 0.025), Vector3(0.0, suelo_y + h * 0.5, z), bronce, _dique)

	# Pórticos con focos.
	_pilares.clear()
	var foco_mat := _emisivo(Color(1.0, 0.62, 0.3), 6.0)
	var alto_portico := alto * 1.9
	for i in 4:
		var z := cz + lerpf(-0.42, 0.42, i / 3.0) * largo
		var sep := ancho * 1.6
		var grosor := largo * 0.02
		# Grúas en voladizo desde el muro de estribor: nada entre la cámara y la nave.
		_pilares.append(_caja_mesh(Vector3(grosor, alto_portico, grosor), Vector3(sep, suelo_y + alto_portico * 0.5, z), metal, _dique))
		_caja_mesh(Vector3(sep * 1.35, grosor * 1.4, grosor * 1.4), Vector3(sep * 0.33, suelo_y + alto_portico, z), viga, _dique)
		_caja_mesh(Vector3(grosor * 1.8, grosor * 0.6, grosor * 1.8), Vector3(0.0, suelo_y + alto_portico - grosor, z), foco_mat, _dique)
		var foco := SpotLight3D.new()
		foco.light_color = Color(1.0, 0.68, 0.4)
		foco.light_energy = 9.0
		foco.spot_range = alto_portico * 2.0
		foco.spot_angle = 38.0
		foco.spot_attenuation = 0.8
		foco.light_volumetric_fog_energy = 1.5
		foco.shadow_enabled = i == 1
		foco.position = Vector3(0.0, suelo_y + alto_portico - grosor * 3.0, z)
		foco.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
		_dique.add_child(foco)
		# Piloto rojo en el pilar.
		_pilares.append(_caja_mesh(Vector3.ONE * grosor * 0.5, Vector3(sep - grosor, suelo_y + alto_portico * 0.55, z), _emisivo(PiezasMenu.C_CARMESI, 4.0), _dique))

	# Muro del dique, de una sola cara: desde el otro lado no tapa la nave al girar.
	var muro := MeshInstance3D.new()
	var pared := QuadMesh.new()
	pared.size = Vector2(largo * 1.8, alto_portico * 1.6)
	muro.mesh = pared
	muro.material_override = metal
	muro.position = Vector3(ancho * 2.4, suelo_y + alto_portico * 0.8, cz)
	muro.rotation.y = -PI / 2.0
	_dique.add_child(muro)

	# Resplandor de fragua bajo la nave.
	var brasa := OmniLight3D.new()
	brasa.light_color = Color(1.0, 0.3, 0.12)
	brasa.light_energy = 1.2
	brasa.omni_range = largo * 0.6
	brasa.position = Vector3(0.0, suelo_y + alto * 0.1, cz)
	_dique.add_child(brasa)

	# Nieve marina.
	var nieve := GPUParticles3D.new()
	nieve.amount = 400
	nieve.lifetime = 14.0
	nieve.preprocess = 14.0
	nieve.visibility_aabb = AABB(Vector3(-largo, -largo, -largo) + Vector3(0, 0, cz), Vector3.ONE * largo * 2.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(largo * 0.9, alto * 1.5, largo * 0.7)
	pm.gravity = Vector3(0.0, -largo * 0.004, 0.0)
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = largo * 0.006
	pm.direction = Vector3(1.0, 0.0, 0.3)
	pm.spread = 180.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.scale_min = 0.5
	pm.scale_max = 1.4
	nieve.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE * largo * 0.0025
	var qm := _emisivo(Color(0.55, 0.7, 0.72), 0.6)
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.albedo_color.a = 0.35
	q.material = qm
	nieve.draw_pass_1 = q
	nieve.position = Vector3(0.0, caja.get_center().y + alto * 0.5, cz)
	_dique.add_child(nieve)


## La niebla escala con la nave: si no, el Crisol desaparece en ella.
func _ajustar_niebla(largo: float) -> void:
	_largo_niebla = largo
	_entorno.fog_density = 0.12 / largo
	_entorno.volumetric_fog_density = 0.25 / largo
