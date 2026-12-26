## Astillero: la nave elegida en un dique seco, con los recuadros de sus huecos
## alrededor. Abajo, las tres clases; arriba, la facción, que se conserva para la
## escaramuza y la próxima partida.
## Al pulsar un recuadro se abre la ficha con los módulos que caben, según el
## tonelaje y el nivel de tecnología.
## Lo que se monta en una clase (FlotaJugador) lo llevan todas sus naves en las
## batallas, y cada cambio se guarda. De aquí se pasa a elegir las flotas y el mapa.
## Biblia: tecnologia/naves.md (plantillas, requisitos de un módulo).
## Teclas: Tab siguiente clase, 1-3 nivel de tecnología, Esc cierra la ficha o,
## si no hay ninguna abierta, vuelve al título.
## Ratón: arrastra (con cualquier botón) para girar la cámara, rueda para acercar.
extends Node3D

## Naves que se enseñan con `solo_fondo`. Sin él, la flota del jugador.
@export var flota_inicial: Array[DisenoNave] = []
@export var tema: Theme = preload("res://datos/temas/astillero_forja.tres")
@export var estado_gemas: EstadoGemaDef = preload("res://datos/estados_gema/funcionando.tres")
@export var gema_por_defecto: GemaDef = preload("res://datos/gemas/gema_fumarola.tres")
@export_range(1, 3) var nivel_tecnologia: int = 1
## Solo la nave en su dique, sin interfaz ni teclas (el ratón sí mueve la cámara): el
## fondo de la pantalla de título.
@export var solo_fondo := false
## Ángulos desde los que se ve cada nave al llegar a ella (radianes).
@export var guinada_base := deg_to_rad(-118.0)
@export var cabeceo_base := deg_to_rad(24.0)
## Vaivén de la cámara alrededor de la nave: cuánto (radianes) y cada cuánto (s).
@export var vaiven := 0.05
@export var periodo_vaiven := 42.0
## Cuánto se aparta la nave del centro de la pantalla hacia la derecha, en
## distancias de la cámara.
@export var desvio := 0.0

const TITULO := "res://escenas/titulo.tscn"
const ESCARAMUZA := "res://escenas/escaramuza.tscn"

const ROMANOS := ["", "I", "II", "III"]
const IZQUIERDA := [Tipos.Hueco.TORRETA, Tipos.Hueco.UTIL_DELANTERA, Tipos.Hueco.SENSOR]
const DERECHA := [Tipos.Hueco.DEFENSA, Tipos.Hueco.MOTOR, Tipos.Hueco.UTIL_TRASERA]
const BOTONES_GIRO := MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE
## Lo que tarda la cámara de una nave a otra (`viajar_a`).
const SEGUNDOS_VIAJE := 3.2
const C_BRONCE := Color(0.52, 0.36, 0.2, 0.75)
const C_BRASA := Color(1.0, 0.55, 0.25, 1.0)
const C_CARMESI := Color(0.95, 0.16, 0.1, 1.0)
const C_TENUE := Color(0.45, 0.55, 0.58)
const C_AVISO := Color(1.0, 0.4, 0.3)

## Un hueco tal como se ve: un recuadro que agrupa uno o más anclajes.
class Hueco:
	var tipo: int
	var titulo: String
	var anclajes: Array[Anclaje] = []
	var ids: Array[String] = []
	var punto := Vector3.ZERO
	var boton: Button
	var etiqueta_modulo: Label
	var etiqueta_energia: Label
	var marca: MeshInstance3D

## Una nave en su dique. Al viajar hay dos o más a la vez, a tamaño real.
class Muelle extends Node3D:
	var suelo_y := 0.0
	## Los de las grúas, a estribor.
	var pilares: Array[Node] = []
	var _mallas: Array[Node] = []
	## Luz -> su energía con el dique a la vista.
	var _luces: Dictionary[Light3D, float] = {}
	var _visto := Vector2.ONE

	## Se llama con la nave y el dique ya montados.
	func reunir() -> void:
		_mallas = find_children("*", "GeometryInstance3D", true, false)
		for l: Light3D in find_children("*", "Light3D", true, false):
			_luces[l] = l.light_energy

	## De 0 (nada) a 1 (entero): todo el muelle, y sus pilares además por su cuenta.
	func mostrar(opacidad: float, opacidad_pilares: float) -> void:
		var visto := Vector2(opacidad, opacidad_pilares)
		if visto == _visto:
			return
		_visto = visto
		for m: GeometryInstance3D in _mallas:
			m.transparency = 1.0 - opacidad
		for m: GeometryInstance3D in pilares:
			m.transparency = 1.0 - opacidad * opacidad_pilares
		for l in _luces:
			l.light_energy = _luces[l] * opacidad

## De dónde sale la cámara en un viaje, por dónde pasa y cuánto lleva (0 a 1).
class Viaje:
	var t := 0.0
	var mira := Vector3.ZERO
	var distancia := 0.0
	var mira_media := Vector3.ZERO
	var distancia_media := 0.0
	var guinada := 0.0
	var cabeceo := 0.0
	var largo_niebla := 0.0

var _flota: Array[DisenoNave] = []
var _i_nave := 0
var _nave: Node3D
var _caja := AABB()
var _muelle: Muelle
## Los que se quitan al terminar el viaje.
var _muelles_atras: Array[Muelle] = []
var _entorno: Environment
var _scroll_ficha: ScrollContainer
var _huecos: Array[Hueco] = []
var _hueco_sel: Hueco
var _hueco_encima: Hueco
var _tiempo := 0.0

# Cámara orbital.
var _camara: Camera3D
var _luz_trabajo: DirectionalLight3D
var _guinada := 0.0
var _cabeceo := 0.0
var _distancia := 10.0
var _mira := Vector3.ZERO
var _t_vaiven := 0.0
var _largo_niebla := 1.0
## null con la cámara ya en su nave.
var _viaje: Viaje

