## Capturas del astillero para revisar la interfaz sin tocar el ratón:
##   godot --script res://herramientas/capturas_astillero.gd -- [carpeta]
## Guarda PNG de cada nave de cada facción, con y sin la ficha de opciones abierta.
extends SceneTree

var _carpeta := "user://capturas_astillero"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_carpeta = args[0]
	DirAccess.make_dir_recursive_absolute(_carpeta)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	root.size = Vector2i(1920, 1080)
	# Siempre la flota de fábrica, no la que haya guardado el jugador.
	FlotaJugador.ruta = "user://capturas_flota.json"
	var escena: Node = load("res://escenas/astillero.tscn").instantiate()
	root.add_child(escena)
	_recorrer(escena)


## Espera por tiempo, no por fotogramas: a 144 fps 30 fotogramas no bastan
## para que terminen de aparecer los recuadros y la ficha.
func _esperar(segundos: float) -> void:
	await create_timer(segundos).timeout


func _foto(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var ruta := _carpeta.path_join(nombre + ".png")
	img.save_png(ruta)
	print("Captura: ", ruta)


func _recorrer(e: Node) -> void:
	await _esperar(1.5)
	# La Forja al final: la última captura es de su Martillo.
	for faccion: StringName in [&"hadal", &"forja"]:
		e._elegir_faccion(faccion)
		for i in e._flota.size():
			e._mostrar_nave(i)
			await _esperar(1.2)
			var nombre: String = "%s_%d_%s" % [faccion, i, e._diseno().casco.nombre.to_lower()]
			await _foto(nombre)
			e._fijar_tecnologia(2)
			for h in e._huecos:
				if h.tipo == Tipos.Hueco.TORRETA:
					e._abrir_ficha(h)
					break
			await _esperar(1.0)
			await _foto(nombre + "_ficha_torreta")
			e._cerrar_ficha()
			e._fijar_tecnologia(1)
	# Ficha de defensa con tecnología III en el Martillo.
	e._mostrar_nave(1)
	e._fijar_tecnologia(3)
	for h in e._huecos:
		if h.tipo == Tipos.Hueco.UTIL_TRASERA:
			e._abrir_ficha(h)
			break
	await _esperar(1.0)
	await _foto("9_martillo_ficha_trasera_tec3")
	quit()
