## Medida corta de una batalla con la flota de 20, para comparar dos versiones
## del juego. La lanza varias veces herramientas/probador/medir.ps1 (agente
## vigilante); para saber en qué se va el tiempo están medir_procesador y
## medir_iluminacion.
##
## godot --path . res://herramientas/medir_batalla.tscn [-- --segundos=8]
##
## Con --bengalas mide otra cosa: la misma batalla sin bengalas, apuntando 20 y con
## 5, 10 y 20 encendidas a la vez, en tres vueltas, y resume cada caso con la mediana.
##
## Una línea por escenario, en ms:
## MEDIDA;escenario;media;p95;GPU;CPU de dibujo;pico de scripts;llamadas de dibujo;nodos;fotogramas
extends "res://herramientas/medidor_batalla.gd"

## [nombre, flota disparando, explosiones por segundo, torpedos por segundo contra
## el Arca]. Los torpedos la rodean para que tire toda su antiproximidad.
const ESCENARIOS := [
	["tranquilo", false, 0.0, 0.0],
	["batalla", true, 0.0, 0.0],
	["batalla y 20 explosiones/s", true, 20.0, 0.0],
	["lo mismo con antiproximidad", true, 20.0, 4.0],
]

## [nombre, flota disparando, bengalas encendidas, zonas apuntadas].
const CON_BENGALAS := [
	["tranquilo, sin bengalas", false, 0, 0],
	["tranquilo, apuntando 20", false, 0, 20],
	["tranquilo, 5 bengalas", false, 5, 0],
	["tranquilo, 10 bengalas", false, 10, 0],
	["tranquilo, 20 bengalas", false, 20, 0],
	["batalla, sin bengalas", true, 0, 0],
	["batalla, 5 bengalas", true, 5, 0],
	["batalla, 10 bengalas", true, 10, 0],
	["batalla, 20 bengalas", true, 20, 0],
]
const VUELTAS := 3

const TUBO := preload("res://datos/armas/forja/tubo_torpedos.tres")
## Dentro de los 150 m que cubre la antiproximidad.
const DISTANCIA_TORPEDOS := 170.0

var _segundos := 8.0
var _torpedos_s := 0.0
var _t_torpedo := 0.0
var _lanzados := 0
var _fogonazos := 0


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
	_poner(ESCENARIOS[-1])
	await _espera(5.0)
	_poner(ESCENARIOS[0])
	await _espera(8.0)
	if "--bengalas" in OS.get_cmdline_user_args():
		await _medir_bengalas()
		print("FIN")
		get_tree().quit()
		return
	for esc: Array in ESCENARIOS:
		_poner(esc)
		# Contar solo antes de medir, para no cargar los fotogramas medidos.
		_fogonazos = 0
		get_tree().node_added.connect(_contar_fogonazo)
		await _espera(4.0)
		get_tree().node_added.disconnect(_contar_fogonazo)
		print("Antiproximidad en «%s»: %.1f fogonazos/s" % [esc[0], _fogonazos / 4.0])
		await _medir(esc[0])
	print("FIN")
	get_tree().quit()


func _process(delta: float) -> void:
	_lanzar_explosiones(delta)
	_t_torpedo += delta * _torpedos_s
	while _t_torpedo >= 1.0:
		_t_torpedo -= 1.0
		_lanzar_torpedo()


## Un torpedo de la flota hacia el Arca, cada uno desde un lado distinto.
func _lanzar_torpedo() -> void:
	_lanzados += 1
	var fuera := Vector3.RIGHT.rotated(Vector3.UP, _lanzados * 2.4)
	var t := Torpedo.new()
	t.arma = TUBO
	t.direccion = -fuera
	t.color = FUEGO
	t.bando = 0
	_e.add_child(t)
	t.global_position = ArmamentoNave.centro_global_de(_e.arca.nave) + fuera * DISTANCIA_TORPEDOS


## El fogonazo de la antiproximidad es el único de menos de 3 m con esa luz.
func _contar_fogonazo(n: Node) -> void:
	var d := n as Destello
	if d and d.tamano < 3.0 and is_equal_approx(d.alcance_luz, 24.0):
		_fogonazos += 1


func _poner(esc: Array) -> void:
	_e.fuego_libre(esc[1])
	_e.arca_dispara(esc[1])
	_explosiones_s = esc[2]
	_torpedos_s = esc[3]


## Cada salva se mide mientras arden todas (12 s) con sus brasas cayendo. La
## segunda vuelta va al revés, para que el calentamiento no favorezca a ningún caso.
func _medir_bengalas() -> void:
	_e.vision.perfil.mostrar_alcance_bengala = true  # en Abisal no se dibuja
	_e.seleccion = _e.motores.duplicate()
	_encender_bengalas(20)  # calentar
	await _espera(4.0)
	_quitar_bengalas()
	var medias := {}
	for v in VUELTAS:
		var orden := CON_BENGALAS.duplicate()
		if v % 2 == 1:
			orden.reverse()
		for caso: Array in orden:
			_poner([caso[0], caso[1], 0.0, 0.0])
			await _espera(3.0)
			_encender_bengalas(caso[2])
			if caso[3] > 0:
				_e.bengalas.alternar()
				for i in caso[3]:
					_e.bengalas.zonas.append(_sitio_bengala(i))
			await _espera(1.0)
			var ms := await _medir(caso[0])
			medias.get_or_add(caso[0], []).append(ms)
			_e.bengalas.cancelar()
			_quitar_bengalas()
	for caso: Array in CON_BENGALAS:
		var ms := _percentil(medias[caso[0]], 0.5)
		print("RESUMEN;%s;%.2f ms;%.0f FPS;vueltas %s" % [caso[0], ms, 1000.0 / ms, medias[caso[0]]])


## Repartidas por lo que ve la cámara, sin orden y siempre en los mismos sitios.
func _sitio_bengala(i: int) -> Vector3:
	return _e.POS_ARCA + Vector3((fmod(i * 0.618, 1.0) - 0.5) * 520.0, 0.0, (fmod(i * 0.755, 1.0) - 0.5) * 360.0)


## Nacen ya en su sitio, 60 m sobre las naves, y se encienden todas a la vez.
func _encender_bengalas(n: int) -> void:
	for i in n:
		var p := _sitio_bengala(i) + Vector3(0.0, 60.0, 0.0)
		Bengala.lanzar(_e, p, p, _e.BENGALA)


func _quitar_bengalas() -> void:
	for c in _e.get_children():
		if c is Bengala or c is BrasaBengala:
			c.queue_free()


## Mide un escenario y devuelve la media de cada fotograma, en ms.
func _medir(nombre: String) -> float:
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
	return (antes - t0) / 1000.0 / n