# Interfaz.
var volver: Button
var siguiente: Button
## Clave de FlotaJugador.FACCIONES -> su botón.
var botones_faccion: Dictionary[StringName, Button] = {}
## Uno por clase, en el orden de `_flota`.
var botones_nave: Array[Button] = []
var _ui: Control
var _lineas: Control
var _col_izq: VBoxContainer
var _col_der: VBoxContainer
var _clases: HBoxContainer
var _nombre_faccion: Label
var _titulo_nave: Label
var _sub_nave: Label
var _energia_barra: ProgressBar
var _energia_texto: Label
var _botones_tec: Array[Button] = []
var _ficha: PanelContainer
var _ficha_lista: VBoxContainer
var _ficha_titulo: Label
var _ficha_sub: Label
var _grupo_flota := ButtonGroup.new()
var _grupo_huecos := ButtonGroup.new()


func _ready() -> void:
	_guinada = guinada_base
	_cabeceo = cabeceo_base
	if solo_fondo:
		for d in flota_inicial:
			_flota.append(d.copiar())
	else:
		_flota = FlotaJugador.naves()
	_crear_entorno()
	_crear_interfaz()
	_mostrar_faccion()
	_mostrar_nave(0)
	if solo_fondo:
		_ui.visible = false


# ---------------------------------------------------------------- datos

func _diseno() -> DisenoNave:
	return _flota[_i_nave]


## El de la nave a la vista: en el fondo del título no tiene por qué ser de la facción
## del jugador.
func _catalogo() -> CatalogoModulos:
	return FlotaJugador.faccion_de(_diseno().casco).catalogo


func _asignacion(d: DisenoNave, id: String) -> AsignacionModulo:
	for a in d.asignaciones:
		if a.anclaje_id == id:
			return a
	return null


func _modulo_de(h: Hueco) -> ModuloDef:
	var a := _asignacion(_diseno(), h.ids[0])
	return a.modulo if a else null


func _energia_usada(d: DisenoNave) -> float:
	var total := 0.0
	for a in d.asignaciones:
		if a.modulo:
			total += a.modulo.energia_en(d.casco.potencia_nucleo)
	return total


func _energia_hueco(h: Hueco, m: ModuloDef) -> float:
	return m.energia_en(_diseno().casco.potencia_nucleo) * h.ids.size() if m else 0.0


func _montar(h: Hueco, m: ModuloDef) -> void:
	var d := _diseno()
	for id in h.ids:
		var a := _asignacion(d, id)
		if m == null:
			if a:
				d.asignaciones.erase(a)
			continue
		if a == null:
			a = AsignacionModulo.new()
			a.anclaje_id = id
			a.gema = gema_por_defecto
			d.asignaciones.append(a)
		a.modulo = m


## Agrupa los anclajes del casco en huecos, como en la tabla de la biblia.
func _construir_huecos() -> void:
	_huecos.clear()
	var casco := _diseno().casco
	var por_clave := {}
	var orden: Array[String] = []
	for a in casco.anclajes:
		var tipo := Tipos.hueco_de_anclaje(a.tipo)
		if tipo < 0:
			continue
		var clave := a.id
		var titulo: String = Tipos.NOMBRES_HUECO[tipo]
		match tipo:
			Tipos.Hueco.DEFENSA:
				var lado := "estribor" if a.posicion.x > 0.0 else "babor"
				clave = "defensa_" + lado
				titulo += " · " + lado
			Tipos.Hueco.UTIL_DELANTERA:
				clave = "util_delantera"
			Tipos.Hueco.TORRETA:
				titulo += " · " + ("proa" if a.posicion.z < 0.0 else "popa")
		if not por_clave.has(clave):
			var h := Hueco.new()
			h.tipo = tipo
			h.titulo = titulo
			por_clave[clave] = h
			orden.append(clave)
		var hh: Hueco = por_clave[clave]
		hh.anclajes.append(a)
		hh.ids.append(a.id)
	for clave in orden:
		var h: Hueco = por_clave[clave]
		var suma := Vector3.ZERO
		for a in h.anclajes:
			suma += a.posicion
		h.punto = suma / h.anclajes.size()
		_huecos.append(h)
	# Utilidad trasera: el modelo aún no la marca, va repartida por la popa.
	var n := casco.huecos_utilidad_trasera
	for i in n:
		var h := Hueco.new()
		h.tipo = Tipos.Hueco.UTIL_TRASERA
		h.titulo = "Utilidad trasera" + (" %d" % (i + 1) if n > 1 else "")
		h.ids.append("ut_%02d" % (i + 1))
		var x := 0.0 if n == 1 else lerpf(-0.25, 0.25, float(i) / (n - 1)) * _caja.size.x
		h.punto = Vector3(x, _caja.position.y + _caja.size.y * 0.45, _caja.end.z - _caja.size.z * 0.08)
		_huecos.append(h)
	# Los huecos vacíos que la nave necesita para moverse y ver llevan el de serie.
	for h in _huecos:
		if _modulo_de(h) == null and h.tipo != Tipos.Hueco.UTIL_TRASERA:
			for m in _opciones(h):
				if m.motivo_bloqueo(casco.tonelaje, 1) == "":
					_montar(h, m)
					break


## Módulos del catálogo que caben físicamente en el hueco.
func _opciones(h: Hueco) -> Array[ModuloDef]:
	var lista: Array[ModuloDef] = []
	for m in _catalogo().de_hueco(h.tipo):
		if not h.anclajes.is_empty() and m.anclaje_compatible != h.anclajes[0].tipo:
			continue
		if not FlotaJugador.cambia_el_canon(_diseno().casco, h.ids[0], m):
			lista.append(m)
	return lista


## En las torretas se elige la munición: se enseña ella y no el arma.
func _nombre(m: ModuloDef) -> String:
	return m.municion if m is ArmaDef and m.municion != "" else m.nombre


