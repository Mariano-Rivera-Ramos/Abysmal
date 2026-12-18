## Vitrina de ambiente: el mapa de prueba con su atmósfera y unas naves.
## Ratón: rueda = zoom, botón central = girar. WASD o flechas = mover.
## 0 = atmósfera por zonas (normal). 1-6 = forzar un perfil. H = ocultar texto.
## 7-9 = saltar a la fumarola, la sima y la zona muerta.
##
## Capturas: godot --path . res://escenas/vitrina_ambiente.tscn -- --capturas=<carpeta>
## Con Terrain3D instalado, `-- --terrain3d` vuelca el mapa a un terreno de Terrain3D.
extends Node3D

@export var perfiles: Array[PerfilAtmosfera] = []
@export var velocidad_camara: float = 600.0

const PUNTOS := {
	KEY_7: Vector3(250, 0, -1650),
	KEY_8: Vector3(450, 0, 1700),
	KEY_9: Vector3(-1750, 0, 1550),
}

@onready var _mapa: Node3D = $MapaPrueba
@onready var _camara: Camera3D = $Pivote/Brazo/Camara
@onready var _pivote: Node3D = $Pivote
@onready var _brazo: Node3D = $Pivote/Brazo
@onready var _texto: Label = $Interfaz/Texto

var _atm: Atmosfera
var _distancia := 420.0
var _girando := false


func _ready() -> void:
	_atm = _mapa.get_node("Atmosfera")
	if "--terrain3d" in OS.get_cmdline_user_args():
		# Prueba del volcado a Terrain3D sin tocar el proyecto (datos en user://).
		var relieve: MapaAbismo = _mapa.get_node("Relieve")
		relieve.volcar_a_terrain3d("user://terreno_vitrina")
		relieve.terreno.set(&"clipmap_target", _camara)
	_atm.camara = _camara
	_colocar_flota()
	_aplicar_zoom()
	var args := OS.get_cmdline_user_args()
	var solo := ""
	for a in args:
		if a.begins_with("--solo="):
			solo = a.get_slice("=", 1)
	for a in args:
		if a.begins_with("--capturas="):
			_capturar(a.get_slice("=", 1), solo)
			return


func _process(delta: float) -> void:
	var mover := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		mover.z -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		mover.z += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		mover.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		mover.x += 1
	if mover != Vector3.ZERO:
		_pivote.translate(mover.normalized() * velocidad_camara * delta * (_distancia / 420.0))
	_actualizar_texto()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_distancia = maxf(60.0, _distancia * 0.88)
			_aplicar_zoom()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_distancia = minf(2500.0, _distancia * 1.12)
			_aplicar_zoom()
		elif e.button_index == MOUSE_BUTTON_MIDDLE:
			_girando = e.pressed
	elif e is InputEventMouseMotion and _girando:
		_pivote.rotate_y(-e.relative.x * 0.005)
		_brazo.rotation.x = clampf(_brazo.rotation.x - e.relative.y * 0.004, deg_to_rad(-85), deg_to_rad(-20))
	elif e is InputEventKey and e.pressed:
		if e.keycode == KEY_0:
			_atm.perfil_forzado = null
		elif e.keycode >= KEY_1 and e.keycode <= KEY_6:
			var i: int = e.keycode - KEY_1
			if i < perfiles.size():
				_atm.perfil_forzado = perfiles[i]
		elif PUNTOS.has(e.keycode):
			_pivote.position = PUNTOS[e.keycode]
		elif e.keycode == KEY_H:
			_texto.visible = not _texto.visible


func _aplicar_zoom() -> void:
	_camara.position = Vector3(0, 0, _distancia)


func _actualizar_texto() -> void:
	var p := _atm.perfil_actual
	if p == null:
		return
	var modo := "forzado" if _atm.perfil_forzado else "por zonas"
	_texto.text = "%s (%s)\n%s\n\n0 zonas · 1-6 perfiles · 7 fumarola · 8 sima · 9 zona muerta · H texto" % [
		p.nombre, modo, p.lore]


## La flota cerca del despliegue oeste, para ver la escala. Con los modelos de la
## Forja: el Crisol (180 m) escoltado por Ascuas (15 m). Si no, el Vigía provisional.
func _colocar_flota() -> void:
	var provisional: PackedScene = load("res://modelos/vigia_provisional.glb")
	var grande := _cargar_si_existe("res://modelos/forja/crisol.glb", provisional)
	var pequena := _cargar_si_existe("res://modelos/forja/ascua.glb", provisional)
	var afin: Afinacion = load("res://datos/afinaciones/carmesi_fuego.tres")
	var estado: EstadoGemaDef = load("res://datos/estados_gema/funcionando.tres")
	var flota := Node3D.new()
	flota.name = "Flota"
	add_child(flota)
	var posiciones := [Vector3(-1500, 40, -100), Vector3(-1360, 30, -40), Vector3(-1370, 30, -170),
		Vector3(-1280, 30, -100), Vector3(-1640, 30, 20), Vector3(-1630, 30, -220)]
	for k in posiciones.size():
		var nave: Node3D = (grande if k == 0 else pequena).instantiate()
		nave.position = posiciones[k]
		nave.rotation.y = deg_to_rad(-90)
		flota.add_child(nave)
		AplicadorGemas.aplicar_a_todas(nave, afin, estado)


func _cargar_si_existe(ruta: String, alternativa: PackedScene) -> PackedScene:
	return load(ruta) if ResourceLoader.exists(ruta) else alternativa


## Recorre puntos y perfiles, guarda una captura de cada uno y sale.
func _capturar(carpeta: String, solo: String = "") -> void:
	_texto.visible = false
	DirAccess.make_dir_recursive_absolute(carpeta)
	var tomas := [
		["flota_cerca", Vector3(-1500, 0, -100), 500.0, -30.0, null],
		["flota_estrategica", Vector3(-1200, 0, -200), 1500.0, -50.0, null],
		["fumarola_viva", Vector3(250, 0, -1650), 700.0, -40.0, null],
		["sima", Vector3(450, 0, 1700), 700.0, -40.0, null],
		["zona_muerta", Vector3(-1750, 0, 1550), 700.0, -40.0, null],
		["chasmo", Vector3(-700, 0, 230), 450.0, -25.0, null],
		["mapa_completo", Vector3(0, 0, 0), 5200.0, -80.0, null],
	]
	for t in tomas:
		if solo != "" and not (t[0] in solo.split(",")):
			continue
		_pivote.position = t[1]
		_distancia = t[2]
		_brazo.rotation.x = deg_to_rad(t[3])
		_aplicar_zoom()
		for i in 40:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png(carpeta.path_join("%s.png" % t[0]))
		print("Captura: ", t[0])
	get_tree().quit()
