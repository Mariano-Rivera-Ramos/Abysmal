## Apuntar varias bengalas antes de disparar (biblia: tecnologia/armas.md, bengalas).
## Al activarla sale junto al cursor un círculo por cada bengala cargada (una por
## nave de las elegidas) y el ratón marca dónde cae cada una:
##   clic izquierdo     pone una zona. Otro clic sobre la última zona, o en
##                      cualquier sitio si ya están todas puestas, dispara
##   clic derecho       quita la última zona; sin zonas, sale
##   doble clic izq.    sin zonas puestas, repite las zonas de la última salva
##   Esc                sale sin disparar
## Cada clic cuenta al soltar el botón: si entretanto se pulsa el otro, es que se
## está moviendo el mapa (escena_mapa.gd) y no toca las zonas.
## El botón Bengala y la tecla B (`alternar`) la activan y, con zonas puestas,
## disparan.
##
## Si el nivel lo permite (PerfilDificultad.mostrar_alcance_bengala: todos menos
## Abisal), un círculo rayado que gira enseña lo que abrirá en la niebla cada
## bengala, bajo el cursor y en cada zona.
##
## No tiene reglas propias: lee la escena (prueba_ataque_arca.gd o una que la
## extienda) y lanza con su `lanzar_bengalas`.
class_name PunteriaBengalas
extends Control

const COLOR := Color(1.0, 0.86, 0.55)
## Píxeles alrededor de la última zona en los que otro clic dispara.
const RADIO_CLIC := 22.0
## Un doble clic justo después de disparar es parte de ese clic, no una orden.
const TRAS_DISPARAR_MS := 600
const RAYAS := 16
const VUELTA_S := 9.0
const POR_FILA := 10

var escena: Node
var activa := false
## Puntos del plano de las naves donde caerá cada bengala, en orden.
var zonas: Array[Vector3] = []
## Zonas de la última salva disparada.
var ultima_salva: Array[Vector3] = []

static var _rayas := PackedVector2Array()

var _raton := Vector2.ZERO
var _t := 0.0
var _msec_disparo := -TRAS_DISPARAR_MS
## Botón pulsado apuntando y aún sin soltar.
var _boton := MOUSE_BUTTON_NONE
## Su pulsación fue la segunda de un doble clic (al soltar, Godot no lo dice).
var _doble := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Bengalas que se pueden disparar ahora: una por nave elegida con la suya cargada.
func disponibles() -> int:
	return escena.naves_con_bengala().size()


func alternar() -> void:
	if not activa:
		_activar()
	elif zonas.is_empty():
		cancelar()
	else:
		disparar()


func _activar() -> void:
	if disponibles() == 0:
		escena.avisar_bengalas()
		return
	activa = true
	zonas.clear()
	_raton = get_viewport().get_mouse_position()
	queue_redraw()


## Sale sin disparar.
func cancelar() -> void:
	activa = false
	_boton = MOUSE_BUTTON_NONE
	zonas.clear()
	queue_redraw()


## Olvida también la última salva (al reiniciar el escenario).
func reiniciar() -> void:
	cancelar()
	ultima_salva.clear()


## Lanza una bengala a cada zona puesta.
func disparar() -> void:
	var lista := zonas.duplicate()
	cancelar()
	_msec_disparo = Time.get_ticks_msec()
	if escena.lanzar_bengalas(lista) > 0:
		ultima_salva = lista


## Trata el ratón y Esc mientras se apunta. Devuelve true si el evento ya está
## atendido. Lo que se pulsó antes de apuntar lo termina la escena.
func entrada(e: InputEvent) -> bool:
	if e is InputEventMouseMotion:
		_raton = e.position
		return false
	if not activa:
		return e is InputEventMouseButton and e.pressed and e.double_click \
				and e.button_index == MOUSE_BUTTON_LEFT \
				and Time.get_ticks_msec() - _msec_disparo < TRAS_DISPARAR_MS
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		cancelar()
		return true
	if not (e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]):
		return false
	if MandoCamara.ambos_botones(e):
		_boton = MOUSE_BUTTON_NONE
		return false
	if e.pressed:
		_boton = e.button_index
		_doble = e.double_click
		return true
	if e.button_index != _boton:
		return false
	_boton = MOUSE_BUTTON_NONE
	if e.button_index == MOUSE_BUTTON_LEFT:
		_raton = e.position
		_poner_zona(e.position, _doble)
	elif zonas.is_empty():
		cancelar()
	else:
		zonas.pop_back()
	return true


