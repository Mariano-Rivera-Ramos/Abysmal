## Medida corta de una batalla con la flota de 20, para comparar dos versiones
## del juego. La lanza varias veces herramientas/probador/medir.ps1 (agente
## vigilante); para saber en qué se va el tiempo están medir_procesador y
## medir_iluminacion.
##
## godot --path . res://herramientas/medir_batalla.tscn [-- --segundos=8] [--faccion=hadal]
## --escenarios=tranquilo,batalla mide solo esos (claves de ESCENARIOS).
##
## Con --bengalas mide otra cosa: la misma batalla sin bengalas, apuntando 20 y con
## 5, 10 y 20 encendidas a la vez, en tres vueltas, y resume cada caso con la mediana.
## --bengalas=maximo las junta con el escenario más cargado (explosiones y
## antiproximidad); --bengalas=grupo cambia el Arca enemiga por una nave de línea y dos ligeras.
## Con --flak, las naves de la Forja con su láser y con flak de Hadal en las mismas torretas
## (mismos cañones y cadencia): la diferencia es lo que cuestan sus explosiones. Solo con la Forja.
## --fotos=<carpeta> guarda una foto de cada caso, fuera del tiempo medido.
##
## Una línea por escenario, en ms:
## MEDIDA;escenario;media;p95;GPU;CPU de dibujo;pico de scripts;llamadas de dibujo;nodos;fotogramas
extends "res://herramientas/medidor_batalla.gd"

## [nombre, flota disparando, explosiones por segundo, torpedos por segundo contra
## el Arca, clave para --escenarios]. Los torpedos la rodean para que tire toda su antiproximidad.
const ESCENARIOS := [
	["tranquilo", false, 0.0, 0.0, "tranquilo"],
	["batalla", true, 0.0, 0.0, "batalla"],
	["batalla y 20 explosiones/s", true, 20.0, 0.0, "explosiones"],
	["lo mismo con antiproximidad", true, 20.0, 4.0, "antiproximidad"],
]

## [nombre, flota disparando, bengalas encendidas, zonas apuntadas, ¿explosiones
## y torpedos del último ESCENARIO?].
const CON_BENGALAS := {
	"": [
		["tranquilo, sin bengalas", false, 0, 0, false],
		["tranquilo, apuntando 20", false, 0, 20, false],
		["tranquilo, 5 bengalas", false, 5, 0, false],
		["tranquilo, 10 bengalas", false, 10, 0, false],
		["tranquilo, 20 bengalas", false, 20, 0, false],
		["batalla, sin bengalas", true, 0, 0, false],
		["batalla, 5 bengalas", true, 5, 0, false],
		["batalla, 10 bengalas", true, 10, 0, false],
		["batalla, 20 bengalas", true, 20, 0, false],
	],
	"maximo": [
		["batalla, sin bengalas", true, 0, 0, false],
		["al máximo, sin bengalas", true, 0, 0, true],
		["al máximo, 5 bengalas", true, 5, 0, true],
		["al máximo, 10 bengalas", true, 10, 0, true],
		["al máximo, 20 bengalas", true, 20, 0, true],
	],
	"grupo": [
		["tranquilo, sin bengalas", false, 0, 0, false],
		["batalla, sin bengalas", true, 0, 0, false],
		["batalla, 10 bengalas", true, 10, 0, false],
		["batalla, 20 bengalas", true, 20, 0, false],
		["al máximo, sin bengalas", true, 0, 0, true],
		["al máximo, 10 bengalas", true, 10, 0, true],
		["al máximo, 20 bengalas", true, 20, 0, true],
	],
}
const VUELTAS := 3
## Flak del mismo tamaño que cada torreta de la Forja (ArmaDef.tamano).
const FLAK := {
	1: preload("res://datos/armas/hadal/flak_mediano.tres"),
	2: preload("res://datos/armas/hadal/flak_doble.tres"),
	3: preload("res://datos/armas/hadal/flak_doble_pesado.tres"),
}
const INDIGO := preload("res://datos/afinaciones/indigo_hadal.tres")

