## Medida corta de una batalla con la flota de 20, para comparar dos versiones
## del juego. La lanza varias veces herramientas/probador/medir.ps1 (agente
## vigilante); para saber en qué se va el tiempo están medir_procesador y
## medir_iluminacion.
##
## godot --path . res://herramientas/medir_batalla.tscn [-- --segundos=8]
##
## Una línea por escenario, en ms:
## MEDIDA;escenario;media;p95;GPU;CPU de dibujo;pico de scripts;llamadas de dibujo;nodos;fotogramas
extends "res://herramientas/medidor_batalla.gd"

## [nombre, flota disparando, explosiones por segundo]
const ESCENARIOS := [
	["tranquilo", false, 0.0],
	["batalla", true, 0.0],
	["batalla y 20 explosiones/s", true, 20.0],
]

var _segundos := 8.0


func _ready() -> void:
	seed(11)
	_azar.seed = 11
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--segundos="):
			_segundos = float(a.get_slice("=", 1))
	_preparar_ventana()
	await _montar_batalla()
	_e._solo_luz_natural = true
	_e._aplicar_luz_natural()
	_e._vista(_e.POS_ARCA, 520.0, -40.0)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	print("GPU %s · ventana %s" % [RenderingServer.get_video_adapter_name(), get_window().size])
	# Calentar: los primeros disparos y estallidos compilan shaders.
	_poner(ESCENARIOS[2])
	await _espera(5.0)
	_poner(ESCENARIOS[0])
	await _espera(8.0)
	for esc: Array in ESCENARIOS:
		_poner(esc)
		await _espera(4.0)
		await _medir(esc[0])
	print("FIN")
	get_tree().quit()


func _process(delta: float) -> void:
	_lanzar_explosiones(delta)


func _poner(esc: Array) -> void:
	_e.fuego_libre(esc[1])
	_e.arca_dispara(esc[1])
	_explosiones_s = esc[2]


func _medir(nombre: String) -> void:
	var vp := get_viewport().get_viewport_rid()
	var ms := []
	var sumas := [0.0, 0.0, 0.0, 0.0, 0.0]
	await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	var antes := t0
	while antes - t0 < _segundos * 1000000.0:
		await get_tree().process_frame
		var ahora := Time.get_ticks_usec()
		ms.append((ahora - antes) / 1000.0)
		antes = ahora
		sumas[0] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		sumas[1] += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		sumas[2] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		sumas[3] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		sumas[4] += Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var n := float(ms.size())
	print("MEDIDA;%s;%.3f;%.3f;%.3f;%.3f;%.3f;%.0f;%.0f;%d" % [nombre, (antes - t0) / 1000.0 / n, _p95(ms),
		sumas[0] / n, sumas[1] / n, sumas[2] / n, sumas[3] / n, sumas[4] / n, ms.size()])
