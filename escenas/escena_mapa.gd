## Base de las escenas de prueba que se montan sobre el mapa: la cámara (mover,
## zoom, girar), el punto bajo el ratón, la niebla de guerra con sus recuadros
## de contacto y las esperas y fotos de las capturas automáticas. La escena
## necesita los nodos MapaPrueba, Pivote/Brazo/Camara e Interfaz/Texto.
extends Node3D

const PERFILES := [
	preload("res://datos/dificultad/couch_general.tres"),
	preload("res://datos/dificultad/comandante.tres"),
	preload("res://datos/dificultad/abisal.tres"),
]
## Altura del plano en el que se mueven las naves.
const PLANO := 30.0

@onready var _mapa: Node3D = $MapaPrueba
@onready var _camara: Camera3D = $Pivote/Brazo/Camara
@onready var _pivote: Node3D = $Pivote
@onready var _brazo: Node3D = $Pivote/Brazo
@onready var _texto: Label = $Interfaz/Texto

## Solo en las escenas que llaman a _montar_vision.
var vision: SistemaVision
var marcas: MarcasContacto
var _nivel := 0
## Prueba: en Abisal, quitar los círculos de luz (realce de lo que ves, luz de
## lectura) y dejar las luces del mundo sobre una luz general tenue.
var _solo_luz_natural := false

var _distancia := 1400.0
var _girando := false
## Límites del zoom (m) y de la inclinación de la cámara (grados).
var _zoom_limites := Vector2(80.0, 5000.0)
var _inclinacion_limites := Vector2(-88.0, -15.0)


# --- Niebla de guerra -----------------------------------------------------------

func _montar_vision(nivel: int) -> void:
	_nivel = nivel
	vision = SistemaVision.new()
	vision.name = "Vision"
	vision.perfil = PERFILES[nivel].duplicate()
	ArmamentoNave.blindaje_por_zonas = vision.perfil.blindaje_por_zonas
	vision.mapa = _mapa.get_node("Relieve")
	add_child(vision)
	_solo_luz_natural = "--sin-circulos" in OS.get_cmdline_user_args()
	_aplicar_luz_natural()
	marcas = MarcasContacto.new()
	marcas.vision = vision
	$Interfaz.add_child(marcas)


func poner_nivel(i: int) -> void:
	_nivel = i
	vision.perfil = PERFILES[i].duplicate()
	ArmamentoNave.blindaje_por_zonas = vision.perfil.blindaje_por_zonas
	_aplicar_luz_natural()


## Couch General y Comandante llevan siempre la luz general tenue; quitar los
## círculos solo existe en Abisal.
func _aplicar_luz_natural() -> void:
	var abisal := vision.perfil.vision == Tipos.Vision.CASI_NULA
	vision.sin_circulos = _solo_luz_natural and abisal
	_mapa.get_node("Atmosfera").solo_luz_natural = _solo_luz_natural or not abisal


# --- Cámara ---------------------------------------------------------------------

## W A S D o flechas, a `velocidad` metros por segundo. Con `con_a` en false la
## tecla A queda libre para otra cosa.
func _mover_camara(delta: float, velocidad: float, con_a := true) -> void:
	var mover := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		mover.z -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		mover.z += 1
	if (con_a and Input.is_key_pressed(KEY_A)) or Input.is_key_pressed(KEY_LEFT):
		mover.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		mover.x += 1
	if mover != Vector3.ZERO:
		_pivote.translate(mover.normalized() * velocidad * delta)


## ¿Están pulsados a la vez el botón izquierdo y el derecho? Así se arrastra el
## mapa: las escenas olvidan entonces el clic que hubiera a medias.
static func ambos_botones(e: InputEvent) -> bool:
	const AMBOS := MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT
	return e is InputEventMouse and (e.button_mask & AMBOS) == AMBOS


## Mueve el mapa `pixeles` con el ratón, como si se agarrara por el centro de la
## pantalla. Hacia el fondo un píxel son más metros cuanto más tumbada la cámara.
func _arrastrar_mapa(pixeles: Vector2) -> void:
	var metros := 2.0 * _distancia * tan(deg_to_rad(_camara.fov) * 0.5) / get_viewport().get_visible_rect().size.y
	_pivote.translate(Vector3(-pixeles.x, 0.0, -pixeles.y / sin(absf(_brazo.rotation.x))) * metros)


## Rueda = zoom, botón central = girar, izquierdo y derecho a la vez = mover.
func _entrada_camara(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_distancia = maxf(_zoom_limites.x, _distancia * 0.88)
			_aplicar_zoom()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_distancia = minf(_zoom_limites.y, _distancia * 1.12)
			_aplicar_zoom()
		elif e.button_index == MOUSE_BUTTON_MIDDLE:
			_girando = e.pressed
	elif e is InputEventMouseMotion and ambos_botones(e):
		_arrastrar_mapa(e.relative)
	elif e is InputEventMouseMotion and _girando:
		_pivote.rotate_y(-e.relative.x * 0.005)
		_brazo.rotation.x = clampf(_brazo.rotation.x - e.relative.y * 0.004,
				deg_to_rad(_inclinacion_limites.x), deg_to_rad(_inclinacion_limites.y))


func _aplicar_zoom() -> void:
	_camara.position = Vector3(0, 0, _distancia)


## Punto del plano de las naves bajo el cursor; null si apunta al horizonte.
func _punto_bajo_raton(pos: Vector2) -> Variant:
	var origen := _camara.project_ray_origin(pos)
	var dir := _camara.project_ray_normal(pos)
	if dir.y > -0.01:
		return null
	return origen + dir * ((PLANO - origen.y) / dir.y)


# --- Capturas automáticas -------------------------------------------------------

## Valor de `nombre=valor` en la línea de órdenes ("" si no está).
static func _argumento(nombre: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(nombre + "="):
			return a.get_slice("=", 1)
	return ""


func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Espera a que se cumpla `condicion`, `tope` segundos como mucho. Devuelve los
## segundos que esperó.
func _hasta(condicion: Callable, tope := INF) -> float:
	var t := 0.0
	while t < tope and not condicion.call():
		await get_tree().process_frame
		t += get_process_delta_time()
	return t


func _foto(carpeta: String, nombre: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(carpeta.path_join(nombre + ".png"))
	print("Captura: ", nombre)


func _vista(centro: Vector3, distancia: float, inclinacion: float) -> void:
	_pivote.position = Vector3(centro.x, 0, centro.z)
	_distancia = distancia
	_brazo.rotation.x = deg_to_rad(inclinacion)
	_aplicar_zoom()
