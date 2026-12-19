## Capturas de revisión del generador de burbujas ascendentes: una explosión
## de torpedo (radio 20 m) y un Ascua acelerando a fondo. Luz de banco de
## pruebas (algo de ambiente para ver las burbujas), no la del juego.
## Uso (con ventana, hace falta la GPU):
##   godot --path . --resolution 1600x900 -s res://herramientas/capturas_burbujas.gd -- --salida=<carpeta>
## Guarda:
##   explosion_<s>s     de lado, a los 1, 3, 6 y 12 s de la explosión
##   explosion_cenital  desde la cámara estratégica, a los 4 s
##   motor_<s>s         el Ascua arranca a fondo, de lado, a los 2 y 5 s
extends SceneTree

var _salida := ""
var _escena: Node3D
var _camara: Camera3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--salida="):
			_salida = a.get_slice("=", 1)
	if _salida.is_empty():
		push_error("Falta --salida=<carpeta>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_salida)
	_capturar.call_deferred()


func _capturar() -> void:
	root.size = Vector2i(1600, 900)
	await _explosion()
	await _motor()
	print("Capturas listas en ", _salida)
	quit()


func _montar() -> void:
	if _escena:
		_escena.queue_free()
		await process_frame
	_escena = Node3D.new()
	root.add_child(_escena)
	var entorno := Environment.new()
	entorno.background_mode = Environment.BG_COLOR
	entorno.background_color = Color(0.005, 0.01, 0.02)
	entorno.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	entorno.ambient_light_color = Color(0.1, 0.14, 0.18)
	entorno.ambient_light_energy = 0.8
	entorno.glow_enabled = true
	entorno.glow_intensity = 1.0
	entorno.fog_enabled = true
	entorno.fog_light_color = Color(0.02, 0.05, 0.07)
	entorno.fog_density = 0.002
	var we := WorldEnvironment.new()
	we.environment = entorno
	_escena.add_child(we)
	var sol := DirectionalLight3D.new()
	sol.light_color = Color(0.5, 0.7, 0.8)
	sol.light_energy = 0.5
	sol.rotation_degrees = Vector3(-50, 30, 0)
	_escena.add_child(sol)
	_camara = Camera3D.new()
	_camara.far = 4000.0
	_escena.add_child(_camara)
	_camara.make_current()


func _explosion() -> void:
	await _montar()
	EfectosArmas.explosion(_escena, Vector3.ZERO, 20.0, Color(1.0, 0.42, 0.1), 60.0, 1.0)
	var t := 0.0
	for s in [1.0, 3.0, 4.0, 6.0, 12.0]:
		await _esperar(s - t)
		t = s
		if s == 4.0:
			_mirar(Vector3(0, 420, 120), Vector3(0, 0, 0))
			await _foto("explosion_cenital")
		else:
			_mirar(Vector3(0, 60, 260), Vector3(0, 80, 0))
			await _foto("explosion_%ds" % int(s))


func _motor() -> void:
	await _montar()
	var casco: CascoDef = load("res://datos/cascos/forja/ascua.tres")
	var nave := Node3D.new()
	_escena.add_child(nave)
	if casco.modelo:
		nave.add_child(casco.modelo.instantiate())
	nave.rotation.y = -PI * 0.5
	var m := MotorNave.montar(nave, casco)
	m.ir_a(Vector3(3000, 0, 0))
	var t := 0.0
	for s in [2.0, 5.0]:
		await _esperar(s - t)
		t = s
		var p := nave.global_position
		_mirar(p + Vector3(-40, 40, 160), p + Vector3(-40, 30, 0))
		await _foto("motor_%ds" % int(s))


func _esperar(segundos: float) -> void:
	var fin := Time.get_ticks_msec() + int(segundos * 1000.0)
	while Time.get_ticks_msec() < fin:
		await process_frame


func _mirar(desde: Vector3, hacia: Vector3) -> void:
	_camara.global_position = desde
	_camara.look_at(hacia, Vector3.UP)


func _foto(nombre: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(_salida.path_join(nombre + ".png"))
	print("  ", nombre)
