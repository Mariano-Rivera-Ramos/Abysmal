## Prueba de la niebla de guerra en el mapa de prueba: tu flota de la Forja
## (carmesí) contra dos grupos enemigos (zafiro), uno a campo abierto y otro
## en el valle al otro lado de la cresta oeste.
##
## Teclas:
##   1 Couch General · 2 Comandante · 3 Abisal       nivel de visión
##   Clic derecho   mover la flota             Espacio  fuego libre (a lo que ves)
##   X   el enemigo abre fuego (sus fogonazos lo delatan)
##   M   el grupo enemigo a campo abierto se mueve (el sonar lo oye)
##   B   bengala donde apunta el ratón         A        Aliento de Batis
##   N   niebla sí / no (comparar)             L        realce de lectura sí / no
##   C   recuadros de contacto sí / no         H        ocultar texto
##   O   (Abisal) sin círculos de luz: sin realce ni luz de lectura ni luz
##       ambiente; solo alumbran gemas, motores, disparos y explosiones
##   Ratón: rueda = zoom, botón central = girar. W S D o flechas = mover cámara (la A es el Aliento).
##
## Capturas: godot --path . res://escenas/prueba_niebla.tscn -- --capturas=<carpeta>
## Añade --sin-circulos para hacerlas sin círculos de luz.
## Tirones:  godot --path . res://escenas/prueba_niebla.tscn -- --medir
extends Node3D

const PERFILES := [
	preload("res://datos/dificultad/couch_general.tres"),
	preload("res://datos/dificultad/comandante.tres"),
	preload("res://datos/dificultad/abisal.tres"),
]
const ASCUA := preload("res://datos/cascos/forja/diseno_ascua.tres")
const MARTILLO := preload("res://datos/cascos/forja/diseno_martillo.tres")
const CRISOL := preload("res://datos/cascos/forja/diseno_crisol.tres")
const ZAFIRO := preload("res://datos/afinaciones/zafiro_hielo.tres")
const BENGALA := preload("res://datos/proyectiles/bengala.tres")
## Metros por segundo según el diseño.
const VELOCIDADES := {"Ascua": 32.0, "Martillo": 20.0, "Crisol": 12.0}
const GIROS := {"Ascua": 90.0, "Martillo": 40.0, "Crisol": 12.0}

@onready var _mapa: Node3D = $MapaPrueba
@onready var _camara: Camera3D = $Pivote/Brazo/Camara
@onready var _pivote: Node3D = $Pivote
@onready var _brazo: Node3D = $Pivote/Brazo
@onready var _texto: Label = $Interfaz/Texto

var vision: SistemaVision
var marcas: MarcasContacto
var _nivel := 0
var _realce := true
var _propias: Array[ArmamentoNave] = []
var _enemigas: Array[ArmamentoNave] = []
## nave -> {destino: Vector3, velocidad: float, giro: float}
var _rumbo := {}
var _distancia := 1400.0
var _girando := false
var _fuego := false
var _ultima := ""
var _midiendo := false
var _paso := "inicio"
var _tirones: Array[String] = []
var _compilaciones := 0


func _ready() -> void:
	var relieve: MapaAbismo = _mapa.get_node("Relieve")
	_flotas()
	vision = SistemaVision.new()
	vision.name = "Vision"
	vision.perfil = PERFILES[_nivel].duplicate()
	vision.mapa = relieve
	add_child(vision)
	_solo_luz_natural = "--sin-circulos" in OS.get_cmdline_user_args()
	_aplicar_luz_natural()
	marcas = MarcasContacto.new()
	marcas.vision = vision
	$Interfaz.add_child(marcas)
	_mapa.get_node("Atmosfera").camara = _camara
	_aplicar_zoom()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capturas="):
			_capturar(a.get_slice("=", 1))
		elif a == "--medir":
			# La misma secuencia sin guardar imágenes; apunta cada tirón.
			_midiendo = true
			_capturar("")


func _flotas() -> void:
	var propia := [
		[CRISOL, Vector3(-1500, 40, -100)], [MARTILLO, Vector3(-1380, 30, -230)],
		[ASCUA, Vector3(-1300, 30, -60)], [ASCUA, Vector3(-1320, 30, 60)], [ASCUA, Vector3(-1600, 30, 40)],
	]
	var enemiga := [
		# A campo abierto, al este del despliegue.
		[MARTILLO, Vector3(-780, 30, 120)], [ASCUA, Vector3(-830, 30, 250)],
		# En el valle entre la cresta oeste y la meseta central.
		[CRISOL, Vector3(-720, 40, -780)], [MARTILLO, Vector3(-640, 30, -560)],
	]
	for d in propia:
		_propias.append(_nave(d[0], d[1], 0, null, PI * 0.5))
	for d in enemiga:
		_enemigas.append(_nave(d[0], d[1], 1, ZAFIRO, -PI * 0.5))


