## Los controles de la cámara estratégica, iguales en la batalla (escena_mapa.gd) y
## en la práctica del glosario. La cámara cuelga de un brazo que se inclina, y el
## brazo, de un pivote que se mueve por el mapa y gira: Pivote/Brazo/Camara. Su
## distancia al pivote es el zoom.
class_name MandoCamara
extends RefCounted

## Límites del zoom (m) y de la inclinación (grados).
const ZOOM := Vector2(80.0, 5000.0)
const INCLINACION := Vector2(-88.0, -15.0)
## Las que atiende `teclas`.
const TECLAS: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]
## Entre las dos pulsaciones de un doble Retroceso.
const DOBLE_MS := 400

static var _ms_retroceso := -DOBLE_MS


## W A S D o flechas, a `velocidad` metros por segundo. Con `con_a` en false la
## tecla A queda libre para otra cosa.
static func teclas(camara: Camera3D, delta: float, velocidad: float, con_a := true) -> void:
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
		_pivote(camara).translate(mover.normalized() * velocidad * delta)


## Rueda = zoom, botón central = girar, izquierdo y derecho a la vez = mover.
static func entrada(e: InputEvent, camara: Camera3D, zoom := ZOOM, inclinacion := INCLINACION) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			camara.position.z = maxf(zoom.x, camara.position.z * 0.88)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camara.position.z = minf(zoom.y, camara.position.z * 1.12)
	elif e is InputEventMouseMotion and ambos_botones(e):
		_arrastrar(camara, e.relative)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		var brazo: Node3D = camara.get_parent()
		_pivote(camara).rotate_y(-e.relative.x * 0.005)
		brazo.rotation.x = clampf(brazo.rotation.x - e.relative.y * 0.004, deg_to_rad(inclinacion.x), deg_to_rad(inclinacion.y))


## ¿Están pulsados a la vez el botón izquierdo y el derecho? Así se arrastra el
## mapa: quien lo use olvida entonces el clic que hubiera a medias.
static func ambos_botones(e: InputEvent) -> bool:
	const AMBOS := MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT
	return e is InputEventMouse and (e.button_mask & AMBOS) == AMBOS


## Lleva la cámara a `punto` sin cambiar el zoom ni el giro.
static func ir_a(camara: Camera3D, punto: Vector3) -> void:
	_pivote(camara).position = Vector3(punto.x, 0.0, punto.z)


## Pone la cámara mirando a `punto` desde `distancia` metros, con esa inclinación
## (grados) y sin giro.
static func encuadrar(camara: Camera3D, punto: Vector3, distancia: float, inclinacion: float) -> void:
	ir_a(camara, punto)
	_pivote(camara).rotation = Vector3.ZERO
	(camara.get_parent() as Node3D).rotation.x = deg_to_rad(inclinacion)
	camara.position.z = distancia


## ¿Es `e` la segunda pulsación seguida de Retroceso?
static func doble_retroceso(e: InputEvent) -> bool:
	if not (e is InputEventKey and e.keycode == KEY_BACKSPACE and e.pressed and not e.echo):
		return false
	var ahora := Time.get_ticks_msec()
	var doble := ahora - _ms_retroceso < DOBLE_MS
	_ms_retroceso = -DOBLE_MS if doble else ahora
	return doble


## Mueve el mapa `pixeles` con el ratón, como si se agarrara por el centro de la
## pantalla. Hacia el fondo un píxel son más metros cuanto más tumbada la cámara.
static func _arrastrar(camara: Camera3D, pixeles: Vector2) -> void:
	var brazo: Node3D = camara.get_parent()
	var metros := 2.0 * camara.position.z * tan(deg_to_rad(camara.fov) * 0.5) / camara.get_viewport().get_visible_rect().size.y
	_pivote(camara).translate(Vector3(-pixeles.x, 0.0, -pixeles.y / sin(absf(brazo.rotation.x))) * metros)


static func _pivote(camara: Camera3D) -> Node3D:
	return camara.get_parent().get_parent() as Node3D
