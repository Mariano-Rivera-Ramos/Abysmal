## Mide cuánto cuesta cada parte de la iluminación en plena batalla: la apaga un
## momento, la compara con el tramo normal de justo antes y repite. Monta la
## prueba de ataque al Arca (Abisal sin círculos de luz, flota de 20).
## También añade luces de más, sin y con sombra, para saber cuántas caben.
##
## godot --path . res://herramientas/medir_iluminacion.tscn [-- --rondas=3] [--rapido] [--variantes=gestor] [--escenario=explosiones]
## [--fotos=<carpeta>] hace fotos del mismo instante sin y con el gestor (no
## --capturas, que pondría en marcha las de la propia escena).
## --sin-rafagas: un emisor de partículas por estallido, como antes.
## Tarda unos cuatro minutos. --rapido solo comprueba que funciona (no da cifras fiables).
##
## Necesita ventana: con --headless no hay GPU que medir.
extends Node

## Segundos medidos por tramo y margen que se descarta tras cada cambio.
const TRAMO := 0.6
const MARGEN := 0.2
## [nombre, distancia de cámara, flota disparando, explosiones por segundo]
const ESCENARIOS := [
	["tranquilo", 520.0, false, 0.0],
	["batalla", 520.0, true, 0.0],
	["batalla, cámara estratégica", 1400.0, true, 0.0],
	["batalla y 20 explosiones/s", 520.0, true, 20.0],
]
const VARIANTES := [
	"sin sombra direccional",
	"sin niebla volumétrica",
	"sin luces puntuales",
	"sin brillo (glow)",
	"sin las cuatro anteriores",
	"sin ningún sombreado (unshaded)",
	"sin partículas de ambiente",
	"sin capa de niebla de guerra",
	"sin cálculo de visión y sonar",
	"mitad de resolución",
	"sin luces de ambiente",
	"sin gestor de luces",
	"gestor en bajo",
	"gestor en ultra (con sombras)",
	"estallidos sin Effekseer",
	"estallidos sin partículas",
	"estallidos sin nada (solo sus scripts)",
]
const LUCES_SIN_SOMBRA := [32, 128, 256, 480]
const LUCES_CON_SOMBRA := [1, 4, 8, 16]
const FUEGO := Color(1.0, 0.45, 0.2)

var _e: Node
var _atm: Node
var _env: Environment
var _dir: DirectionalLight3D
var _vp: RID
var _puntuales: Array[Light3D] = []
var _ocultar_puntuales := false
## Lo que dibujan los disparos y estallidos: partículas, Effekseer y mallas.
var _piezas: Array[Node3D] = []
var _sin_piezas := {}
var _filtro_escenario := ""
var _extra: Array[Light3D] = []
var _explosiones_s := 0.0
var _t_explosion := 0.0
var _azar := RandomNumberGenerator.new()
var _rondas := 3
var _carpeta := ""
var _rapido := false
## Solo las variantes que contienen este texto (y sin luces de más).
var _filtro := ""


