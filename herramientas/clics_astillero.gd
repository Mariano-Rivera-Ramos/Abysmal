## Usa el astillero como un jugador, con un ratón y un teclado simulados y clics al
## azar, para cazar cierres del juego. Escribe cada acción en un registro antes de
## hacerla: si el juego se cierra, la última línea dice qué lo cerró.
##   godot --script res://herramientas/clics_astillero.gd -- [semilla] [segundos] [flota.json]
## El registro sale en user://clics_astillero_<semilla>.log. No toca la flota del
## jugador: usa una propia, o una copia de la que se le pase.
extends SceneTree

const FLOTA := "user://clics_flota.json"
const ASTILLERO := "res://escenas/astillero.tscn"

var _azar := RandomNumberGenerator.new()
var _registro: FileAccess
var _raton := Vector2.ZERO
var _pasos := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_azar.seed = int(args[0]) if args.size() > 0 else 1
	var segundos := float(args[1]) if args.size() > 1 else 60.0
	if args.size() > 2:
		DirAccess.copy_absolute(args[2], ProjectSettings.globalize_path(FLOTA))
	elif FileAccess.file_exists(FLOTA):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FLOTA))
	_registro = FileAccess.open("user://clics_astillero_%s.log" % (args[0] if args.size() > 0 else "1"), FileAccess.WRITE)
	# Antes de abrir el astillero: fijar la ruta vacía la flota que haya en memoria.
	load("res://nucleo/naves/flota_jugador.gd").set("ruta", FLOTA)
	_recorrer(segundos)


func _apuntar(texto: String) -> void:
	_pasos += 1
	_registro.store_line("%d  %.2f s  %s" % [_pasos, Time.get_ticks_msec() / 1000.0, texto])
	_registro.flush()


func _fotogramas(n: int) -> void:
	for i in n:
		await process_frame


func _mover(a: Vector2, boton := 0) -> void:
	var m := InputEventMouseMotion.new()
	m.position = a
	m.global_position = a
	m.relative = a - _raton
	m.button_mask = boton
	_raton = a
	root.push_input(m, true)


func _boton(indice: MouseButton, pulsado: bool) -> void:
	var b := InputEventMouseButton.new()
	b.position = _raton
	b.global_position = _raton
	b.button_index = indice
	b.pressed = pulsado
	b.button_mask = MOUSE_BUTTON_MASK_LEFT if pulsado and indice == MOUSE_BUTTON_LEFT else 0
	root.push_input(b, true)


func _clic(c: Control) -> void:
	# Pasa por el camino, como un ratón de verdad: enciende los recuadros que cruza.
	var desde := _raton
	var r := c.get_global_rect()
	var hasta := r.position + r.size * Vector2(_azar.randf_range(0.1, 0.9), _azar.randf_range(0.2, 0.8))
	for i in 4:
		_mover(desde.lerp(hasta, (i + 1) / 4.0))
		await process_frame
	_boton(MOUSE_BUTTON_LEFT, true)
	await _fotogramas(_azar.randi_range(0, 4))
	_boton(MOUSE_BUTTON_LEFT, false)


func _tecla(k: Key) -> void:
	for pulsada: bool in [true, false]:
		var t := InputEventKey.new()
		t.keycode = k
		t.physical_keycode = k
		t.pressed = pulsada
		root.push_input(t, true)
		await process_frame


func _recorrer(segundos: float) -> void:
	_apuntar("abrir el astillero")
	change_scene_to_file(ASTILLERO)
	await create_timer(1.0).timeout
	while Time.get_ticks_msec() / 1000.0 < segundos:
		var e := current_scene
		if e == null or e.get(&"_ficha") == null:
			_apuntar("volver a entrar en el astillero")
			change_scene_to_file(ASTILLERO)
			await create_timer(_azar.randf_range(0.1, 1.0)).timeout
			continue
		await _un_paso(e)
		# Unas veces deprisa, sin dejar acabar las animaciones, y otras despacio.
		await _fotogramas(_azar.randi_range(0, 6) if _azar.randf() < 0.6 else _azar.randi_range(20, 60))
	_apuntar("fin sin cierres")
	print("Clics en el astillero: %d acciones sin cierres" % _pasos)
	quit()


func _un_paso(e: Node) -> void:
	var opciones: Array = []
	if e._ficha.visible:
		opciones = e._ficha.lista.get_children().filter(func(c: Node) -> bool: return c is Button and not c.disabled and not c.is_queued_for_deletion())
	var suerte := _azar.randf()
	if not opciones.is_empty() and suerte < 0.55:
		var o: Button = opciones[_azar.randi() % opciones.size()]
		_apuntar("%s · %s: elegir la opción %d de %d" % [e._diseno().nombre, e._ficha.hueco.titulo if e._ficha.hueco else "-", o.get_index(), e._ficha.lista.get_child_count()])
		await _clic(o)
	elif suerte < 0.8:
		var h = e._huecos[_azar.randi() % e._huecos.size()]
		_apuntar("%s · abrir %s" % [e._diseno().nombre, h.titulo])
		await _clic(e._recuadros[h].boton)
	elif suerte < 0.86:
		var n := _azar.randi_range(1, 3)
		_apuntar("tecnología %d" % n)
		await _tecla(KEY_0 + n as Key)
	elif suerte < 0.91:
		var i: int = _azar.randi() % e._flota.size()
		_apuntar("nave %d" % i)
		await _clic(e.botones_nave[i])
	elif suerte < 0.92:
		var id: StringName = e.botones_faccion.keys()[_azar.randi() % e.botones_faccion.size()]
		_apuntar("facción %s" % id)
		await _clic(e.botones_faccion[id])
	elif suerte < 0.93:
		_apuntar("Tab")
		await _tecla(KEY_TAB)
	elif suerte < 0.95:
		_apuntar("De fábrica")
		e._de_fabrica()
	elif suerte < 0.98:
		_apuntar("girar la cámara y rueda")
		_mover(root.get_visible_rect().get_center())
		_boton(MOUSE_BUTTON_LEFT, true)
		for i in 5:
			_mover(_raton + Vector2(_azar.randf_range(-30, 30), _azar.randf_range(-20, 20)), MOUSE_BUTTON_MASK_LEFT)
			await process_frame
		_boton(MOUSE_BUTTON_LEFT, false)
		_boton(MOUSE_BUTTON_WHEEL_UP if _azar.randf() < 0.5 else MOUSE_BUTTON_WHEEL_DOWN, true)
	else:
		_apuntar("Esc")
		await _tecla(KEY_ESCAPE)
