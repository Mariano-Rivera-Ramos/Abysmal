## Cuánto cuesta dibujar cada nave de Hadal frente a su equivalente de la Forja.
## Llena el mismo sitio de la batalla con copias quietas de un solo modelo, con sus
## gemas encendidas, y las mide por turnos. Una línea MEDIDA por caso y vuelta (como
## medir_batalla) y un RESUMEN con la mediana.
##
## godot --path . res://herramientas/medir_modelos.tscn [-- --segundos=5 --fotos=<carpeta>]
extends "res://herramientas/medir_batalla.gd"

const FORJA := preload("res://datos/afinaciones/carmesi_fuego.tres")
const HADAL := preload("res://datos/afinaciones/indigo_hadal.tres")
const ENCENDIDA := preload("res://datos/estados_gema/funcionando.tres")
## [nombre, modelo, afinación, copias, separación en metros].
const CASOS := [
	["sin naves", "", null, 0, 0.0],
	["8 Crisol", "res://modelos/forja/crisol_horno.glb", FORJA, 8, 190.0],
	["8 Tenebrario", "res://modelos/hadal/tenebrario.glb", HADAL, 8, 190.0],
	["24 Martillo", "res://modelos/forja/martillo_ariete.glb", FORJA, 24, 75.0],
	["24 Sepulcro", "res://modelos/hadal/sepulcro.glb", HADAL, 24, 75.0],
	["40 Ascua", "res://modelos/forja/ascua_tubos.glb", FORJA, 40, 30.0],
	["40 Vigilia", "res://modelos/hadal/vigilia.glb", HADAL, 40, 30.0],
]

var _copias: Array[Node3D] = []


func _ready() -> void:
	_segundos = 5.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--segundos="):
			_segundos = float(a.get_slice("=", 1))
		elif a.begins_with("--fotos="):
			_fotos = a.get_slice("=", 1)
			DirAccess.make_dir_recursive_absolute(_fotos)
	_preparar_ventana()
	await _montar_batalla()
	_poner(ESCENARIOS[0])
	_e._solo_luz_natural = true
	_e._aplicar_luz_natural()
	_e._vista(_e.POS_ARCA, 620.0, -40.0)
	_e.arca.nave.hide()
	for m: MotorNave in _e.motores:
		m.nave.hide()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	print("GPU %s · ventana %s" % [RenderingServer.get_video_adapter_name(), get_window().size])
	for caso: Array in CASOS:  # calentar
		_colocar(caso)
		await _espera(1.5)
	var medias := {}
	for v in VUELTAS:
		var orden := CASOS.duplicate()
		if v % 2 == 1:
			orden.reverse()
		for caso: Array in orden:
			_colocar(caso)
			await _espera(1.5)
			medias.get_or_add(caso[0], []).append(await _medir(caso[0]))
			if v == 0 and _fotos != "":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(_fotos.path_join(caso[0].replace(" ", "_") + ".png"))
	for caso: Array in CASOS:
		var ms := _percentil(medias[caso[0]], 0.5)
		print("RESUMEN;%s;%.2f ms;%.0f FPS;vueltas %s" % [caso[0], ms, 1000.0 / ms, medias[caso[0]]])
	print("FIN")
	get_tree().quit()


## Cambia las naves de la escena por las del caso, en filas alrededor del sitio del Arca.
func _colocar(caso: Array) -> void:
	for n in _copias:
		n.queue_free()
	_copias.clear()
	for i in caso[3]:
		var n: Node3D = (load(caso[1]) as PackedScene).instantiate()
		_e.add_child(n)
		var columnas := ceili(sqrt(caso[3]))
		n.global_position = _e.POS_ARCA + Vector3(i % columnas - (columnas - 1) * 0.5, 0.0, i / columnas - (columnas - 1) * 0.5) * Vector3(caso[4] * 0.6, 1.0, caso[4])
		AplicadorGemas.aplicar_a_todas(n, caso[2], ENCENDIDA)
		_copias.append(n)
