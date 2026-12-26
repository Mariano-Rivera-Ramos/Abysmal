## Pantallita del glosario: unas naves de verdad en un trozo de fondo marino, para
## mandarlas con las mismas órdenes que en batalla. Tiene su propio mundo 3D y solo
## se dibuja mientras se ve.
##
##   practica.practicar(ficha)   # pone sus naves en esa formación
##
## Clic elige una nave y arrastrar, las del recuadro (Mayús suma); clic derecho
## mueve en sigilo y doble clic derecho a toda máquina; arrastrar el derecho traza
## el frente. Las naves que se mandan aparte dejan su puesto; al mandar a todas o
## elegir formación, vuelven. La cámara es la de la batalla (MandoCamara) y F va a
## las elegidas; las teclas valen mientras la pantallita tiene el foco, que coge al
## pasar el ratón por encima.
class_name PracticaFormaciones
extends SubViewportContainer

const SEPARACIONES := Vector2(40.0, 110.0)
## Las órdenes no salen de este radio (m).
const RADIO_AGUA := 250.0
const FONDO := -30.0
## Píxeles para que un clic derecho cuente como arrastre.
const MINIMO_ARRASTRE := 12.0
const ZOOM := Vector2(80.0, 900.0)
## La cámara no se aleja más del centro (m): fuera no hay nada que ver.
const RADIO_CAMARA := 400.0

## Dónde está el agua de esta pantallita. Las naves de todas comparten la rejilla de
## vecinos y los grupos: si hay varias a la vez, cada una va lejos de las demás.
var centro := Vector3.ZERO
var motores: Array[MotorNave] = []
## Nunca vacía: un clic o un recuadro en el agua no la cambian.
var seleccion: Array[MotorNave] = []
## La formación de la ficha.
var grupo := GrupoFlota.new()
## `grupo` y, detrás, los de las naves mandadas aparte.
var grupos: Array[GrupoFlota] = [grupo]

var _naves: Array[DisenoNave] = []
var _aros := {}
var _pantalla := SubViewport.new()
var _pivote := Node3D.new()
var _brazo := Node3D.new()
var _camara := Camera3D.new()
var _dibujo := DibujoOrdenes.new(-6.0)
var _mat_aro := DibujoOrdenes.material(DibujoOrdenes.COLOR_SELECCION)
var _raton := Vector2.ZERO
var _recuadro := RecuadroSeleccion.new()
var _der_desde: Variant = null
var _der_pantalla := Vector2.ZERO
var _der_doble := false


func _init() -> void:
	stretch = true
	# El recuadro puede seguir al ratón hasta fuera de la pantallita.
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	mouse_entered.connect(grab_focus)
	_pantalla.own_world_3d = true
	_pantalla.msaa_3d = Viewport.MSAA_4X
	add_child(_pantalla)
	_crear_mundo()
	_pantalla.add_child(_dibujo)
	_pantalla.add_child(grupo)
	add_child(_recuadro)


func _crear_mundo() -> void:
	_crear_luz()
	_crear_suelo()
	_camara.fov = 45.0
	_brazo.add_child(_camara)
	_pivote.add_child(_brazo)
	_pantalla.add_child(_pivote)
	encuadrar()


func _crear_luz() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.004, 0.02, 0.028)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.25, 0.4, 0.46)
	e.ambient_light_energy = 1.4
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	# Con la cámara tumbada, esconde el borde de la arena.
	e.fog_enabled = true
	e.fog_light_color = e.background_color
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_density = 1.0
	e.fog_depth_begin = 700.0
	e.fog_depth_end = 1600.0
	var entorno := WorldEnvironment.new()
	entorno.environment = e
	_pantalla.add_child(entorno)
	var luz := DirectionalLight3D.new()
	luz.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	luz.light_color = Color(0.8, 0.9, 1.0)
	luz.light_energy = 2.4
	_pantalla.add_child(luz)


