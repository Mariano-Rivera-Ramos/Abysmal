## Capturas de revisión de las naves de la Forja y de Hadal, para comparar materiales y
## detalle (antes / después). No es la luz del juego: es un banco de pruebas.
## Uso (con ventana, hace falta la GPU):
##   godot --path . --resolution 1600x900 -s res://herramientas/capturas_naves.gd -- --salida=<carpeta> [--solo=tenebrario,sepulcro]
## Por cada nave guarda:
##   <nave>_vitrina      la luz tenue de la vitrina de gemas (como siempre)
##   <nave>_fogonazo     un fogonazo de la torreta ilumina el casco
##   <nave>_rasante      luz rasante de foco por el costado, de cerca
##   <nave>_proa         tres cuartos de proa con luz de estudio, como los dibujos
##   <nave>_estrategica  cámara alta, para ver que el detalle no parpadea de lejos
extends SceneTree

const NAVES := {
	"ascua": "res://modelos/forja/ascua.glb",
	"martillo": "res://modelos/forja/martillo.glb",
	"crisol": "res://modelos/forja/crisol.glb",
	"crisol_horno": "res://modelos/forja/crisol_horno.glb",
	"martillo_ariete": "res://modelos/forja/martillo_ariete.glb",
	"ascua_tubos": "res://modelos/forja/ascua_tubos.glb",
	"tenebrario": "res://modelos/hadal/tenebrario.glb",
	"sepulcro": "res://modelos/hadal/sepulcro.glb",
	"vigilia": "res://modelos/hadal/vigilia.glb",
}