var _segundos := 8.0
var _fogonazos := 0
## Enemigas además de `_e.arca` (con --bengalas=grupo, las dos ligeras).
var _otras: Array[ArmamentoNave] = []
var _fotos := ""


func _ready() -> void:
	seed(11)
	_azar.seed = 11
	var pedidos := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--escenarios="):
			pedidos = a.get_slice("=", 1).split(",", false)
		if a.begins_with("--segundos="):
			_segundos = float(a.get_slice("=", 1))
		if a.begins_with("--fotos="):
			_fotos = a.get_slice("=", 1)
			DirAccess.make_dir_recursive_absolute(_fotos)
	# null = la medida de siempre; si no, qué tabla de CON_BENGALAS.
	var bengalas: Variant = null
	for a in OS.get_cmdline_user_args():
		if a == "--bengalas" or a.begins_with("--bengalas="):
			bengalas = a.trim_prefix("--bengalas").trim_prefix("=")
	var escenarios := ESCENARIOS.filter(func(e: Array) -> bool: return pedidos.is_empty() or e[4] in pedidos)
	_preparar_ventana()
	await _montar_batalla()
	if bengalas == "grupo":
		await _cambiar_arca_por_grupo()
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
	if bengalas != null:
		await _medir_bengalas(CON_BENGALAS[bengalas])
		print("FIN")
		get_tree().quit()
		return
	if "--flak" in OS.get_cmdline_user_args():
		if _torreta.dano_en_borde > 0.0:
			push_error("--flak compara con el láser de la Forja: quita --faccion")
			get_tree().quit(1)
			return
		await _medir_flak()
		print("FIN")
		get_tree().quit()
		return
	for esc: Array in escenarios:
		_poner(esc)
		# Contar solo antes de medir, para no cargar los fotogramas medidos.
		_fogonazos = 0
		get_tree().node_added.connect(_contar_fogonazo)
		await _espera(4.0)
		get_tree().node_added.disconnect(_contar_fogonazo)
		print("Antiproximidad en «%s»: %.1f fogonazos/s" % [esc[0], _fogonazos / 4.0])
		await _medir(esc[0])
	_contar_disparos()
	print("FIN")
	get_tree().quit()


func _process(delta: float) -> void:
	_lanzar_explosiones(delta)
	_lanzar_torpedos(delta)


## El fogonazo de la antiproximidad es el único de menos de 3 m con esa luz.
func _contar_fogonazo(n: Node) -> void:
	var d := n as Destello
	if d and d.tamano < 3.0 and is_equal_approx(d.alcance_luz, 24.0):
		_fogonazos += 1


func _poner(esc: Array) -> void:
	_e.ordenes.fuego_libre(esc[1])
	_e.arca_dispara(esc[1])
	for i in _otras.size():
		_otras[i].objetivo = _e.motores[i + 1].nave
		_otras[i].fuego_libre = esc[1]
	_explosiones_s = esc[2]
	_torpedos_s = esc[3]


## Quita el Arca enemiga y pone en su sitio una nave de línea con dos ligeras delante,
## quietos como ella. La flota se reparte entre los tres.
func _cambiar_arca_por_grupo() -> void:
	var viejo: Node3D = _e.arca.nave
	var hacia: Vector3 = _e.centro_flota() - _e.POS_ARCA
	hacia.y = 0.0
	hacia = hacia.normalized()
	var lado := hacia.cross(Vector3.UP)
	var grupo: Array[ArmamentoNave] = []
	for d: Array in [[_e.naves[1], Vector3.ZERO], [_e.naves[2], hacia * 60.0 + lado * 110.0], [_e.naves[2], hacia * 60.0 - lado * 110.0]]:
		var n: Node3D = d[0].casco.modelo.instantiate()
		_e.add_child(n)
		n.global_position = _e.POS_ARCA + d[1]
		n.look_at(n.global_position + hacia, Vector3.UP)
		var arm := ArmamentoNave.montar(n, d[0], 1, _e.ZAFIRO)
		arm.giro_grados_s = 0.0
		grupo.append(arm)
	_e.arca = grupo[0]
	_otras = grupo.slice(1)
	for i in _e.motores.size():
		ArmamentoNave.de(_e.motores[i].nave).objetivo = grupo[i % 3].nave
	viejo.queue_free()
	await _espera(0.5)


