## Mide lo que cuestan muchas explosiones a la vez, con y sin focos de luz.
## Monta la prueba de ataque al Arca (Abisal, flota de 20) y lanza ráfagas
## iguales alternando focos sí / no. Escribe los tiempos por fotograma en consola.
##
## godot --path . res://herramientas/medir_focos.tscn -- --sin-circulos [--variante=nombre]
extends Node

const PASADAS := 3
const SEGUNDOS := 2.0
## [nombre, torpedos, impactos, aliento, batalla]
const CASOS := [
	["tranquilo", 0, 0, false, false],
	["20 a la vez", 10, 10, false, false],
	["40 a la vez", 20, 20, false, false],
	["40 + Aliento", 20, 20, true, false],
	["flota disparando + 40 + Aliento", 20, 20, true, true],
]
const FUEGO := Color(1.0, 0.45, 0.2)

var _e: Node
var _res := {}


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	get_window().borderless = true
	get_window().size = Vector2i(1920, 1080)
	get_window().position = Vector2i.ZERO
	ArmamentoNave.naves_hundibles = false  # que no se vacíe la escena a media medida
	_e = load("res://escenas/prueba_ataque_arca.tscn").instantiate()
	add_child(_e)
	await _espera(1.0)
	_e.crear_flota(20)
	_e.disparo_automatico = false
	_e._vista(_e.POS_ARCA, 520.0, -40.0)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	await _espera(3.0)
	# Calentar: la primera ráfaga compila shaders y carga efectos. Se mide aparte.
	for c in 2:
		var r := await _medir(CASOS[3], c)
		if c == 0:
			print("Primera ráfaga de la sesión: peor fotograma %.1f ms" % r[0].max())
	for caso in CASOS:
		_e.fuego_libre(caso[4])
		await _espera(4.0 if caso[4] else 1.0)
		for p in PASADAS:
			# Se alterna el orden para que el calentamiento del equipo no favorezca a nadie.
			for focos: bool in ([true, false] if p % 2 == 0 else [false, true]):
				FocoLuz.activo = focos
				var r := await _medir(caso, 100 + p)
				var clave := "%s|%s" % [caso[0], "con" if focos else "sin"]
				if not _res.has(clave):
					_res[clave] = [[], [], 0]
				_res[clave][0].append_array(r[0])
				_res[clave][1].append_array(r[1])
				_res[clave][2] = maxi(_res[clave][2], r[2])
	print("Ventana %s · %s" % [get_window().size, RenderingServer.get_video_adapter_name()])
	print("caso | focos | media ms | p95 ms | peor ms | FPS media | FPS p95 | GPU media | GPU p95 | luces máx | fotogramas")
	for clave: String in _res:
		var t: Array = _res[clave][0]
		var g: Array = _res[clave][1]
		print("MEDIDA %s | %.2f | %.2f | %.2f | %.0f | %.0f | %.2f | %.2f | %d | %d" % [clave.replace("|", " | "), _media(t), _p95(t), t.max(), 1000.0 / _media(t), 1000.0 / _p95(t), _media(g), _p95(g), _res[clave][2], t.size()])
	get_tree().quit()


func _espera(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Lanza el caso y devuelve [ms por fotograma, ms de GPU, luces a la vez].
func _medir(caso: Array, semilla: int) -> Array:
	var azar := RandomNumberGenerator.new()
	azar.seed = semilla
	var centro: Vector3 = _e.POS_ARCA
	var vp := get_viewport().get_viewport_rid()
	var ms := []
	var gpu := []
	var luces := 0
	await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	var antes := t0
	for i in int(caso[1]) + int(caso[2]):
		var p := centro + Vector3(azar.randf_range(-130, 130), azar.randf_range(-15, 45), azar.randf_range(-130, 130))
		if i < int(caso[1]):
			EfectosArmas.explosion(_e, p, 20.0, FUEGO, 120.0, 2.5)
		else:
			EfectosArmas.impacto(_e, p, 8.0, FUEGO, 60.0, 0.9)
	if caso[3]:
		EfectosArmas.explosion(_e, centro, 80.0, FUEGO, 260.0, 5.0)
	while antes - t0 < SEGUNDOS * 1000000.0:
		await get_tree().process_frame
		var ahora := Time.get_ticks_usec()
		ms.append((ahora - antes) / 1000.0)
		antes = ahora
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		if ms.size() % 20 == 1:
			luces = maxi(luces, _e.find_children("*", "OmniLight3D", true, false).filter(func(l): return l.is_visible_in_tree() and l.light_energy > 0.01).size())
			antes = Time.get_ticks_usec()  # contar luces no cuenta
	# Que se apague todo antes de la siguiente.
	if int(caso[1]) > 0:
		await _espera(17.0 if caso[3] else 10.0)
	return [ms, gpu, luces]


func _media(a: Array) -> float:
	return a.reduce(func(x, y): return x + y, 0.0) / maxf(a.size(), 1.0)


func _p95(a: Array) -> float:
	var b := a.duplicate()
	b.sort()
	return b[int((b.size() - 1) * 0.95)]