func _crear_suelo() -> void:
	# Arena con manchas: sin ellas no se nota que las naves avanzan.
	var ruido := NoiseTexture2D.new()
	ruido.seamless = true
	ruido.noise = FastNoiseLite.new()
	ruido.color_ramp = Gradient.new()
	ruido.color_ramp.set_color(0, Color(0.02, 0.05, 0.06))
	ruido.color_ramp.set_color(1, Color(0.1, 0.17, 0.18))
	var arena := StandardMaterial3D.new()
	arena.albedo_texture = ruido
	arena.uv1_scale = Vector3(12.0, 12.0, 1.0)
	arena.roughness = 1.0
	var plano := PlaneMesh.new()
	plano.size = Vector2(4000.0, 4000.0)
	plano.material = arena
	var suelo := EfectosArmas.malla_sin_sombra(plano, null)
	suelo.position = centro + Vector3(0.0, FONDO, 0.0)
	_pantalla.add_child(suelo)


## Vuelve a la vista de siempre, con la flota en el centro.
func encuadrar() -> void:
	MandoCamara.encuadrar(_camara, grupo.destino, 220.0, -55.0)


# --- Flota ----------------------------------------------------------------------

## Pone las naves de `ficha` en su formación. Si ya están en el agua, se forman
## navegando donde estén; si la ficha lleva otras, se cambian y salen formadas.
func practicar(ficha: FichaGlosario) -> void:
	if ficha.naves != _naves:
		_crear_flota(ficha)
	else:
		_formar(ficha.formacion, ficha.separacion)
	elegir_todas()


func _crear_flota(ficha: FichaGlosario) -> void:
	for m in motores:
		m.nave.queue_free()
	motores.clear()
	_aros.clear()
	_naves = ficha.naves
	for d in _naves:
		motores.append(_nave(d))
	_formar(ficha.formacion, ficha.separacion)
	_colocar(grupo, centro, 0.0)


## Deja las naves de `g` quietas y ya formadas en `punto`.
func _colocar(g: GrupoFlota, punto: Vector3, rumbo: float) -> void:
	g.centro = punto
	g.destino = punto
	g.rumbo = rumbo
	g.rumbo_final = rumbo
	g.velocidad = 0.0
	g.moviendo = false
	var puestos := g.puestos_mundo()
	for i in puestos.size():
		var m := g.motores[i]
		m.nave.global_position = puestos[i]
		m.nave.rotation.y = rumbo
		m.parar()
		m.velocidad = 0.0


## Una nave en el agua, con sus armas y su motor.
func _botar(d: DisenoNave, bando: int, afinacion: Afinacion = null) -> MotorNave:
	var n: Node3D = d.casco.modelo.instantiate()
	_pantalla.add_child(n)
	ArmamentoNave.montar(n, d, bando, afinacion)
	return MotorNave.montar(n, d.casco)


## Una de las que se mandan, con su aro y su nombre.
func _nave(d: DisenoNave) -> MotorNave:
	var m := _botar(d, 0)
	var n := m.nave
	# Las armas, quietas: con una batalla en pausa detrás del glosario, su
	# antiproximidad derribaría los torpedos de esa batalla.
	ArmamentoNave.de(n).set_physics_process(false)
	var aro := DibujoOrdenes.aro(m.radio * 1.05, maxf(1.5, m.radio * 0.06), _mat_aro)
	aro.position.y = _dibujo.altura
	n.add_child(aro)
	_aros[m] = aro
	var nombre := Label3D.new()
	nombre.text = d.casco.nombre
	nombre.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nombre.fixed_size = true
	nombre.no_depth_test = true
	nombre.pixel_size = 0.0008
	nombre.outline_size = 10
	nombre.offset = Vector2(0.0, 60.0)
	n.add_child(nombre)
	return m


func elegir_todas() -> void:
	seleccion = motores.duplicate()


## Todas a su puesto, también las que iban aparte.
func _formar(tipo: FormacionFlota.Tipo, separacion: float) -> void:
	for g in grupos.slice(1):
		g.queue_free()
	grupos.assign([grupo])
	grupo.formar(motores, tipo, separacion)


## El grupo que tiene exactamente las naves elegidas, o uno nuevo con ellas. Si
## son todas, vuelven a la formación de la ficha.
func _grupo_de_seleccion() -> GrupoFlota:
	var exacto := GrupoFlota.exacto(grupos, seleccion)
	if exacto:
		return exacto
	if seleccion.size() == motores.size():
		_formar(grupo.tipo, grupo.separacion)
		return grupo
	GrupoFlota.sacar(seleccion, grupos, grupo)
	var aparte := GrupoFlota.new()
	_pantalla.add_child(aparte)
	grupos.append(aparte)
	aparte.formar(seleccion, grupo.tipo, grupo.separacion)
	return aparte