## Cada salva se mide mientras arden todas (12 s) con sus brasas cayendo. La
## segunda vuelta va al revés, para que el calentamiento no favorezca a ningún caso.
func _medir_bengalas(casos: Array) -> void:
	_e.vision.perfil.mostrar_alcance_bengala = true  # en Línea no se dibuja
	_e.seleccion = _e.motores.duplicate()
	_encender_bengalas(20)  # calentar
	await _espera(4.0)
	_quitar_bengalas()
	var medias := {}
	for v in VUELTAS:
		var orden := casos.duplicate()
		if v % 2 == 1:
			orden.reverse()
		for caso: Array in orden:
			var maximo: Array = ESCENARIOS[-1]
			_poner([caso[0], caso[1], maximo[2] if caso[4] else 0.0, maximo[3] if caso[4] else 0.0])
			await _espera(3.0)
			_encender_bengalas(caso[2])
			if caso[3] > 0:
				_e.bengalas.alternar()
				for i in caso[3]:
					_e.bengalas.zonas.append(_sitio_bengala(i))
			await _espera(1.0)
			var ms := await _medir(caso[0])
			medias.get_or_add(caso[0], []).append(ms)
			if v == 0 and _fotos != "":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(_fotos.path_join(caso[0].replace(", ", "_").replace(" ", "_") + ".png"))
			_e.bengalas.cancelar()
			_quitar_bengalas()
	for caso: Array in casos:
		_resumir(caso[0], medias[caso[0]])
	_contar_disparos()


## Para comprobar que los dos bandos han peleado de verdad.
func _contar_disparos() -> void:
	var flota := 0
	for m in _e.motores:
		flota += ArmamentoNave.de(m.nave).disparos_hechos
	var enemigas: Array = [_e.arca.disparos_hechos] + _otras.map(func(a): return a.disparos_hechos)
	print("Disparos: flota %d, enemigas %s" % [flota, enemigas])


## La batalla con láser y con flak, por turnos. Al máximo, con las explosiones y
## torpedos del último ESCENARIO.
func _medir_flak() -> void:
	var torretas: Array[TorretaNave] = []
	for m in _e.motores:
		torretas.append_array(ArmamentoNave.de(m.nave).torretas)
	var laser := torretas.map(func(t): return t.arma)
	var flak := laser.map(func(a: ArmaDef) -> ArmaDef:
		var f: ArmaDef = FLAK[a.tamano].duplicate()
		f.canones = a.canones
		f.cadencia = a.cadencia
		return f)
	var fuego: Afinacion = ArmamentoNave.de(_e.motores[0].nave).afinacion
	var medias := {}
	for v in VUELTAS:
		for maximo in [false, true]:
			for con_flak in ([false, true] if v % 2 == 0 else [true, false]):
				for i in torretas.size():
					torretas[i].arma = flak[i] if con_flak else laser[i]
				for m in _e.motores:
					ArmamentoNave.de(m.nave).afinacion = INDIGO if con_flak else fuego
				_poner(ESCENARIOS[-1] if maximo else ESCENARIOS[1])
				await _espera(5.0)
				var nombre := "%s con %s" % ["al máximo" if maximo else "batalla", "flak" if con_flak else "láser"]
				medias.get_or_add(nombre, []).append(await _medir(nombre))
				if v == 0 and _fotos != "":
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png(_fotos.path_join(nombre.replace(" ", "_") + ".png"))
	for nombre: String in medias:
		_resumir(nombre, medias[nombre])


func _resumir(nombre: String, vueltas: Array) -> void:
	var ms := _percentil(vueltas, 0.5)
	print("RESUMEN;%s;%.2f ms;%.0f FPS;vueltas %s" % [nombre, ms, 1000.0 / ms, vueltas])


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
