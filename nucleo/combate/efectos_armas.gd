## Piezas visuales compartidas por las armas: burbujas, destellos y
## explosiones submarinas. Las explosiones de todas las facciones parten de
## la misma bola de burbujas (referencia explosion-submarina.png); cada
## elemento la tiñe con su color y le añade lo suyo (el fuego, brasas).
class_name EfectosArmas
extends RefCounted

const SHADER_ATLAS := preload("res://nucleo/combate/efecto_atlas.gdshader")
const SHADER_BURBUJA := preload("res://nucleo/combate/burbuja.gdshader")

## Color de bando en las estelas: dice quién disparó (tuyo o enemigo) sin
## tapar el color del elemento, que sigue en el trazo, el fogonazo y el
## primer hervor de las burbujas. Los mismos tonos que los recuadros de
## contacto (MarcasContacto): cian lo tuyo, ámbar lo enemigo.
const COLOR_PROPIO := Color(0.3, 0.85, 1.0)
const COLOR_ENEMIGO := Color(1.0, 0.62, 0.2)
## Bando que se considera "tuyo". SistemaVision lo fija al entrar en escena.
static var bando_jugador := 0

## Cuánto más grandes se dibujan todos los estallidos (explosiones e impactos)
## respecto al radio de sus datos. Solo cambia el dibujo: ni el daño, ni la luz,
## ni la niebla que abren, ni cuántas partículas sueltan.
const ESCALA_ESTALLIDOS := 1.3

static var _mat_burbuja: ShaderMaterial
static var _mats_burbuja_tinte := {}
static var _malla_burbuja: QuadMesh
static var _malla_chispa: SphereMesh
static var _mats_aditivos := {}
static var _mats_atlas := {}
static var _malla_atlas: QuadMesh


static func material_burbuja(tinte_agua: Color = Color.BLACK) -> ShaderMaterial:
	if tinte_agua == Color.BLACK:
		if _mat_burbuja == null:
			_mat_burbuja = ShaderMaterial.new()
			_mat_burbuja.shader = SHADER_BURBUJA
		return _mat_burbuja
	var clave := tinte_agua.to_html()
	if not _mats_burbuja_tinte.has(clave):
		var m := ShaderMaterial.new()
		m.shader = SHADER_BURBUJA
		m.set_shader_parameter("tinte", tinte_agua)
		_mats_burbuja_tinte[clave] = m
	return _mats_burbuja_tinte[clave]


static func color_bando(bando: int) -> Color:
	return COLOR_PROPIO if bando == bando_jugador else COLOR_ENEMIGO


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


## Cuadro de un estallido animado con un atlas de Blender (efecto_atlas.gdshader).
## Los del mismo atlas y color comparten malla y material; lo de cada uno, y su
## `progreso` y `opacidad`, se ponen con set_instance_shader_parameter.
static func malla_atlas(ruta: String, columnas: int, filas: int, color: Color, energia_calor: float, suavizado: float, adelanto: float) -> MeshInstance3D:
	var clave := [ruta, color]
	if not _mats_atlas.has(clave):
		var mat := ShaderMaterial.new()
		mat.shader = SHADER_ATLAS
		mat.set_shader_parameter("atlas", textura(ruta))
		mat.set_shader_parameter("columnas", columnas)
		mat.set_shader_parameter("filas", filas)
		mat.set_shader_parameter("color_nucleo", color)
		_mats_atlas[clave] = mat
	var m := cuadro_a_camara(_mats_atlas[clave], suavizado, adelanto)
	m.set_instance_shader_parameter(&"energia_calor", energia_calor)
	return m


## Cuadro que mira siempre a la cámara, para un sombreador con `suavizado` y `adelanto`.
static func cuadro_a_camara(material: Material, suavizado: float, adelanto: float) -> MeshInstance3D:
	if _malla_atlas == null:
		_malla_atlas = QuadMesh.new()
	var m := malla_sin_sombra(_malla_atlas, material)
	m.set_instance_shader_parameter(&"suavizado", suavizado)
	m.set_instance_shader_parameter(&"adelanto", adelanto)
	return m


