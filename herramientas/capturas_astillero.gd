## Capturas del astillero para revisar la interfaz sin tocar el ratón:
##   godot --script res://herramientas/capturas_astillero.gd -- [carpeta]
## Guarda PNG de cada nave, con y sin la ficha de opciones abierta.
extends SceneTree

var _carpeta := "user://capturas_astillero"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_carpeta = args[0]
	DirAccess.make_dir_recursive_absolute(_carpeta)
	root.size = Vector2i(1920, 1080)
	var escena: Node = load("res://escenas/astillero.tscn").instantiate()
	root.add_child(escena)
	_recorrer(escena)


func _esperar(n: int) -> void:
	for i in n:
		await process_frame


func _foto(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var ruta := _carpeta.path_join(nombre + ".png")
	img.save_png(ruta)
	print("Captura: ", ruta)


func _recorrer(e: Node) -> void:
	await _esperar(40)
	for i in [0, 1, 3]:
		e._mostrar_nave(i)
		await _esperar(30)
		var nombre: String = e._diseno().casco.nombre.to_lower()
		await _foto("%d_%s" % [i, nombre])
		e._fijar_tecnologia(2)
		e._abrir_ficha(e._huecos[0])
		await _esperar(20)
		await _foto("%d_%s_ficha_torreta" % [i, nombre])
		e._cerrar_ficha()
		e._fijar_tecnologia(1)
	# Ficha de defensa con tecnología III en el Martillo.
	e._mostrar_nave(1)
	e._fijar_tecnologia(3)
	for h in e._huecos:
		if h.tipo == Tipos.Hueco.UTIL_TRASERA:
			e._abrir_ficha(h)
			break
	await _esperar(20)
	await _foto("9_martillo_ficha_trasera_tec3")
	quit()