func _nave(diseno: DisenoNave, pos: Vector3, bando: int, afin: Afinacion, giro_y: float) -> ArmamentoNave:
	var n: Node3D = diseno.casco.modelo.instantiate()
	n.name = "%s %d" % [diseno.casco.nombre, get_child_count()]
	add_child(n)
	n.position = pos
	n.rotation.y = giro_y
	var arm := ArmamentoNave.montar(n, diseno, bando, afin)
	arm.giro_grados_s = GIROS.get(diseno.casco.nombre, 30.0)
	_rumbo[n] = {"destino": pos, "velocidad": VELOCIDADES.get(diseno.casco.nombre, 20.0)}
	return arm


func _process(delta: float) -> void:
	if _midiendo:
		_medir(delta)
	_camara_wasd(delta)
	_mover_flota(delta)
	_elegir_blancos()
	_actualizar_texto()


func _camara_wasd(delta: float) -> void:
	var mover := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		mover.z -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		mover.z += 1
	if Input.is_key_pressed(KEY_LEFT):
		mover.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		mover.x += 1
	if mover != Vector3.ZERO:
		_pivote.translate(mover.normalized() * 600.0 * delta * (_distancia / 600.0))


func _mover_flota(delta: float) -> void:
	for arm in _propias + _enemigas:
		var n := arm.nave
		var r: Dictionary = _rumbo[n]
		var falta: Vector3 = r.destino - n.global_position
		falta.y = 0.0
		if falta.length() < 5.0:
			continue
		if not (arm.orientar and arm.objetivo):
			var proa := -n.global_basis.z
			proa.y = 0.0
			var ang := proa.signed_angle_to(falta, Vector3.UP)
			var paso := deg_to_rad(arm.giro_grados_s) * delta
			n.rotate_y(clampf(ang, -paso, paso))
		n.global_position += falta.normalized() * minf(r.velocidad * delta, falta.length())


## Solo se dispara a lo que se ve: el enemigo más cercano a la vista, mejor
## si no hay roca en medio.
func _elegir_blancos() -> void:
	for arm in _propias:
		var mejor: Node3D = null
		var mejor_d := INF
		for e in _enemigas:
			if not is_instance_valid(e) or vision.visibilidad_de(e.nave) < 0.5:
				continue
			var d := arm.nave.global_position.distance_to(e.nave.global_position)
			# Mejor uno sin roca en medio: tras la pared no se le puede disparar.
			if not arm.linea_libre_a(e.nave):
				d += 1e6
			if d < mejor_d:
				mejor_d = d
				mejor = e.nave
		arm.objetivo = mejor
		arm.fuego_libre = _fuego and mejor != null


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_distancia = maxf(80.0, _distancia * 0.88)
			_aplicar_zoom()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_distancia = minf(5000.0, _distancia * 1.12)
			_aplicar_zoom()
		elif e.button_index == MOUSE_BUTTON_MIDDLE:
			_girando = e.pressed
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			var p: Variant = _punto_bajo_raton(e.position)
			if p != null:
				mover_flota_a(p)
	elif e is InputEventMouseMotion and _girando:
		_pivote.rotate_y(-e.relative.x * 0.005)
		_brazo.rotation.x = clampf(_brazo.rotation.x - e.relative.y * 0.004, deg_to_rad(-88), deg_to_rad(-15))
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1, KEY_2, KEY_3:
				poner_nivel(e.keycode - KEY_1)
			KEY_SPACE:
				_fuego = not _fuego
			KEY_X:
				enemigo_abre_fuego()
			KEY_M:
				enemigo_avanza()
			KEY_B:
				var p: Variant = _punto_bajo_raton(get_viewport().get_mouse_position())
				if p != null:
					lanzar_bengala(p)
			KEY_A:
				_aliento()
			KEY_N:
				vision.activa = not vision.activa
			KEY_L:
				_realce = not _realce
				vision.perfil.realce_lectura = PERFILES[_nivel].realce_lectura if _realce else 0.0
			KEY_O:
				_solo_luz_natural = not _solo_luz_natural
				_aplicar_luz_natural()
			KEY_C:
				marcas.visible = not marcas.visible
			KEY_H:
				_texto.visible = not _texto.visible