## Malla que solo se ve: no da sombra.
static func malla_sin_sombra(malla: Mesh, material: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = malla
	m.material_override = material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## Bolita que brilla: el magnesio de la bengala y su brasa.
static func nucleo_brillante(color: Color, energia: float) -> MeshInstance3D:
	return malla_sin_sombra(SphereMesh.new(), material_aditivo(color, energia))


## Luz de un arma o un estallido, sin sombra: abre la niebla de guerra
## (SistemaVision.luz_reveladora). Falta añadirla a su nodo.
static func luz(color: Color, alcance: float, energia: float, atenuacion := 1.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.omni_range = alcance
	l.omni_attenuation = atenuacion
	l.light_energy = energia
	l.shadow_enabled = false
	SistemaVision.luz_reveladora(l)
	return l


## Emisor de burbujas en coordenadas del mundo: se quedan donde nacen y suben.
## `calor` es el color con el que brillan al nacer (negro = burbuja fría).
## `bando` (>= 0) tiñe la estela con el color de bando: con calor, el brillo
## se enfría hacia ese color y dura casi toda la vida de la burbuja, así se
## sigue la línea hasta el tirador; sin calor (torpedos, que no alumbran),
## solo se tiñe el agua de la burbuja y se ve cuando algo la ilumina.
static func burbujas(cantidad: int, vida: float, tamano: float, calor: Color = Color.BLACK, bando: int = -1) -> CPUParticles3D:
	if _malla_burbuja == null:
		_malla_burbuja = QuadMesh.new()
	var p := CPUParticles3D.new()
	p.amount = maxi(cantidad, 1)
	p.lifetime = vida
	p.mesh = _malla_burbuja
	var tinte := color_bando(bando) if bando >= 0 else Color.BLACK
	p.material_override = material_burbuja(tinte)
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
	if bando >= 0 and calor != Color.BLACK:
		# Nace con el color del arma y se enfría al color del bando.
		# Más saturado que el recuadro: muchas burbujas juntas suman y blanquean.
		var t := Color(pow(tinte.r, 1.6), pow(tinte.g, 1.6), pow(tinte.b, 1.6))
		rampa.add_point(0.1, Color(calor.r * 0.35 + t.r * 0.3, calor.g * 0.35 + t.g * 0.3, calor.b * 0.35 + t.b * 0.3, 0.8))
		rampa.add_point(0.3, Color(t.r * 0.42, t.g * 0.42, t.b * 0.42, 0.75))
		rampa.add_point(0.8, Color(t.r * 0.22, t.g * 0.22, t.b * 0.22, 0.55))
	else:
		rampa.add_point(0.12, Color(calor.r * 0.3, calor.g * 0.3, calor.b * 0.3, 0.75))
		rampa.add_point(0.4, Color(0.0, 0.0, 0.0, 0.6))
	p.color_ramp = rampa
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Burbujas que un estallido de `radio` metros lanza en todas direcciones de una
## vez. `empuje` y `freno`: mínimo y máximo, en radios por segundo.
static func burbujas_estallido(cantidad: int, vida: float, tamano: float, calor: Color, explosividad: float, radio: float, radio_emision: float, empuje: Vector2, freno: Vector2) -> CPUParticles3D:
	var b := burbujas(cantidad, vida, tamano, calor)
	b.one_shot = true
	b.explosiveness = explosividad
	b.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	b.emission_sphere_radius = radio_emision
	b.spread = 180.0
	b.initial_velocity_min = radio * empuje.x
	b.initial_velocity_max = radio * empuje.y
	b.damping_min = radio * freno.x
	b.damping_max = radio * freno.y
	return b


## Cómo suben, una vez frenado el empujón, las burbujas de un estallido
## (RafagasParticulas.soltar): aceleración mínima y máxima, y segundos que
## aceleran antes de seguir a velocidad constante. Crece con el tamaño, como en
## las estelas. Las menudas suben algo más deprisa, o no se notaría.
static func subida_burbujas(tamano: float) -> Vector3:
	var a := clampf(1.5, tamano, tamano * 2.5)
	return Vector3(a * 0.25, a, 2.5)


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


## Cómo caen los copos (la `subida` de RafagasParticulas.soltar, hacia abajo).
const CAIDA_COPOS := Vector3(-1.5, -0.5, 2.0)


## Copos de escarcha que un estallido de `radio` metros deja en el agua.
static func copos(cantidad: int, radio: float, color: Color) -> CPUParticles3D:
	var p := chispas(cantidad, 4.0, radio * 0.8, clampf(radio * 0.025, 0.15, 1.0), color)
	p.material_override = material_aditivo(color.lerp(Color(0.75, 0.85, 1.0), 0.7), 0.8)
	p.gravity = Vector3.ZERO
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radio * 0.6
	var rampa := Gradient.new()
	rampa.set_color(0, Color.WHITE)
	rampa.set_color(1, Color(0.2, 0.2, 0.5, 0.0))
	p.color_ramp = rampa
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


## Un disparo que da en un casco: chispazo, vapor y metal fundido. `normal`
## apunta hacia fuera del casco (de vuelta al tirador). Sin el atlas de
## Blender, cae en una explosión pequeña como antes.
static func impacto(padre: Node, pos: Vector3, radio: float, color: Color, radio_luz: float, duracion_luz: float, normal: Vector3 = Vector3.UP, contra_roca: bool = false) -> Node3D:
	if not ImpactoCasco.hay_atlas():
		return explosion(padre, pos, radio, color, radio_luz, duracion_luz)
	var i := ImpactoCasco.new()
	i.contra_roca = contra_roca
	i.radio = radio
	i.color = color
	i.radio_luz = radio_luz
	i.duracion_luz = duracion_luz
	i.normal = normal.normalized() if normal.length() > 0.01 else Vector3.UP
	padre.add_child(i)
	i.global_position = pos
	return i


## Un destello corto: fogonazo de cañón, chispazo, brillo de carga.
static func destello(padre: Node, pos: Vector3, tamano: float, color: Color, alcance_luz: float, duracion: float, energia_luz: float = 4.0, luz_corta := false) -> Destello:
	var d := Destello.new()
	d.tamano = tamano
	d.color = color
	d.alcance_luz = alcance_luz
	d.duracion = duracion
	d.energia_luz = energia_luz
	d.luz_corta = luz_corta
	padre.add_child(d)
	d.global_position = pos
	return d


## Luz de un estallido en el instante `t`: un chispazo blanco las primeras
## décimas (hasta el triple de fuerte), luego se apaga al cuadrado y parpadea
## como el fuego mientras queda calor. `semilla` desfasa el parpadeo para que
## dos estallidos juntos no tiemblen a la vez. Con Effekseer apagado (tecla E
## de la prueba de explosiones) vuelve la luz de antes, para comparar.
static func energia_luz(t: float, duracion: float, energia: float, semilla: float) -> float:
	var k := clampf(t / maxf(duracion, 0.05), 0.0, 1.0)
	if not EfectosEffekseer.activo:
		return energia * pow(1.0 - k, 2.0)  # la luz de antes, para comparar
	var chispazo := 1.0 + 2.0 * exp(-t * 16.0)
	var parpadeo := 1.0 + 0.25 * (1.0 - k) * sin(t * 47.0 + semilla) * sin(t * 13.0 + semilla * 1.7)
	return energia * pow(1.0 - k, 2.0) * chispazo * parpadeo


## Color de esa luz: nace casi blanca y se enfría al color del elemento en la
## primera mitad de su vida.
static func color_luz(color: Color, t: float, duracion: float) -> Color:
	if not EfectosEffekseer.activo:
		return color
	var k := clampf(t / maxf(duracion * 0.5, 0.03), 0.0, 1.0)
	return Color(1.0, 0.97, 0.9).lerp(color, sqrt(k))


## Fogonazo de cañón: el destello de siempre más las lenguas, el chispazo en
## estrella y el humo de Effekseer, que salen hacia `direccion`.
## `foco` > 0 le pone un foco visual (Destello.foco) que alumbra la nave.
## `luz_corta`: una sola luz pequeña y barata (Destello.luz_corta).
static func fogonazo(padre: Node, pos: Vector3, tamano: float, color: Color, alcance_luz: float, duracion: float, energia_luz_: float, direccion: Vector3, foco := 0.0, luz_corta := false) -> Destello:
	var d := destello(padre, pos, tamano, color, alcance_luz, duracion, energia_luz_, luz_corta)
	d.foco = foco
	d.efecto_effekseer = "fogonazo"
	d.direccion = direccion
	return d


## Se borra sola cuando acaba de emitir.
static func soltar_y_borrar(emisor: GeometryInstance3D, despues: float) -> void:
	emisor.set(&"emitting", false)
	var t := emisor.get_tree().create_timer(despues, false)
	t.timeout.connect(emisor.queue_free)


## Grupo del nodo del que cuelga lo que hay en el agua en una batalla.
const GRUPO_PARTIDA := &"partida"

## La batalla en curso de `nodo`, su pantallita o su escena: lo compartido que cuelga de ella se va con ella.
static func escena_de(nodo: Node) -> Node:
	while not nodo is SubViewport and not nodo.is_in_group(GRUPO_PARTIDA) and nodo.get_parent() != nodo.get_tree().root:
		nodo = nodo.get_parent()
	return nodo


# --- Rendimiento ----------------------------------------------------------------

static var _texturas := {}
static var _procesos := {}


## Textura que se queda cargada. Con load() a secas se descargaba al apagarse la
## última explosión y la siguiente la volvía a leer del disco (un tirón de 0,1 s).
static func textura(ruta: String) -> Texture2D:
	if not _texturas.has(ruta):
		_texturas[ruta] = load(ruta)
	return _texturas[ruta]


## Carga lo que usan los estallidos al montar las naves, no en el primer disparo.
static func preparar() -> void:
	if not _texturas.is_empty():
		return
	for ruta: String in [ExplosionSubmarina.RUTA_ATLAS, ImpactoCasco.RUTA_ATLAS, ImplosionHelada.RUTA_RUIDO]:
		if ResourceLoader.exists(ruta):
			textura(ruta)


## El mismo emisor, calculado en la GPU: con muchas explosiones a la vez, las
## burbujas en CPU se comían el fotograma. Suelta el emisor original.
## `zona` es la caja (local) de la que no salen las partículas.
static func a_gpu(p: CPUParticles3D, zona: AABB) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	# El material de proceso (rampas y curvas) se comparte entre emisores iguales.
	var clave := [p.direction, p.spread, p.initial_velocity_min, p.initial_velocity_max, p.gravity,
		p.damping_min, p.damping_max, p.scale_amount_min, p.scale_amount_max, p.emission_shape,
		p.emission_sphere_radius, p.emission_box_extents, p.color_ramp.colors, p.color_ramp.offsets,
		p.scale_amount_curve != null].hash()
	if _procesos.has(clave):
		g.process_material = _procesos[clave]
	else:
		g.convert_from_particles(p)
		_procesos[clave] = g.process_material
	g.amount = p.amount
	g.lifetime = p.lifetime
	g.one_shot = p.one_shot
	g.explosiveness = p.explosiveness
	g.local_coords = p.local_coords
	g.fixed_fps = 0
	g.interpolate = false
	g.draw_pass_1 = p.mesh
	g.material_override = p.material_override
	g.cast_shadow = p.cast_shadow
	g.transform = p.transform
	g.visibility_aabb = zona
	g.emitting = false
	p.free()
	return g


## Caja centrada de semilado `r`.
static func caja(r: float) -> AABB:
	return AABB(Vector3.ONE * -r, Vector3.ONE * r * 2.0)