var _salida := ""
var _solo := PackedStringArray()
var _escena: Node3D
var _camara: Camera3D
var _entorno: Environment


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--salida="):
			_salida = a.get_slice("=", 1)
		elif a.begins_with("--solo="):
			_solo = a.get_slice("=", 1).split(",")
	if _salida.is_empty():
		push_error("Falta --salida=<carpeta>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_salida)
	_capturar.call_deferred()


func _capturar() -> void:
	root.size = Vector2i(1600, 900)
	for nombre in NAVES:
		if not _solo.is_empty() and not nombre in _solo:
			continue
		await _nave(nombre, NAVES[nombre])
	print("Capturas listas en ", _salida)
	quit()


func _montar() -> void:
	if _escena:
		_escena.queue_free()
		await process_frame
	_escena = Node3D.new()
	root.add_child(_escena)
	_entorno = Environment.new()
	_entorno.background_mode = Environment.BG_COLOR
	_entorno.background_color = Color(0.005, 0.01, 0.02)
	_entorno.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_entorno.ambient_light_color = Color(0.08, 0.12, 0.16)
	_entorno.ambient_light_energy = 0.6
	_entorno.glow_enabled = true
	_entorno.glow_intensity = 1.2
	_entorno.glow_bloom = 0.2
	_entorno.fog_enabled = true
	_entorno.fog_light_color = Color(0.02, 0.05, 0.07)
	var we := WorldEnvironment.new()
	we.environment = _entorno
	_escena.add_child(we)
	_camara = Camera3D.new()
	_camara.fov = 50.0
	_escena.add_child(_camara)
	_camara.make_current()


func _nave(nombre: String, ruta: String) -> void:
	await _montar()
	var nave: Node3D = (load(ruta) as PackedScene).instantiate()
	_escena.add_child(nave)
	AplicadorGemas.aplicar_a_todas(nave, load("res://datos/afinaciones/%s.tres" % ("indigo_hadal" if "/hadal/" in ruta else "carmesi_fuego")),
			load("res://datos/estados_gema/funcionando.tres"))
	LucesNave.fijar(nave, LucesNave.GRUPO_TOBERAS, 0.3)
	var caja := _caja_de(nave)
	var radio := maxf(caja.size.length() * 0.5, 1.0)
	var centro := caja.get_center()
	_entorno.fog_density = 0.1 / radio
	_camara.far = radio * 20.0

	# 1. Vitrina: la luz tenue de siempre.
	var tenue := DirectionalLight3D.new()
	tenue.rotation_degrees = Vector3(-60, 0, 0)
	tenue.light_color = Color(0.4, 0.6, 0.7)
	tenue.light_energy = 0.25
	_escena.add_child(tenue)
	_mirar(centro + Vector3(1.0, 0.6, 1.0).normalized() * radio * 2.2, centro)
	await _guardar(nombre + "_vitrina")

	# 2. Fogonazo en la torreta (o en la proa si no hay torreta).
	var punto := _anclaje(nave, "anc_torreta_01", centro + Vector3(0, caja.size.y * 0.4, -caja.size.z * 0.3))
	var dir_tiro := Vector3(1, 0.15, -0.4).normalized()
	var boca := punto + dir_tiro * radio * 0.12
	var d := Destello.new()
	d.tamano = radio * 0.08
	d.color = Color(1.0, 0.4, 0.15)
	d.alcance_luz = radio * 0.9
	d.energia_luz = 6.0
	d.duracion = 1000.0
	_escena.add_child(d)
	d.global_position = boca
	_mirar(centro + Vector3(1.0, 0.45, 0.6).normalized() * radio * 1.6, (centro + punto) * 0.5)
	await _guardar(nombre + "_fogonazo")
	d.queue_free()

	# 3. Luz rasante de foco por el costado, de cerca.
	var foco := SpotLight3D.new()
	foco.light_color = Color(0.75, 0.9, 1.0)
	foco.light_energy = 8.0
	foco.spot_range = radio * 3.0
	foco.spot_attenuation = 0.0
	foco.spot_angle = 40.0
	_escena.add_child(foco)
	var lado := centro + Vector3(caja.size.x * 0.5, 0, 0)
	foco.global_position = lado + Vector3(radio * 0.25, radio * 0.2, radio * 0.6)
	foco.look_at(lado + Vector3(0, 0, -radio * 0.2))
	_mirar(lado + Vector3(radio * 0.55, radio * 0.12, -radio * 0.15), lado + Vector3(0, 0, -radio * 0.05))
	await _guardar(nombre + "_rasante")
	foco.queue_free()

	# 4. Tres cuartos de proa, con luz de estudio y sin niebla.
	var estudio := DirectionalLight3D.new()
	var hadal := "/hadal/" in ruta  # la Forja se mira con luz cálida y sin velo, como sus dibujos
	estudio.light_color = Color(0.85, 0.93, 1.0) if hadal else Color(1.0, 0.94, 0.87)
	estudio.light_energy = 6.0 if hadal else 3.4
	_entorno.glow_bloom = 0.2 if hadal else 0.0
	_escena.add_child(estudio)
	estudio.look_at_from_position(Vector3(-0.8, 0.7, -0.35), Vector3.ZERO)
	_entorno.fog_enabled = false
	_mirar(centro + Vector3(-1.0, 0.35, -1.05).normalized() * radio * 1.6, centro + Vector3(0, 0, -caja.size.z * 0.14))
	await _guardar(nombre + "_proa")
	_entorno.fog_enabled = true
	_entorno.glow_bloom = 0.2
	estudio.queue_free()

	# 5. Estratégica: cámara alta y lejana.
	_mirar(centro + Vector3(0.25, 1.0, 0.35).normalized() * radio * 4.0, centro)
	await _guardar(nombre + "_estrategica")


func _mirar(desde: Vector3, hacia: Vector3) -> void:
	_camara.global_position = desde
	_camara.look_at(hacia)


func _guardar(nombre: String) -> void:
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(_salida.path_join(nombre + ".png"))
	print("  ", nombre)


func _anclaje(raiz: Node, prefijo: String, defecto: Vector3) -> Vector3:
	for n in CascoDef._todos_los_nodos(raiz):
		if n is Node3D and String(n.name).to_lower().begins_with(prefijo):
			return (n as Node3D).global_position
	return defecto


func _caja_de(raiz: Node) -> AABB:
	return CascoDef.caja_de_mallas(raiz, func(m): return m.visible)