func _poner_zona(pos: Vector2, doble: bool) -> void:
	# El primer clic del doble ya puso una zona: si es la única, el doble clic
	# empezó sin ninguna y repite la salva anterior.
	if doble and zonas.size() <= 1 and not ultima_salva.is_empty():
		zonas = ultima_salva.slice(0, disponibles())
		disparar()
		return
	if not zonas.is_empty() and (zonas.size() >= disponibles() or _sobre_ultima(pos)):
		disparar()
		return
	var p: Variant = escena._punto_bajo_raton(pos)
	if p != null:
		zonas.append(p)


func _sobre_ultima(pos: Vector2) -> bool:
	var cam := get_viewport().get_camera_3d()
	var z: Vector3 = zonas.back()
	return cam != null and not cam.is_position_behind(z) and cam.unproject_position(z).distance_to(pos) <= RADIO_CLIC


func _process(delta: float) -> void:
	if not activa:
		return
	_t += delta
	# Al cambiar la selección o hundirse una nave puede haber menos bengalas.
	var hay := disponibles()
	if hay == 0:
		cancelar()
		return
	if zonas.size() > hay:
		zonas.resize(hay)
	queue_redraw()


func _draw() -> void:
	if not activa:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var hay := disponibles()
	var alcance: float = escena.alcance_bengala() if escena.vision.perfil.mostrar_alcance_bengala else 0.0
	for i in zonas.size():
		if cam.is_position_behind(zonas[i]):
			continue
		var s := cam.unproject_position(zonas[i])
		draw_arc(s, 9.0, 0.0, TAU, 24, COLOR, 2.0, true)
		draw_circle(s, 2.5, COLOR)
		_rayado(cam, zonas[i], alcance, 0.9)
	if zonas.size() < hay:
		var p: Variant = escena._punto_bajo_raton(_raton)
		if p != null:
			_rayado(cam, p, alcance, 0.55)
	# Un círculo por bengala: llenos los que quedan, huecos los ya puestos.
	for i in hay:
		var c := _raton + Vector2(24.0 + (i % POR_FILA) * 14.0, 24.0 + (i / POR_FILA) * 14.0)
		if i < hay - zonas.size():
			draw_circle(c, 5.0, COLOR)
		else:
			draw_arc(c, 4.5, 0.0, TAU, 16, Color(COLOR, 0.45), 1.5, true)


## Círculo de rayas sobre el plano de las naves, girando despacio. Las rayas se
## calculan una vez, en un círculo de radio 1; aquí solo se proyectan sus dos ejes
## y se dibuja deformado. Proyectar y dibujar raya a raya costaba 11 ms por
## fotograma con 20 zonas.
func _rayado(cam: Camera3D, centro: Vector3, radio: float, alfa: float) -> void:
	if radio <= 0.0:
		return
	var a := _t / VUELTA_S * TAU
	var x := Vector3(cos(a), 0.0, sin(a)) * radio
	var z := Vector3(-sin(a), 0.0, cos(a)) * radio
	for p: Vector3 in [centro + x, centro - x, centro + z, centro - z]:
		if cam.is_position_behind(p):
			return
	var x1 := cam.unproject_position(centro + x)
	var x2 := cam.unproject_position(centro - x)
	var z1 := cam.unproject_position(centro + z)
	var z2 := cam.unproject_position(centro - z)
	var eje := (x1 - x2) * 0.5
	var otro := (z1 - z2) * 0.5
	var grande := maxf(eje.length(), otro.length())
	if grande < 1.0 or absf(eje.cross(otro)) < 1.0:
		return
	draw_set_transform_matrix(Transform2D(eje, otro, (x1 + x2 + z1 + z2) * 0.25))
	draw_multiline(_rayas_unidad(), Color(COLOR, alfa), 2.0 / grande)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Las rayas de un círculo de radio 1, dos tramos cada una (parejas de puntos).
static func _rayas_unidad() -> PackedVector2Array:
	if _rayas.is_empty():
		var paso := TAU / RAYAS
		for i in RAYAS:
			for k in 2:
				_rayas.append(Vector2.from_angle((i + k * 0.275) * paso))
				_rayas.append(Vector2.from_angle((i + (k + 1) * 0.275) * paso))
	return _rayas
