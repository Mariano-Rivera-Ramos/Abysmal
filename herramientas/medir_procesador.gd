## Reparte el tiempo de cada fotograma entre los scripts, el dibujo y el resto,
## con la flota de 20 en plena batalla (la misma prueba que medir_iluminacion).
## Para no parar nada, agrupa los nodos por script (con la prioridad de proceso)
## y pone un cronómetro entre grupo y grupo.
##
## godot --path . res://herramientas/medir_procesador.tscn [-- --segundos=8] [--sin-rafagas]
## --sin-rafagas: un emisor de partículas por estallido, como antes.
extends Node

const ESCENARIOS := [
	["tranquilo", false, 0.0],
	["batalla", true, 0.0],
	["batalla y 20 explosiones/s", true, 20.0],
]
const FUEGO := Color(1.0, 0.45, 0.2)
const NATIVOS := "(nodos sin script)"

var _e: Node
var _segundos := 8.0
var _indices := {}  # nombre de script -> índice de grupo
var _suma := {}  # [fase, grupo] -> µs
var _marca := 0
var _ticks := 0
var _fin_scripts := 0
var _antes_dibujo := 0
var _tras_dibujo := 0
var _dibujo := 0.0
var _hueco := 0.0
var _explosiones_s := 0.0
var _t_explosion := 0.0
var _azar := RandomNumberGenerator.new()


## Cronómetro: apunta lo que ha pasado desde el anterior a su grupo.
class Crono extends Node:
	var medidor: Node
	var grupo := ""  # vacío: solo pone la marca de salida

	func _process(_delta: float) -> void:
		medidor.pasa("fotograma", grupo)

	func _physics_process(_delta: float) -> void:
		medidor.pasa("física", grupo)


func _ready() -> void:
	RafagasParticulas.activo = not "--sin-rafagas" in OS.get_cmdline_user_args()
	set_process(false)
	_azar.seed = 11
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--segundos="):
			_segundos = float(a.get_slice("=", 1))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	get_window().borderless = true
	get_window().size = Vector2i(1920, 1080)
	get_window().position = Vector2i.ZERO
	_crear_crono("", -100000)
	_crear_crono(NATIVOS, 5)
	get_tree().node_added.connect(_agrupar)
	RenderingServer.frame_pre_draw.connect(_pre_dibujo)
	RenderingServer.frame_post_draw.connect(_post_dibujo)
	ArmamentoNave.naves_hundibles = false  # que no se vacíe la escena a media medida
	_e = load("res://escenas/prueba_ataque_arca.tscn").instantiate()
	add_child(_e)
	await _espera(1.0)
	_e.crear_flota(20)
	_e._solo_luz_natural = true
	_e._aplicar_luz_natural()
	_e.disparo_automatico = false
	_e._vista(_e.POS_ARCA, 520.0, -40.0)
	print("GPU %s · CPU %s · ventana %s" % [RenderingServer.get_video_adapter_name(), OS.get_processor_name(), get_window().size])
	await _espera(3.0)
	for esc in ESCENARIOS:
		_e.fuego_libre(esc[1])
		_e.arca_dispara(esc[1])
		_explosiones_s = esc[2]
		await _espera(5.0)
		await _medir(esc[0])
	_explosiones_s = 0.0
	_medir_funciones()
	print("FIN")
	get_tree().quit()