# ---------------------------------------------------------------- escena 3D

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
	_luz_trabajo = trabajo
	trabajo.light_color = Color(1.0, 0.78, 0.55)
	trabajo.light_energy = 0.85
	trabajo.rotation = Vector3(deg_to_rad(-35.0), deg_to_rad(-120.0), 0.0)
	add_child(trabajo)

	_camara = Camera3D.new()
	_camara.fov = 42.0
	add_child(_camara)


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
	var largo := _largo()
	var ancho := maxf(_caja.size.x, 2.0)
	var alto := maxf(_caja.size.y, 1.0)
	var suelo_y := _caja.position.y - alto * 0.18
	_muelle.suelo_y = suelo_y
	var metal := _metal(Color(0.07, 0.075, 0.08))
	var bronce := _metal(Color(0.3, 0.2, 0.11), 0.5)
	var viga := _metal(Color(0.03, 0.032, 0.035), 0.95)
	viga.metallic = 0.3

	# Suelo con rejilla tenue.
	var suelo := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(largo * 4.0, largo * 4.0)
	suelo.mesh = plano
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform float paso = 1.0;
uniform vec3 linea : source_color = vec3(0.55, 0.32, 0.12);
varying vec2 sitio;
void vertex() { sitio = VERTEX.xz; }
void fragment() {
	vec2 g = abs(fract(sitio / paso - 0.5) - 0.5) / fwidth(sitio / paso);
	float l = 1.0 - min(min(g.x, g.y), 1.0);
	float lejos = smoothstep(paso * 30.0, paso * 4.0, length(sitio));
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
	suelo.position = Vector3(0.0, suelo_y, _caja.get_center().z)
	_muelle.add_child(suelo)

	# Cunas bajo la quilla.
	var cz := _caja.get_center().z
	for i in 5:
		var z := cz + lerpf(-0.36, 0.36, i / 4.0) * largo
		var h := _caja.position.y + alto * 0.06 - suelo_y
		_caja_mesh(Vector3(ancho * 0.55, h, largo * 0.025), Vector3(0.0, suelo_y + h * 0.5, z), bronce, _muelle)

	# Pórticos con focos.
	var foco_mat := _emisivo(Color(1.0, 0.62, 0.3), 6.0)
	var alto_portico := alto * 1.9
	for i in 4:
		var z := cz + lerpf(-0.42, 0.42, i / 3.0) * largo
		var sep := ancho * 1.6
		var grosor := largo * 0.02
		# Grúas en voladizo desde el muro de estribor: nada entre la cámara y la nave.
		var pilar := _caja_mesh(Vector3(grosor, alto_portico, grosor), Vector3(sep, suelo_y + alto_portico * 0.5, z), metal, _muelle)
		_caja_mesh(Vector3(sep * 1.35, grosor * 1.4, grosor * 1.4), Vector3(sep * 0.33, suelo_y + alto_portico, z), viga, _muelle)
		_caja_mesh(Vector3(grosor * 1.8, grosor * 0.6, grosor * 1.8), Vector3(0.0, suelo_y + alto_portico - grosor, z), foco_mat, _muelle)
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
		_muelle.add_child(foco)
		# Piloto rojo en el pilar.
		var piloto := _caja_mesh(Vector3.ONE * grosor * 0.5, Vector3(sep - grosor, suelo_y + alto_portico * 0.55, z), _emisivo(C_CARMESI, 4.0), _muelle)
		_muelle.pilares.append_array([pilar, piloto])

	# Muro del dique, de una sola cara: desde el otro lado no tapa la nave al girar.
	var muro := MeshInstance3D.new()
	var pared := QuadMesh.new()
	pared.size = Vector2(largo * 1.8, alto_portico * 1.6)
	muro.mesh = pared
	muro.material_override = metal
	muro.position = Vector3(ancho * 2.4, suelo_y + alto_portico * 0.8, cz)
	muro.rotation.y = -PI / 2.0
	_muelle.add_child(muro)

	# Resplandor de fragua bajo la nave.
	var brasa := OmniLight3D.new()
	brasa.light_color = Color(1.0, 0.3, 0.12)
	brasa.light_energy = 1.2
	brasa.omni_range = largo * 0.6
	brasa.position = Vector3(0.0, suelo_y + alto * 0.1, cz)
	_muelle.add_child(brasa)

	# Nieve marina.
	var nieve := GPUParticles3D.new()
	nieve.amount = 400
	nieve.lifetime = 14.0
	nieve.preprocess = 14.0
	nieve.local_coords = true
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
	nieve.position = Vector3(0.0, _caja.get_center().y + alto * 0.5, cz)
	_muelle.add_child(nieve)


## Cambia de nave de golpe.
func _mostrar_nave(i: int) -> void:
	if _muelle:
		_muelles_atras.append(_muelle)
	_quitar_muelles_atras()
	_atracar(i)
	_viaje = null
	_mira = _punto_de_mira()
	_distancia = _distancia_de_encuadre()
	_ajustar_niebla(_largo())


## Lleva la cámara a otra nave, atracada a tamaño real delante de la que se ve: se
## aparta hasta verlas juntas y se acerca a la nueva. Vale también a mitad de otro viaje.
func viajar_a(i: int) -> void:
	_viaje = Viaje.new()
	_viaje.mira = _mira
	_viaje.distancia = _distancia
	_viaje.largo_niebla = _largo_niebla
	_viaje.cabeceo = _cabeceo
	# Por el lado corto, aunque se le hayan dado varias vueltas a la nave.
	_viaje.guinada = guinada_base + wrapf(_guinada + _angulo_vaiven() - guinada_base, -PI, PI)
	_t_vaiven = 0.0
	var anterior := _muelle
	var largo := _largo()
	var proa_z := anterior.position.z + _caja.position.z
	var mira_anterior := _punto_de_mira()
	var popa_z := anterior.position.z + _caja.end.z
	_muelles_atras.append(anterior)
	_atracar(i)
	# Los dos suelos a la misma altura, el pequeño un poco por encima para que se vea.
	var resalte := minf(largo, _largo()) * 0.01 * signf(largo - _largo())
	# Tan cerca como se pueda sin que, al llegar, la anterior siga en el cuadro.
	_muelle.position = Vector3(0.0, anterior.position.y + anterior.suelo_y - _muelle.suelo_y + resalte,
		popa_z + _distancia_de_encuadre() * 0.65 - _caja.get_center().z)
	var hilera := _muelle.position.z + _caja.end.z - proa_z
	_viaje.mira_media = (mira_anterior + _punto_de_mira()) * 0.5
	# Algo hacia la anterior, que se ve más cerca y se iría bajo el menú.
	_viaje.mira_media.z = proa_z + hilera * 0.42
	_viaje.distancia_media = hilera * 1.1


func _avanzar_viaje(delta: float) -> void:
	# Un tirón al cargar la nave no se come el viaje.
	_viaje.t = minf(_viaje.t + minf(delta, 1.0 / 30.0) / SEGUNDOS_VIAJE, 1.0)
	var t := _viaje.t
	if t < 0.5:
		_mover_entre(_viaje.mira, _viaje.distancia, _viaje.mira_media, _viaje.distancia_media, smoothstep(0.0, 0.5, t))
	else:
		_mover_entre(_viaje.mira_media, _viaje.distancia_media, _punto_de_mira(), _distancia_de_encuadre(), smoothstep(0.5, 1.0, t))
	var k := smoothstep(0.0, 1.0, t)
	_guinada = lerpf(_viaje.guinada, guinada_base, k)
	_cabeceo = lerpf(_viaje.cabeceo, cabeceo_base, k)
	_ajustar_niebla(_viaje.largo_niebla * pow(_largo() / _viaje.largo_niebla, k))
	if t >= 1.0:
		_viaje = null
		_quitar_muelles_atras()


## Zoom de ritmo parejo (se multiplica, no se suma). La mirada avanza al compás de la
## distancia: así la nave a la que se acerca no se sale del cuadro.
func _mover_entre(mira_a: Vector3, a: float, mira_b: Vector3, b: float, k: float) -> void:
	_distancia = a * pow(b / a, k)
	_mira = mira_a.lerp(mira_b, k if is_equal_approx(a, b) else (_distancia - a) / (b - a))


func _quitar_muelles_atras() -> void:
	for m in _muelles_atras:
		m.queue_free()
	_muelles_atras.clear()


func _largo() -> float:
	return maxf(_caja.size.z, 4.0)


func _distancia_de_encuadre() -> float:
	return _caja.size.length() * 1.4


## Un poco por debajo de la nave: así queda encima de la barra de la flota.
func _punto_de_mira() -> Vector3:
	return _muelle.position + _caja.get_center() - Vector3(0.0, _caja.size.y * 0.3, 0.0)


func _angulo_vaiven() -> float:
	return sin(_t_vaiven / periodo_vaiven * TAU) * vaiven


## La niebla escala con la nave: si no, el Crisol desaparece en ella.
func _ajustar_niebla(largo: float) -> void:
	_largo_niebla = largo
	_entorno.fog_density = 0.12 / largo
	_entorno.volumetric_fog_density = 0.25 / largo


## Pone la nave `i` en un muelle nuevo, en el origen.
func _atracar(i: int) -> void:
	_i_nave = i
	_cerrar_ficha()
	_muelle = Muelle.new()
	add_child(_muelle)
	var d := _diseno()
	_nave = d.casco.modelo.instantiate()
	_muelle.add_child(_nave)
	_caja = _caja_de(_nave)
	if d.afinacion:
		AplicadorGemas.aplicar_a_todas(_nave, d.afinacion, estado_gemas)
	LucesNave.fijar(_nave, LucesNave.GRUPO_LUCES, 1.0)
	LucesNave.fijar(_nave, LucesNave.GRUPO_TOBERAS, 0.25)
	LucesNave.fijar(_nave, LucesNave.GRUPO_BRASAS, 0.5)
	_construir_dique()
	_construir_huecos()
	_crear_marcas()
	_rellenar_columnas()
	_actualizar_cabecera()
	_muelle.reunir()
	for j in botones_nave.size():
		botones_nave[j].set_pressed_no_signal(j == i)


## Caja de lo que se ve de la nave, sin las zonas ni las colisiones.
func _caja_de(raiz: Node) -> AABB:
	return CascoDef.caja_de_mallas(raiz, func(m: MeshInstance3D) -> bool:
		return m.visible and not m.name.begins_with("zona_") and not m.name.begins_with("col_"))


## Anillos que laten sobre el anclaje del hueco señalado.
func _crear_marcas() -> void:
	var radio := _caja.size.x * 0.12
	for h in _huecos:
		var mi := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = radio * 0.8
		t.outer_radius = radio
		mi.mesh = t
		var mat := _emisivo(C_BRASA, 3.0)
		mat.no_depth_test = true
		mi.material_override = mat
		mi.position = h.punto
		mi.visible = false
		_nave.add_child(mi)
		h.marca = mi


func _process(delta: float) -> void:
	_tiempo += delta
	if _viaje:
		_avanzar_viaje(delta)
	else:
		_t_vaiven += delta
	if _camara and _caja.has_volume():
		var guinada := _guinada + _angulo_vaiven()
		var dir := Vector3(cos(_cabeceo) * sin(guinada), sin(_cabeceo), cos(_cabeceo) * cos(guinada))
		_camara.position = _mira + dir * _distancia
		_camara.look_at(_mira)
		_camara.h_offset = -_distancia * desvio
		_camara.far = _distancia * 20.0
		# Vista desde estribor, los pilares taparían la nave.
		var pilares := 1.0 - smoothstep(-0.1, 0.3, sin(guinada))
		_muelle.mostrar(smoothstep(0.0, 0.3, _viaje.t) if _viaje else 1.0, pilares)
		for m in _muelles_atras:
			m.mostrar(1.0 - smoothstep(0.7, 1.0, _viaje.t), pilares)
	for h in _huecos:
		if h.marca:
			var activo := h == _hueco_sel or h == _hueco_encima
			h.marca.visible = activo
			if activo:
				h.marca.scale = Vector3.ONE * (1.0 + 0.15 * sin(_tiempo * 6.0))
				h.marca.look_at(_camara.global_position, Vector3.UP)
				h.marca.rotate_object_local(Vector3.RIGHT, PI / 2.0)
	if _lineas:
		_lineas.queue_redraw()


## Arrastrar gira alrededor de la nave y la rueda acerca. Durante un viaje manda el viaje.
func _mover_camara(evento: InputEvent) -> void:
	if _viaje:
		return
	if evento is InputEventMouseButton and evento.pressed:
		if evento.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distancia = maxf(_distancia * 0.9, _caja.size.length() * 0.5)
		elif evento.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distancia = minf(_distancia * 1.1, _caja.size.length() * 2.5)
	elif evento is InputEventMouseMotion and evento.button_mask & BOTONES_GIRO:
		_guinada -= evento.relative.x * 0.006
		_cabeceo = clampf(_cabeceo + evento.relative.y * 0.004, deg_to_rad(5.0), deg_to_rad(70.0))


func _unhandled_input(evento: InputEvent) -> void:
	_mover_camara(evento)
	if solo_fondo:
		return
	if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
		_cerrar_ficha()
	elif evento is InputEventKey and evento.pressed and not evento.echo:
		match evento.keycode:
			KEY_TAB:
				_mostrar_nave((_i_nave + 1) % _flota.size())
			KEY_1, KEY_2, KEY_3:
				_fijar_tecnologia(evento.keycode - KEY_0)
			KEY_ESCAPE:
				if _ficha.visible:
					_cerrar_ficha()
				else:
					_ir(TITULO)


func _ir(escena: String) -> void:
	get_tree().change_scene_to_file(escena)


# ---------------------------------------------------------------- interfaz

func _crear_interfaz() -> void:
	var capa := CanvasLayer.new()
	add_child(capa)
	_ui = Control.new()
	_ui.theme = tema
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_ui)

	# Líneas de los recuadros a sus anclajes (debajo de todo lo demás).
	_lineas = Control.new()
	_lineas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lineas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lineas.draw.connect(_dibujar_lineas)
	_ui.add_child(_lineas)

	# Velo de consola: líneas de barrido y viñeta, sobre la escena y debajo de la interfaz.
	var velo := ColorRect.new()
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
void fragment() {
	vec2 uv = SCREEN_UV;
	float barrido = 0.5 + 0.5 * sin(uv.y * 900.0);
	float onda = smoothstep(0.0, 0.02, abs(fract(uv.y - TIME * 0.05) - 0.5) - 0.48);
	float vineta = smoothstep(0.35, 0.95, length(uv - 0.5) * 1.25);
	// Bandas oscuras arriba y abajo: la cabecera y la flota se leen sobre negro.
	float bandas = smoothstep(0.16, 0.0, uv.y) * 0.75 + smoothstep(0.8, 1.0, uv.y) * 0.5;
	COLOR = vec4(0.0, 0.02, 0.03, clamp(barrido * 0.05 + vineta * 0.55 + bandas + (1.0 - onda) * 0.015, 0.0, 0.95));
}
"""
	var vm := ShaderMaterial.new()
	vm.shader = sh
	velo.material = vm
	_ui.add_child(velo)

	# Cabecera.
	var cabecera := HBoxContainer.new()
	cabecera.set_anchors_preset(Control.PRESET_TOP_WIDE)
	cabecera.offset_left = 28
	cabecera.offset_right = -28
	cabecera.offset_top = 18
	cabecera.add_theme_constant_override("separation", 24)
	_ui.add_child(cabecera)
	cabecera.add_child(_caja_faccion())
	var bloque := VBoxContainer.new()
	bloque.add_theme_constant_override("separation", 0)
	cabecera.add_child(bloque)
	_nombre_faccion = Label.new()
	_nombre_faccion.theme_type_variation = &"Subtitulo"
	bloque.add_child(_nombre_faccion)
	_titulo_nave = Label.new()
	_titulo_nave.theme_type_variation = &"Titulo"
	bloque.add_child(_titulo_nave)
	_sub_nave = Label.new()
	_sub_nave.theme_type_variation = &"Subtitulo"
	bloque.add_child(_sub_nave)
	var fabrica := Button.new()
	fabrica.text = "De fábrica"
	fabrica.tooltip_text = "Devuelve esta clase a sus módulos de serie"
	fabrica.custom_minimum_size = Vector2(110, 40)
	fabrica.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fabrica.pressed.connect(_de_fabrica)
	cabecera.add_child(fabrica)
	var hueco := Control.new()
	hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hueco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cabecera.add_child(hueco)

	var caja_energia := VBoxContainer.new()
	caja_energia.custom_minimum_size = Vector2(300, 0)
	cabecera.add_child(caja_energia)
	var fila_e := HBoxContainer.new()
	caja_energia.add_child(fila_e)
	var et_e := Label.new()
	et_e.theme_type_variation = &"Subtitulo"
	et_e.text = "ENERGÍA DEL NÚCLEO"
	et_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_e.add_child(et_e)
	_energia_texto = Label.new()
	_energia_texto.theme_type_variation = &"Cifra"
	fila_e.add_child(_energia_texto)
	_energia_barra = ProgressBar.new()
	_energia_barra.show_percentage = false
	_energia_barra.custom_minimum_size = Vector2(300, 12)
	caja_energia.add_child(_energia_barra)

	var caja_tec := VBoxContainer.new()
	cabecera.add_child(caja_tec)
	var et_t := Label.new()
	et_t.theme_type_variation = &"Subtitulo"
	et_t.text = "TECNOLOGÍA"
	caja_tec.add_child(et_t)
	var fila_t := HBoxContainer.new()
	caja_tec.add_child(fila_t)
	var grupo_tec := ButtonGroup.new()
	for n in [1, 2, 3]:
		var b := Button.new()
		b.text = ROMANOS[n]
		b.toggle_mode = true
		b.button_group = grupo_tec
		b.custom_minimum_size = Vector2(44, 34)
		b.tooltip_text = "Nivel de tecnología %s (tecla %d). Desbloquea los módulos de ese nivel." % [ROMANOS[n], n]
		b.button_pressed = n == nivel_tecnologia
		b.pressed.connect(_fijar_tecnologia.bind(n))
		fila_t.add_child(b)
		_botones_tec.append(b)

	# Columnas de recuadros.
	_col_izq = _columna(Control.PRESET_CENTER_LEFT, 28)
	_col_der = _columna(Control.PRESET_CENTER_RIGHT, -28)

	# Barra de la flota.
	var pie := PanelContainer.new()
	pie.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	pie.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pie.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pie.offset_bottom = -18
	_ui.add_child(pie)
	var pie_v := VBoxContainer.new()
	pie.add_child(pie_v)
	var et_f := Label.new()
	et_f.theme_type_variation = &"Subtitulo"
	et_f.text = "TUS NAVES  ·  Los módulos valen para todas las de su clase  ·  Tab para pasar de una a otra"
	pie_v.add_child(et_f)
	_clases = HBoxContainer.new()
	_clases.add_theme_constant_override("separation", 8)
	pie_v.add_child(_clases)

	volver = _boton_paso("‹  Título", TITULO, Control.PRESET_BOTTOM_LEFT)
	volver.tooltip_text = "Volver a la pantalla de título (Esc)"
	siguiente = _boton_paso("Siguiente: Flotas  ›", ESCARAMUZA, Control.PRESET_BOTTOM_RIGHT)
	siguiente.tooltip_text = "Elegir las dos flotas y el mapa. Tus cambios ya están guardados."
	siguiente.add_theme_color_override("font_color", C_BRASA)

	# Ficha de opciones (oculta hasta elegir un hueco).
	_ficha = PanelContainer.new()
	_ficha.theme_type_variation = &"Ficha"
	_ficha.custom_minimum_size = Vector2(400, 0)
	_ficha.visible = false
	_ui.add_child(_ficha)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 6)
	_ficha.add_child(fv)
	var fcab := HBoxContainer.new()
	fv.add_child(fcab)
	var fcab_v := VBoxContainer.new()
	fcab_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fcab.add_child(fcab_v)
	_ficha_sub = Label.new()
	_ficha_sub.theme_type_variation = &"Subtitulo"
	fcab_v.add_child(_ficha_sub)
	_ficha_titulo = Label.new()
	_ficha_titulo.add_theme_font_size_override("font_size", 20)
	_ficha_titulo.add_theme_color_override("font_color", C_BRASA)
	fcab_v.add_child(_ficha_titulo)
	var cerrar := Button.new()
	cerrar.text = "✕"
	cerrar.tooltip_text = "Cerrar (Esc)"
	cerrar.pressed.connect(_cerrar_ficha)
	cerrar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	fcab.add_child(cerrar)
	fv.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	_scroll_ficha = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Con su sitio siempre guardado, que salga la barra no cambia el ancho del texto.
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.custom_minimum_size = Vector2(0, 120)
	fv.add_child(scroll)
	_ficha_lista = VBoxContainer.new()
	_ficha_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ficha_lista.add_theme_constant_override("separation", 6)
	scroll.add_child(_ficha_lista)



## Un botón por facción, con su nombre mientras no haya logos.
func _caja_faccion() -> Control:
	var caja := VBoxContainer.new()
	var et := Label.new()
	et.theme_type_variation = &"Subtitulo"
	et.text = "FACCIÓN"
	caja.add_child(et)
	var fila := HBoxContainer.new()
	caja.add_child(fila)
	var grupo := ButtonGroup.new()
	for id in FlotaJugador.FACCIONES:
		var f: FaccionDef = FlotaJugador.FACCIONES[id]
		var b := Button.new()
		b.text = f.nombre
		b.toggle_mode = true
		b.button_group = grupo
		b.custom_minimum_size = Vector2(84, 34)
		b.tooltip_text = "Jugar con %s. Cada facción guarda sus módulos." % f.catalogo.faccion
		b.pressed.connect(_elegir_faccion.bind(id))
		fila.add_child(b)
		botones_faccion[id] = b
	return caja


func _columna(preset: int, margen: float) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.set_anchors_preset(preset)
	c.grow_vertical = Control.GROW_DIRECTION_BOTH
	c.grow_horizontal = Control.GROW_DIRECTION_END if margen > 0.0 else Control.GROW_DIRECTION_BEGIN
	c.offset_left = margen
	c.offset_right = margen
	c.offset_top = -10
	c.offset_bottom = -10
	c.add_theme_constant_override("separation", 8)
	c.custom_minimum_size = Vector2(260, 0)
	_ui.add_child(c)
	return c


## Botón de una esquina de abajo, para ir a la pantalla anterior o a la siguiente.
func _boton_paso(texto: String, escena: String, esquina: Control.LayoutPreset) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(180, 52)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(_ir.bind(escena))
	_ui.add_child(b)
	b.set_anchors_and_offsets_preset(esquina, Control.PRESET_MODE_MINSIZE, 28)
	return b


func _boton_nave(i: int) -> Button:
	var d := _flota[i]
	var b := Button.new()
	b.theme_type_variation = &"BotonFlota"
	b.toggle_mode = true
	b.button_group = _grupo_flota
	b.custom_minimum_size = Vector2(124, 58)
	b.pressed.connect(func(): _mostrar_nave(i))
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 12
	v.offset_top = 6
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var n := Label.new()
	n.text = d.nombre.to_upper()
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(n)
	var t := Label.new()
	t.theme_type_variation = &"Subtitulo"
	t.text = Tipos.NOMBRES_TONELAJE[d.casco.tonelaje] + (" · Arca" if d.casco.tonelaje == Tipos.Tonelaje.INSIGNIA else "")
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(t)
	return b


func _rellenar_columnas() -> void:
	for c in [_col_izq, _col_der]:
		for hijo in c.get_children():
			hijo.queue_free()
	var retraso := 0.0
	for lista in [IZQUIERDA, DERECHA]:
		var col := _col_izq if lista == IZQUIERDA else _col_der
		for tipo in lista:
			for h in _huecos:
				if h.tipo == tipo:
					col.add_child(_recuadro(h))
					_aparecer(h.boton, retraso)
					retraso += 0.04
	_actualizar_recuadros()


func _recuadro(h: Hueco) -> Button:
	var b := Button.new()
	b.theme_type_variation = &"Recuadro"
	b.toggle_mode = true
	b.button_group = _grupo_huecos
	b.custom_minimum_size = Vector2(260, 56)
	b.pressed.connect(_abrir_ficha.bind(h))
	b.mouse_entered.connect(func(): _hueco_encima = h)
	b.mouse_exited.connect(func(): if _hueco_encima == h: _hueco_encima = null)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 12)
	m.add_theme_constant_override("margin_top", 6)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	var fila := HBoxContainer.new()
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(fila)
	var t := Label.new()
	t.theme_type_variation = &"Subtitulo"
	var monturas := "" if h.ids.size() == 1 else "  ×%d" % h.ids.size()
	t.text = h.titulo.to_upper() + monturas
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_child(t)
	h.etiqueta_energia = Label.new()
	h.etiqueta_energia.theme_type_variation = &"Subtitulo"
	h.etiqueta_energia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_child(h.etiqueta_energia)
	h.etiqueta_modulo = Label.new()
	h.etiqueta_modulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.etiqueta_modulo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.etiqueta_modulo.custom_minimum_size = Vector2(240, 0)
	v.add_child(h.etiqueta_modulo)
	h.boton = b
	return b


func _actualizar_recuadros() -> void:
	for h in _huecos:
		if h.boton == null:
			continue
		var m := _modulo_de(h)
		if m:
			h.etiqueta_modulo.text = "%s  %s" % [_nombre(m), ROMANOS[m.nivel]]
			h.etiqueta_modulo.add_theme_color_override("font_color", Color(0.85, 0.93, 0.95))
			h.etiqueta_energia.text = "%d" % roundi(_energia_hueco(h, m))
		else:
			h.etiqueta_modulo.text = "— vacío —"
			h.etiqueta_modulo.add_theme_color_override("font_color", C_TENUE)
			h.etiqueta_energia.text = ""


func _actualizar_cabecera() -> void:
	var d := _diseno()
	_titulo_nave.text = d.nombre.to_upper()
	var tono: String = Tipos.NOMBRES_TONELAJE[d.casco.tonelaje]
	_sub_nave.text = "Plantilla %s%s  ·  %s  ·  %d m/s  ·  casco %d" % [
		tono.to_lower(), " (el Arca)" if d.casco.tonelaje == Tipos.Tonelaje.INSIGNIA else "",
		d.casco.subclase.capitalize() if d.casco.subclase != "" else "", roundi(d.velocidad_max()),
		roundi(d.casco.vida() * d.mejora(&"mult_casco"))]
	var usada := _energia_usada(d)
	var total := d.casco.potencia_nucleo
	_energia_texto.text = "%d / %d" % [roundi(usada), roundi(total)]
	_energia_barra.max_value = total
	var t := create_tween()
	t.tween_property(_energia_barra, "value", usada, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_energia_texto.add_theme_color_override("font_color", C_AVISO if usada > total * 0.95 else Color(0.35, 0.85, 0.95))


func _dibujar_lineas() -> void:
	if _camara == null or _nave == null:
		return
	for h in _huecos:
		if h.boton == null or not h.boton.is_visible_in_tree():
			continue
		var mundo := _nave.to_global(h.punto)
		if _camara.is_position_behind(mundo):
			continue
		var p := _camara.unproject_position(mundo)
		var r := h.boton.get_global_rect()
		var izq := r.get_center().x < get_viewport().get_visible_rect().size.x * 0.5
		var a := Vector2(r.end.x if izq else r.position.x, r.get_center().y)
		var codo := a + Vector2(28.0 if izq else -28.0, 0.0)
		var activo := h == _hueco_sel or h == _hueco_encima
		var color := C_BRASA if activo else C_BRONCE
		var ancho := 2.0 if activo else 1.0
		_lineas.draw_polyline(PackedVector2Array([a, codo, p]), color, ancho, true)
		var s := 5.0 if activo else 3.5
		_lineas.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)]), color)


func _fijar_tecnologia(n: int) -> void:
	nivel_tecnologia = n
	for i in _botones_tec.size():
		_botones_tec[i].set_pressed_no_signal(i + 1 == n)
	if _hueco_sel:
		_llenar_ficha(_hueco_sel)


func _elegir_faccion(id: StringName) -> void:
	if id == FlotaJugador.faccion:
		return
	FlotaJugador.faccion = id
	_flota = FlotaJugador.naves()
	_mostrar_faccion()
	# La misma clase en la otra facción.
	_mostrar_nave(_i_nave)


## Pone la cabecera y los botones de las clases de la facción elegida.
func _mostrar_faccion() -> void:
	for id in botones_faccion:
		botones_faccion[id].set_pressed_no_signal(id == FlotaJugador.faccion)
	_nombre_faccion.text = "ASTILLERO  ·  %s" % _catalogo().faccion.to_upper()
	for b in botones_nave:
		b.queue_free()
	botones_nave.clear()
	for i in _flota.size():
		botones_nave.append(_boton_nave(i))
		_clases.add_child(botones_nave[i])


func _abrir_ficha(h: Hueco) -> void:
	if _hueco_sel == h and _ficha.visible:
		_cerrar_ficha()
		return
	_hueco_sel = h
	_ficha.visible = true
	await _llenar_ficha(h)
	# Mientras tanto se ha cerrado o se ha elegido otro hueco.
	if _hueco_sel != h:
		return
	# Junto al recuadro, del lado de la nave.
	var r := h.boton.get_global_rect()
	var pantalla := get_viewport().get_visible_rect().size
	var izq := r.get_center().x < pantalla.x * 0.5
	var tam := _ficha.size
	var x := r.end.x + 46.0 if izq else r.position.x - 46.0 - tam.x
	# En una ventana baja puede tapar la cabecera o la flota, pero no salirse.
	var tope := maxf(12.0, pantalla.y - tam.y - 120.0)
	var y := clampf(r.get_center().y - tam.y * 0.4, minf(90.0, tope), tope)
	_ficha.position = Vector2(x, y)
	_ficha.pivot_offset = Vector2(0.0 if izq else tam.x, tam.y * 0.4)
	# Si la animación anterior no ha acabado, parte del tamaño entero y no del que llevaba.
	_ficha.scale = Vector2.ONE
	_ficha.modulate.a = 1.0
	TweenFX.pop_in(_ficha, 0.22, 0.06)


func _cerrar_ficha() -> void:
	if _hueco_sel and _hueco_sel.boton:
		_hueco_sel.boton.set_pressed_no_signal(false)
	_hueco_sel = null
	if _ficha:
		_ficha.visible = false


func _llenar_ficha(h: Hueco) -> void:
	for hijo in _ficha_lista.get_children():
		hijo.queue_free()
	var d := _diseno()
	var actual := _modulo_de(h)
	var monturas := h.ids.size()
	_ficha_sub.text = h.titulo.to_upper() + ("  ·  %d monturas" % monturas if monturas > 1 else "")
	_ficha_titulo.text = _nombre(actual) if actual else "Vacío"
	var libre := d.casco.potencia_nucleo - _energia_usada(d) + _energia_hueco(h, actual)
	var opciones: Array = _opciones(h)
	if h.tipo == Tipos.Hueco.UTIL_TRASERA or h.tipo == Tipos.Hueco.DEFENSA:
		opciones.push_front(null)
	if opciones.is_empty() or (opciones.size() == 1 and opciones[0] == actual):
		var nada := Label.new()
		nada.theme_type_variation = &"Subtitulo"
		nada.text = "No hay otros módulos para este hueco."
		_ficha_lista.add_child(nada)
	for m in opciones:
		_ficha_lista.add_child(_opcion(h, m, actual, libre))
	_scroll_ficha.custom_minimum_size.y = 60.0
	await get_tree().process_frame
	_scroll_ficha.custom_minimum_size.y = clampf(_ficha_lista.get_combined_minimum_size().y, 60.0, 440.0)
	_ficha.reset_size()


func _opcion(h: Hueco, m: ModuloDef, actual: ModuloDef, libre: float) -> Button:
	var d := _diseno()
	var b := Button.new()
	b.theme_type_variation = &"Opcion"
	b.toggle_mode = true
	b.button_pressed = m == actual
	b.custom_minimum_size = Vector2(368, 0)
	var coste := _energia_hueco(h, m)
	var motivo := ""
	if m:
		motivo = m.motivo_bloqueo(d.casco.tonelaje, nivel_tecnologia)
		if motivo == "" and not h.anclajes.is_empty() and m.tamano > h.anclajes[0].tamano_maximo:
			motivo = "No cabe en este hueco (tamaño %d, máximo %d)" % [m.tamano, h.anclajes[0].tamano_maximo]
		if motivo == "" and m != actual and coste > libre + 0.01:
			motivo = "Falta energía: necesita %d, quedan %d" % [roundi(coste), roundi(libre)]
	b.disabled = motivo != "" and m != actual
	var marg := MarginContainer.new()
	marg.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["margin_left", "margin_right"]:
		marg.add_theme_constant_override(lado, 12)
	marg.add_theme_constant_override("margin_top", 7)
	marg.add_theme_constant_override("margin_bottom", 7)
	marg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(marg)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marg.add_child(v)
	var fila := HBoxContainer.new()
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(fila)
	var nombre := Label.new()
	nombre.text = ("◆ " if m == actual else "") + (_nombre(m) if m else "Dejar vacío")
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if b.disabled:
		nombre.add_theme_color_override("font_color", Color(0.4, 0.42, 0.43))
	elif m == actual:
		nombre.add_theme_color_override("font_color", C_BRASA)
	fila.add_child(nombre)
	if m:
		var niv := Label.new()
		niv.theme_type_variation = &"Subtitulo"
		niv.text = "NIVEL %s  ·  %d E" % [ROMANOS[m.nivel], roundi(coste)]
		niv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fila.add_child(niv)
		var ef := Label.new()
		ef.theme_type_variation = &"Subtitulo"
		ef.text = m.efecto
		ef.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ef.custom_minimum_size = Vector2(340, 0)
		ef.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ef)
	if motivo != "" and m != actual:
		var bl := Label.new()
		bl.theme_type_variation = &"Subtitulo"
		bl.text = "⚿ " + motivo
		bl.add_theme_color_override("font_color", C_AVISO)
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(bl)
	# La altura la marca el contenido. No con `resized`: ahí el texto aún tiene los
	# renglones del ancho anterior, y la altura y la barra se persiguen sin fin.
	marg.minimum_size_changed.connect(func(): b.custom_minimum_size.y = marg.get_combined_minimum_size().y)
	b.custom_minimum_size.y = 0
	b.pressed.connect(_elegir.bind(h, m))
	b.ready.connect(func(): b.custom_minimum_size.y = marg.get_combined_minimum_size().y)
	return b


func _elegir(h: Hueco, m: ModuloDef) -> void:
	if m == _modulo_de(h):
		_llenar_ficha(h)
		return
	_montar(h, m)
	FlotaJugador.guardar()
	_actualizar_recuadros()
	_actualizar_cabecera()
	_llenar_ficha(h)
	h.boton.pivot_offset = h.boton.size * 0.5
	TweenFX.punch_in(h.boton, 0.18, 0.12)
	TweenFX.flash(h.etiqueta_modulo, 0.06, 2)


## Devuelve la clase elegida a sus módulos de serie.
func _de_fabrica() -> void:
	FlotaJugador.restaurar(_diseno())
	_mostrar_nave(_i_nave)


func _aparecer(c: Control, retraso: float) -> void:
	c.modulate.a = 0.0
	var t := create_tween()
	t.tween_interval(retraso)
	t.tween_property(c, "modulate:a", 1.0, 0.25)