func poner_nivel(i: int) -> void:
	_nivel = i
	vision.perfil = PERFILES[i].duplicate()
	if not _realce:
		vision.perfil.realce_lectura = 0.0
	_aplicar_luz_natural()


## Prueba: en Abisal, quitar los círculos de luz (realce de lo que ves, luz de
## lectura) y dejar las luces del mundo sobre una luz general muy tenue.
var _solo_luz_natural := false


func _aplicar_luz_natural() -> void:
	var si := _solo_luz_natural and vision.perfil.vision == Tipos.Vision.CASI_NULA
	vision.sin_circulos = si
	_mapa.get_node("Atmosfera").solo_luz_natural = si


func mover_flota_a(p: Vector3) -> void:
	var centro := Vector3.ZERO
	for arm in _propias:
		centro += arm.nave.global_position
	centro /= _propias.size()
	for arm in _propias:
		var off := arm.nave.global_position - centro
		off.y = 0.0
		var d: Vector3 = p + off
		d.y = arm.nave.global_position.y
		_rumbo[arm.nave].destino = d


func enemigo_abre_fuego() -> void:
	for e in _enemigas:
		var mejor: Node3D = null
		var mejor_d := INF
		for p in _propias:
			var d := e.nave.global_position.distance_to(p.nave.global_position)
			if not e.linea_libre_a(p.nave):
				d += 1e6
			if d < mejor_d:
				mejor_d = d
				mejor = p.nave
		e.objetivo = mejor
		e.orientar = true
		e.fuego_libre = not e.fuego_libre


## El grupo a campo abierto cruza hacia el norte: hace ruido y el sonar lo
## marca en cada barrido aunque no se vea.
func enemigo_avanza() -> void:
	for e in _enemigas.slice(0, 2):
		var d: Vector3 = _rumbo[e.nave].destino
		_rumbo[e.nave].destino = d + Vector3(-150, 0, -700) if d.z > -100.0 else e.nave.global_position + Vector3(150, 0, 700)


func lanzar_bengala(p: Vector3) -> void:
	var desde := _propias[0].centro_global()
	var mejor := INF
	for arm in _propias:
		var d := arm.nave.global_position.distance_to(p)
		if d < mejor:
			mejor = d
			desde = arm.centro_global()
	var destino := p
	destino.y = maxf(p.y, 0.0) + 60.0
	Bengala.lanzar(self, desde, destino, BENGALA)


func _aliento() -> void:
	var crisol := _propias[0]
	if crisol.estado_aliento == ArmamentoNave.EstadoAliento.CARGANDO:
		crisol.cancelar_aliento()
		return
	if crisol.objetivo:
		crisol.orientar = true
		crisol.cargar_aliento(ArmamentoNave.centro_global_de(crisol.objetivo))


func _punto_bajo_raton(pos: Vector2) -> Variant:
	var origen := _camara.project_ray_origin(pos)
	var dir := _camara.project_ray_normal(pos)
	if dir.y > -0.01:
		return null
	return origen + dir * ((30.0 - origen.y) / dir.y)


func _aplicar_zoom() -> void:
	_camara.position = Vector3(0, 0, _distancia)


func _actualizar_texto() -> void:
	var p := vision.perfil
	var vistos := _enemigas.filter(func(e): return vision.visibilidad_de(e.nave) > 0.5).size()
	_texto.text = "%s — %s\nEnemigos a la vista: %d de %d   Fuego libre: %s   Niebla: %s   Realce: %s\n\n1 Couch General · 2 Comandante · 3 Abisal · clic derecho mover · Espacio fuego · X el enemigo dispara · M el enemigo se mueve · B bengala · A Aliento · N niebla · L realce · O sin círculos de luz (Abisal) · C recuadros · H texto" % [
		p.nombre, p.descripcion, vistos, _enemigas.size(), "sí" if _fuego else "no",
		"sí" if vision.activa else "no", "sin círculos" if vision.sin_circulos else ("sí" if p.realce_lectura > 0.0 else "no")]


# --- Medición de tirones --------------------------------------------------------------