func _espera(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _crear_crono(grupo: String, prioridad: int) -> void:
	var c := Crono.new()
	c.medidor = self
	c.grupo = grupo
	c.process_priority = prioridad
	c.process_physics_priority = prioridad
	add_child(c)


func _agrupar(n: Node) -> void:
	var s: Script = n.get_script()
	if s == null or n is Crono or n == self:
		return
	var nombre := s.resource_path.get_file()
	if nombre == "":
		return
	if not _indices.has(nombre):
		_indices[nombre] = _indices.size() + 1
		_crear_crono.call_deferred(nombre, _indices[nombre] * 10 + 5)
	n.process_priority = _indices[nombre] * 10
	n.process_physics_priority = _indices[nombre] * 10


func pasa(fase: String, grupo: String) -> void:
	var ahora := Time.get_ticks_usec()
	if grupo == "":
		if fase == "física":
			_ticks += 1
	else:
		var clave := [fase, grupo]
		_suma[clave] = _suma.get(clave, 0) + ahora - _marca
	if fase == "fotograma":
		_fin_scripts = ahora
	_marca = Time.get_ticks_usec()


func _pre_dibujo() -> void:
	_antes_dibujo = Time.get_ticks_usec()
	_hueco += _antes_dibujo - _fin_scripts


func _post_dibujo() -> void:
	_tras_dibujo = Time.get_ticks_usec()
	_dibujo += _tras_dibujo - _antes_dibujo


func _medir(nombre: String) -> void:
	await get_tree().process_frame
	_suma.clear()
	_dibujo = 0.0
	_hueco = 0.0
	_ticks = 0
	var ms: Array[float] = []
	var t0 := Time.get_ticks_usec()
	var antes := t0
	while antes - t0 < _segundos * 1000000.0:
		await get_tree().process_frame
		var ahora := Time.get_ticks_usec()
		ms.append((ahora - antes) / 1000.0)
		_lanzar_explosiones((ahora - antes) / 1000000.0)
		antes = ahora
	var n := float(ms.size())
	var total := (antes - t0) / 1000.0 / n
	ms.sort()
	var filas: Array = []
	var scripts := 0.0
	for clave in _suma:
		var v: float = _suma[clave] / 1000.0 / n
		scripts += v
		filas.append([v, "%s · %s" % clave])
	filas.sort_custom(func(a, b): return a[0] > b[0])
	print("\n== %s ==" % nombre)
	print("FOTOGRAMA media %.2f ms · mediana %.2f · p95 %.2f · %.2f pasos de física por fotograma" % [total, ms[int(n / 2)], ms[int(n * 0.95)], _ticks / n])
	print("SCRIPTS %.2f · ENTRE SCRIPTS Y DIBUJO %.2f · DIBUJO %.2f · RESTO %.2f" % [scripts, _hueco / 1000.0 / n, _dibujo / 1000.0 / n, total - scripts - (_hueco + _dibujo) / 1000.0 / n])
	print("NODOS %d · objetos dibujados %d · llamadas de dibujo %d" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	for f in filas.slice(0, 14):
		print("PARTE %.3f ms | %s" % f)


func _lanzar_explosiones(delta: float) -> void:
	_t_explosion += delta * _explosiones_s
	while _t_explosion >= 1.0:
		_t_explosion -= 1.0
		var p: Vector3 = _e.POS_ARCA + Vector3(_azar.randf_range(-130, 130), _azar.randf_range(-15, 45), _azar.randf_range(-130, 130))
		if _azar.randf() < 0.5:
			EfectosArmas.explosion(_e, p, 20.0, FUEGO, 120.0, 2.5)
		else:
			EfectosArmas.impacto(_e, p, 8.0, FUEGO, 60.0, 0.9)


## Lo que tarda una llamada a cada pieza sospechosa.
func _medir_funciones() -> void:
	var m: MotorNave = _e.motores[0]
	var arm := ArmamentoNave.de(m.nave)
	var piezas := {
		"escena._dibujar": func(): _e._dibujar(),
		"escena._actualizar_texto": func(): _e._actualizar_texto(),
		"escena._dibujar_objetivos": func(): _e._dibujar_objetivos(),
		"escena.arca_dispara": func(): _e.arca_dispara(true),
		"arma.linea_libre_a": func(): arm.linea_libre_a(_e.arca.nave),
		"motor._apartarse": func(): m._apartarse(),
		"motor._separar": func(): m._separar(),
		"motor._esquivar_roca": func(): m._esquivar_roca(m.proa() * 10.0),
		"explosión nueva": func(): EfectosArmas.explosion(_e, _e.POS_ARCA, 20.0, FUEGO, 120.0, 2.5),
		"impacto nuevo": func(): EfectosArmas.impacto(_e, _e.POS_ARCA, 8.0, FUEGO, 60.0, 0.9),
	}
	print("\n== por llamada ==")
	for nombre: String in piezas:
		var t0 := Time.get_ticks_usec()
		for i in 20:
			piezas[nombre].call()
		print("LLAMADA %.3f ms | %s" % [(Time.get_ticks_usec() - t0) / 20000.0, nombre])