func _ready() -> void:
	process_priority = 2000  # después de que las luces se actualicen
	_azar.seed = 11
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rondas="):
			_rondas = int(a.get_slice("=", 1))
		if a.begins_with("--variantes="):
			_filtro = a.get_slice("=", 1)
		if a.begins_with("--escenario="):
			_filtro_escenario = a.get_slice("=", 1)
		if a.begins_with("--fotos="):
			_carpeta = a.get_slice("=", 1)
	RafagasParticulas.activo = not "--sin-rafagas" in OS.get_cmdline_user_args()
	if "--rapido" in OS.get_cmdline_user_args():
		_rapido = true
		_rondas = 1
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	get_window().borderless = true
	get_window().size = Vector2i(1920, 1080)
	get_window().position = Vector2i.ZERO
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is OmniLight3D or n is SpotLight3D:
			_puntuales.append(n))
	ArmamentoNave.naves_hundibles = false  # que no se vacíe la escena a media medida
	_e = load("res://escenas/prueba_ataque_arca.tscn").instantiate()
	add_child(_e)
	await _espera(1.0)
	_e.crear_flota(20)
	_e._solo_luz_natural = true
	_e._aplicar_luz_natural()
	_e.disparo_automatico = false
	_atm = _e._mapa.get_node("Atmosfera")
	_env = _atm._entorno.environment
	_dir = _atm._luz
	_vp = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp, true)
	print("GPU %s · ventana %s · %s · Godot %s" % [RenderingServer.get_video_adapter_name(), get_window().size, RenderingServer.get_current_rendering_method(), Engine.get_version_info().string])
	print("Ajustes: niebla volumétrica %s, sombra direccional %s px, glow %s" % [_env.volumetric_fog_enabled, ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size"), _env.glow_enabled])
	get_tree().node_added.connect(_apuntar_pieza)
	await _espera(3.0)
	if _carpeta != "":
		await _capturar()
		get_tree().quit()
		return
	for esc in ESCENARIOS:
		if _filtro_escenario == "" or String(esc[0]).contains(_filtro_escenario):
			await _medir_escenario(esc)
	if _filtro == "":
		await _medir_luces_extra()
	print("FIN")
	get_tree().quit()


func _process(delta: float) -> void:
	if _ocultar_puntuales:
		_poner_puntuales(false)
	if _explosiones_s > 0.0:
		_t_explosion += delta * _explosiones_s
		while _t_explosion >= 1.0:
			_t_explosion -= 1.0
			var p: Vector3 = _e.POS_ARCA + Vector3(_azar.randf_range(-130, 130), _azar.randf_range(-15, 45), _azar.randf_range(-130, 130))
			if _azar.randf() < 0.5:
				EfectosArmas.explosion(_e, p, 20.0, FUEGO, 120.0, 2.5)
			else:
				EfectosArmas.impacto(_e, p, 8.0, FUEGO, 60.0, 0.9)


static func _tipo_pieza(n: Node) -> String:
	if n is GPUParticles3D or n is CPUParticles3D:
		return "particulas"
	if n.is_class("EffekseerEmitter3D"):
		return "effekseer"
	var padre := n.get_parent()
	if n is MeshInstance3D and (padre is ExplosionSubmarina or padre is ImpactoCasco or padre is Destello):
		return "mallas"
	return ""


func _apuntar_pieza(n: Node) -> void:
	var tipo := _tipo_pieza(n)
	if tipo != "":
		_piezas.append(n)
		if _sin_piezas.has(tipo):
			if n is VisualInstance3D:
				RenderingServer.instance_set_visible.call_deferred(n.get_instance(), false)
			else:
				n.set_deferred(&"visible", false)


func _poner_piezas(tipos: Array, ver: bool) -> void:
	for tipo: String in tipos:
		if ver:
			_sin_piezas.erase(tipo)
		else:
			_sin_piezas[tipo] = true
	for i in range(_piezas.size() - 1, -1, -1):
		var n := _piezas[i]
		if not is_instance_valid(n):
			_piezas.remove_at(i)
		elif n.is_inside_tree() and _tipo_pieza(n) in tipos:
			if n is VisualInstance3D:
				RenderingServer.instance_set_visible(n.get_instance(), ver and n.is_visible_in_tree())
			else:
				n.visible = ver


func _espera(s: float) -> void:
	await get_tree().create_timer(s * (0.1 if _rapido else 1.0)).timeout


## Solo en el servidor de dibujo: las reglas (quién ve a quién) no se enteran.
func _poner_puntuales(ver: bool) -> void:
	for i in range(_puntuales.size() - 1, -1, -1):
		if not is_instance_valid(_puntuales[i]):
			_puntuales.remove_at(i)
			continue
		var l := _puntuales[i]
		if l.is_inside_tree():
			RenderingServer.instance_set_visible(l.get_instance(), ver and l.is_visible_in_tree())


func _luces_encendidas() -> int:
	return _puntuales.filter(func(l) -> bool: return is_instance_valid(l) and l.is_inside_tree() and l.is_visible_in_tree() and l.light_energy > 0.01).size()


func _variante(nombre: String, poner: bool) -> void:
	match nombre:
		"sin sombra direccional":
			_dir.shadow_enabled = not poner
		"sin niebla volumétrica":
			_env.volumetric_fog_enabled = not poner
		"sin luces puntuales":
			_ocultar_puntuales = poner
			_poner_puntuales(not poner)
		"sin brillo (glow)":
			_env.glow_enabled = not poner
		"sin las cuatro anteriores":
			for i in 4:
				_variante(VARIANTES[i], poner)
		"sin ningún sombreado (unshaded)":
			get_viewport().debug_draw = Viewport.DEBUG_DRAW_UNSHADED if poner else Viewport.DEBUG_DRAW_DISABLED
		"sin partículas de ambiente":
			_atm._nieve.visible = not poner
			_atm._motas.visible = not poner
		"sin capa de niebla de guerra":
			_e.vision._quad.visible = not poner
		"sin cálculo de visión y sonar":
			_e.vision.set_process(not poner)
		"sin luces de ambiente":
			for n in _e._mapa.get_children():
				if n is LucesAmbiente:
					n.visible = not poner
		"sin gestor de luces":
			GestorLuces.activo = not poner
		"gestor en bajo":
			GestorLuces.nivel = GestorLuces.Nivel.BAJO if poner else GestorLuces.Nivel.ALTO
		"gestor en ultra (con sombras)":
			GestorLuces.nivel = GestorLuces.Nivel.ULTRA if poner else GestorLuces.Nivel.ALTO
		"estallidos sin Effekseer":
			EfectosEffekseer.tope = 0 if poner else EfectosEffekseer.TOPE
			_poner_piezas(["effekseer"], not poner)
		"estallidos sin partículas":
			_poner_piezas(["particulas"], not poner)
		"estallidos sin nada (solo sus scripts)":
			EfectosEffekseer.tope = 0 if poner else EfectosEffekseer.TOPE
			_ocultar_puntuales = poner
			_poner_puntuales(not poner)
			_poner_piezas(["effekseer", "particulas", "mallas"], not poner)
		"mitad de resolución":
			get_viewport().scaling_3d_scale = 0.5 if poner else 1.0


## El mismo instante congelado, sin el gestor y con cada nivel.
func _capturar() -> void:
	DirAccess.make_dir_recursive_absolute(_carpeta)
	_e._vista(_e.POS_ARCA, 520.0, -40.0)
	_e.fuego_libre(true)
	_e.arca_dispara(true)
	_explosiones_s = 20.0
	for momento in 3:
		await _espera(4.0 + momento * 0.37)
		get_tree().paused = true
		set_process(false)
		for caso: Array in [["sin", false, GestorLuces.Nivel.ALTO], ["alto", true, GestorLuces.Nivel.ALTO],
				["bajo", true, GestorLuces.Nivel.BAJO], ["ultra", true, GestorLuces.Nivel.ULTRA]]:
			GestorLuces.activo = caso[1]
			GestorLuces.nivel = caso[2]
			# La niebla volumétrica mezcla fotogramas: hay que dejarla asentarse.
			for i in 90:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var g := GestorLuces.instancia()
			print("CAPTURA %d %s | luces dibujadas %d | pantallas %.1f" % [momento + 1, caso[0], g.encendidas, g.gastado])
			get_viewport().get_texture().get_image().save_png("%s/%d_%s.png" % [_carpeta, momento + 1, caso[0]])
		GestorLuces.activo = true
		GestorLuces.nivel = GestorLuces.Nivel.ALTO
		set_process(true)
		get_tree().paused = false


## Un tramo: medianas de [fotograma, GPU, CPU de dibujo, scripts] en ms, y luces.
func _tramo() -> Array:
	await _espera(MARGEN)
	for i in 6:
		await get_tree().process_frame
	var t := [[], [], [], []]
	var luces := _luces_encendidas()
	var antes := Time.get_ticks_usec()
	var fin := antes + int(TRAMO * (0.1 if _rapido else 1.0) * 1000000.0)
	while antes < fin:
		await get_tree().process_frame
		var ahora := Time.get_ticks_usec()
		t[0].append((ahora - antes) / 1000.0)
		antes = ahora
		t[1].append(RenderingServer.viewport_get_measured_render_time_gpu(_vp))
		t[2].append(RenderingServer.viewport_get_measured_render_time_cpu(_vp) + RenderingServer.get_frame_setup_time_cpu())
		t[3].append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	return [_mediana(t[0]), _mediana(t[1]), _mediana(t[2]), _mediana(t[3]), luces, _p95(t[0])]


func _medir_escenario(esc: Array) -> void:
	_e._vista(_e.POS_ARCA, esc[1], -40.0)
	_e.fuego_libre(esc[2])
	_e.arca_dispara(esc[2])
	_explosiones_s = esc[3]
	await _espera(5.0)
	var bases := []
	var difs := {}
	# Normal, apagado, normal...: la batalla cambia, se compara con lo de al lado.
	var a: Array = await _tramo()
	bases.append(a)
	for r in _rondas:
		for v: String in VARIANTES:
			if _filtro != "" and not v.contains(_filtro):
				continue
			_variante(v, true)
			var b: Array = await _tramo()
			_variante(v, false)
			var c: Array = await _tramo()
			bases.append(c)
			if not difs.has(v):
				difs[v] = [[], []]
			difs[v][0].append((a[0] + c[0]) * 0.5 - b[0])
			difs[v][1].append((a[1] + c[1]) * 0.5 - b[1])
			a = c
	print("\n== %s ==" % esc[0])
	print("BASE fotograma %.2f ms (p95 %.2f) | GPU %.2f | CPU de dibujo %.2f | scripts %.2f | luces %d (máx %d) | %d tramos" % [
		_col(bases, 0), _col(bases, 5), _col(bases, 1), _col(bases, 2), _col(bases, 3), _col(bases, 4), bases.map(func(x): return x[4]).max(), bases.size()])
	print("variante | ahorro GPU ms (mín..máx) | ahorro fotograma ms")
	for v: String in difs:
		var g: Array = difs[v][1]
		print("AHORRO %s | %.2f (%.2f..%.2f) | %.2f" % [v, _mediana(g), g.min(), g.max(), _mediana(difs[v][0])])


## Escena tranquila más N luces de 60 m repartidas entre las naves y la roca.
func _medir_luces_extra() -> void:
	_e.fuego_libre(false)
	_e.arca_dispara(false)
	_explosiones_s = 0.0
	_e._vista(_e.POS_ARCA, 520.0, -40.0)
	await _espera(15.0)
	print("\n== luces de más, escena tranquila ==")
	var a: Array = await _tramo()
	for sombra: bool in [false, true]:
		for n: int in (LUCES_CON_SOMBRA if sombra else LUCES_SIN_SOMBRA):
			var g := []
			var f := []
			for r in _rondas:
				_crear_extra(n, sombra)
				var b: Array = await _tramo()
				for l in _extra:
					l.queue_free()
				_extra.clear()
				var c: Array = await _tramo()
				g.append(b[1] - (a[1] + c[1]) * 0.5)
				f.append(b[0] - (a[0] + c[0]) * 0.5)
				a = c
			print("LUCES %d %s | GPU +%.2f ms (%.2f..%.2f) | fotograma +%.2f ms" % [n, "con sombra" if sombra else "sin sombra", _mediana(g), g.min(), g.max(), _mediana(f)])


func _crear_extra(n: int, sombra: bool) -> void:
	for i in n:
		var l := OmniLight3D.new()
		l.omni_range = 60.0
		l.light_energy = 3.0
		l.light_color = Color.from_hsv(_azar.randf(), 0.7, 1.0)
		l.shadow_enabled = sombra
		add_child(l)
		l.global_position = _e.POS_ARCA + Vector3(_azar.randf_range(-250, 250), _azar.randf_range(-20, 40), _azar.randf_range(-250, 250))
		_extra.append(l)


func _col(filas: Array, i: int) -> float:
	return _mediana(filas.map(func(x): return float(x[i])))


func _mediana(a: Array) -> float:
	return _percentil(a, 0.5)


func _p95(a: Array) -> float:
	return _percentil(a, 0.95)


func _percentil(a: Array, p: float) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	return b[int((b.size() - 1) * p)]