## Cada fotograma de más de 50 ms se apunta con el paso de la secuencia y cuántos
## shaders compiló el motor en ese fotograma (la causa típica de tirones).
func _medir(delta: float) -> void:
	var total := 0
	for m in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH,
			Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW,
			Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		total += int(Performance.get_monitor(m))
	var nuevas := total - _compilaciones
	_compilaciones = total
	if delta > 0.05:
		_tirones.append("%5.0f ms  compilaciones %3d  tras: %s" % [delta * 1000.0, nuevas, _paso])


# --- Capturas ---------------------------------------------------------------------

func _esperar(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _foto(carpeta: String, nombre: String) -> void:
	_paso = nombre
	if _midiendo:
		await get_tree().process_frame
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(carpeta.path_join(nombre + ".png"))
	print("Captura: ", nombre)


func _vista(centro: Vector3, distancia: float, inclinacion: float) -> void:
	_pivote.position = centro
	_distancia = distancia
	_brazo.rotation.x = deg_to_rad(inclinacion)
	_aplicar_zoom()


func _capturar(carpeta: String) -> void:
	if carpeta != "":
		DirAccess.make_dir_recursive_absolute(carpeta)
	_texto.visible = false
	var nombres := ["couch", "comandante", "abisal"]
	await _esperar(1.0)
	# 1. Cada nivel desde la cámara estratégica, con y sin niebla.
	_vista(Vector3(-900, 0, 0), 1900.0, -60.0)
	vision.activa = false
	await _esperar(0.6)
	await _foto(carpeta, "00_sin_niebla")
	vision.activa = true
	for i in 3:
		poner_nivel(i)
		await _esperar(1.5)
		await _foto(carpeta, "%02d_%s" % [i + 1, nombres[i]])
	# 2. Abisal sin y con realce de lectura, de cerca.
	_vista(Vector3(-1150, 0, 40), 800.0, -45.0)
	poner_nivel(2)
	vision.perfil.realce_lectura = 0.0
	await _esperar(1.0)
	await _foto(carpeta, "04_abisal_sin_realce")
	vision.perfil.realce_lectura = PERFILES[2].realce_lectura
	await _esperar(0.3)
	await _foto(carpeta, "05_abisal_con_realce")
	# 3. Abisal: el enemigo dispara desde la oscuridad y sus fogonazos lo delatan.
	enemigo_abre_fuego()
	# La foto, en el momento en que un fogonazo deja ver al que dispara.
	var espera := 0.0
	while espera < 10.0 and _enemigas.all(func(e): return vision.visibilidad_de(e.nave) < 0.8):
		await get_tree().process_frame
		espera += get_process_delta_time()
	await _foto(carpeta, "06_abisal_fogonazos_delatan")
	enemigo_abre_fuego()
	# 4. Abisal: una bengala sobre el grupo enemigo.
	await _esperar(2.0)
	lanzar_bengala(Vector3(-800, 30, 180))
	# Vuela a 30 m/s unos 500 m antes de encenderse.
	await _esperar(20.0)
	await _foto(carpeta, "07_abisal_bengala")
	# 5. Abisal: el grupo enemigo se mueve en la oscuridad. El sonar lo oye en
	# cada barrido y deja su estela de puntos; la onda sale de todas tus naves.
	_vista(Vector3(-1100, 0, -100), 1500.0, -60.0)
	enemigo_avanza()
	await _esperar(9.5)
	# Se olvida a quién se vio con la bengala (ya apagada): así se ven los
	# contactos sin identificar, como saldrían en una partida nueva.
	vision.identificadas.clear()
	while vision._t_barrido < 0.5:
		await get_tree().process_frame
	await _foto(carpeta, "10_abisal_onda_sonar")
	await _esperar(4.0)
	await _foto(carpeta, "11_abisal_contactos_sonar")
	for e in _enemigas.slice(0, 2):
		_rumbo[e.nave].destino = e.nave.global_position
	# 6. Comandante: la flota sube junto a la cresta oeste y la cresta tapa al
	# grupo del valle, que en Couch General sí se ve.
	poner_nivel(1)
	for arm in _propias:
		arm.nave.global_position += Vector3(150, 0, -560)
		_rumbo[arm.nave].destino = arm.nave.global_position
	_vista(Vector3(-1000, 0, -450), 1700.0, -65.0)
	await _esperar(2.0)
	await _foto(carpeta, "08_comandante_cresta_tapa")
	poner_nivel(0)
	await _esperar(1.5)
	await _foto(carpeta, "09_couch_misma_posicion")
	if _midiendo:
		print("Tirones (fotogramas de más de 50 ms): %d" % _tirones.size())
		for t in _tirones:
			print("  ", t)
	get_tree().quit()