## Manda lo elegido a `punto`, en formación.
func ordenar(punto: Vector3, rumbo := NAN, marcha := GrupoFlota.SIGILO) -> void:
	_grupo_de_seleccion().mover_a(_en_el_agua(punto), rumbo, marcha)


func _en_el_agua(punto: Vector3) -> Vector3:
	return centro + (punto - centro).limit_length(RADIO_AGUA)


## Doble clic: la orden que acaba de dar el primer clic pasa a toda máquina.
func acelerar() -> void:
	_grupo_de_seleccion().poner_marcha(GrupoFlota.TODA)


# --- Cada fotograma -------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if has_focus():
		MandoCamara.teclas(_camara, delta, _camara.position.z)
	_pivote.position = centro + (_pivote.position - centro).limit_length(RADIO_CAMARA)
	for m in motores:
		_aros[m].visible = m in seleccion
	for g in grupos:
		_dibujo.camino(g, seleccion)
	var vista := _vista_arrastre(_raton)
	if not vista.is_empty():
		_dibujo.arrastre(vista)
	_dibujo.volcar()


# --- Entrada --------------------------------------------------------------------

func _gui_input(e: InputEvent) -> void:
	MandoCamara.entrada(e, _camara, ZOOM)
	if e is InputEventMouse:
		_raton = e.position
	if MandoCamara.ambos_botones(e):
		_recuadro.cancelar()
		_der_desde = null
	elif e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_LEFT:
				if e.pressed:
					_recuadro.empezar(e.position)
				elif _recuadro.activo():
					var elegidas := _recuadro.soltar(e.position, motores, _camara, seleccion, e.shift_pressed)
					if not elegidas.is_empty():
						seleccion = elegidas
			MOUSE_BUTTON_RIGHT:
				if e.pressed:
					_der_desde = _punto_del_agua(e.position)
					_der_pantalla = e.position
					_der_doble = e.double_click
				else:
					_soltar_derecho(e.position)
	elif e is InputEventMouseMotion:
		_recuadro.estirar(e.position)
	elif e is InputEventKey and e.keycode == KEY_F and e.pressed:
		MandoCamara.ir_a(_camara, MotorNave.centro_de(seleccion))
	elif MandoCamara.doble_retroceso(e):
		encuadrar()
	# Sin esto, la rueda movería el texto de al lado y las flechas, el foco.
	if e is InputEventMouseButton or (e is InputEventKey and (e.keycode == KEY_F or e.keycode in MandoCamara.TECLAS)):
		accept_event()


func _punto_del_agua(pos: Vector2) -> Variant:
	return Plane(Vector3.UP, 0.0).intersects_ray(_camara.project_ray_origin(pos), _camara.project_ray_normal(pos))


## Lo que pasaría al soltar el arrastre derecho en `pos` (FormacionFlota.frente).
## Vacío si no llega a ser un arrastre.
func _vista_arrastre(pos: Vector2) -> Dictionary:
	if _der_desde == null or pos.distance_to(_der_pantalla) < MINIMO_ARRASTRE:
		return {}
	var hasta: Variant = _punto_del_agua(pos)
	if hasta == null:
		return {}
	var ordenadas := GrupoFlota.ordenar_por_tamano(seleccion)
	var vista := FormacionFlota.frente(grupo.tipo, _der_desde, hasta - _der_desde, FormacionFlota.medidas_de(ordenadas), grupo.separacion, SEPARACIONES)
	# Como en `ordenar`: las sombras salen donde las naves llegarán de verdad.
	var pedido: Vector3 = vista.centro
	vista.centro = _en_el_agua(pedido)
	for i in ordenadas.size():
		vista.puestos[i] += vista.centro - pedido
	vista.motores = ordenadas
	return vista


func _soltar_derecho(pos: Vector2) -> void:
	if _der_desde == null:
		return
	var vista := _vista_arrastre(pos)
	var punto: Vector3 = _der_desde
	_der_desde = null
	if not vista.is_empty():
		_grupo_de_seleccion().cambiar(grupo.tipo, vista.separacion)
		ordenar(vista.centro, vista.rumbo, GrupoFlota.TODA if _der_doble else GrupoFlota.SIGILO)
	elif _der_doble:
		acelerar()
	else:
		ordenar(punto)
