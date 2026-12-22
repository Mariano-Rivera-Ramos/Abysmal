## Polígono de tiro de la Forja de Batis: las tres naves disparan a una línea
## de blancos para ver y ajustar los ataques.
##
## Teclas:
##   1 Ascua · 2 Martillo · 3 Crisol · 4 las tres      quién dispara
##   Tab   siguiente blanco          Espacio  fuego libre de torretas
##   O     orientar hacia el blanco  T        torpedos (gira y lanza)
##   A     cargar / cancelar el Aliento de Batis (Crisol)
##   X     los blancos lanzan torpedos (prueba de la antiproximidad)
##   P     purgar las torretas       D        distancia de los blancos
##   V     vista siguiente           R        reiniciar esperas
##   Y     arcos de tiro de las elegidas sí / no (con las tres, solo la zona)
##   Ratón: botón derecho gira la cámara, rueda acerca y aleja.
##
## Con "--capturas=<carpeta>" en la línea de órdenes, hace una secuencia fija y
## guarda capturas PNG en esa carpeta (ver _secuencia_capturas). Añade
## --solo-antiprox para sacar solo la luz de la antiproximidad, con y sin ella.
extends Node3D

const DISENOS := [
	preload("res://datos/cascos/forja/diseno_ascua.tres"),
	preload("res://datos/cascos/forja/diseno_martillo.tres"),
	preload("res://datos/cascos/forja/diseno_crisol.tres"),
]
const NOMBRES := ["Ascua", "Martillo", "Crisol"]
## Grados por segundo de giro (biblia: media vuelta en 2 / 4,5 / 15 s).
const GIROS := [90.0, 40.0, 12.0]
const DISTANCIAS := [300.0, 500.0, 750.0]
const AFIN_BLANCOS := preload("res://datos/afinaciones/zafiro_hielo.tres")

var _tiradores: Array[ArmamentoNave] = []
var _blancos: Array[ArmamentoNave] = []
var _sel := 1
var _i_blanco := 0
var _i_distancia := 1
var _registro: Array[String] = []
var _vista := 0
var _arcos := true
var _foco := Vector3.ZERO
var _yaw := 0.6
var _pitch := -0.35
var _dist_cam := 260.0
## Nodo que sigue la cámara en la vista 4 (capturas: un torpedo).
var _seguido: Node3D
@onready var _camara: Camera3D = $Camara
@onready var _texto: Label = $Interfaz/Texto


func _ready() -> void:
	ArmamentoNave.fuego_amigo = true
	# Los blancos aguantan todo: aquí se miran los disparos.
	ArmamentoNave.naves_hundibles = false
	var xs := [-110.0, 0.0, 160.0]
	for i in 3:
		var n: Node3D = DISENOS[i].casco.modelo.instantiate()
		n.name = NOMBRES[i]
		add_child(n)
		n.position = Vector3(xs[i], 0.0, 0.0)
		var arm := ArmamentoNave.montar(n, DISENOS[i], 0)
		arm.giro_grados_s = GIROS[i]
		arm.impacto.connect(_al_impacto.bind(n.name))
		_tiradores.append(arm)
	for i in 3:
		var n: Node3D = DISENOS[1].casco.modelo.instantiate()
		n.name = "Blanco %d" % (i + 1)
		add_child(n)
		var arm := ArmamentoNave.montar(n, DISENOS[1], 1, AFIN_BLANCOS)
		arm.giro_grados_s = GIROS[1]
		arm.impacto.connect(_al_impacto.bind(n.name))
		_blancos.append(arm)
	_colocar_blancos()
	_elegir_blanco()
	_aplicar_vista()
	var arg := _argumento("--capturas=")
	if arg != "":
		_secuencia_capturas(arg)


func _exit_tree() -> void:
	ArmamentoNave.naves_hundibles = true


func _argumento(prefijo: String) -> String:
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with(prefijo):
			return a.substr(prefijo.length())
	return ""


## Los blancos en abanico delante de los tiradores, mirándolos.
func _colocar_blancos() -> void:
	var d: float = DISTANCIAS[_i_distancia]
	var offsets := [Vector3(-140.0, 0.0, 40.0), Vector3(20.0, 0.0, 0.0), Vector3(190.0, 0.0, -60.0)]
	for i in _blancos.size():
		var n := _blancos[i].nave
		n.position = Vector3(0.0, 0.0, -d) + offsets[i]
		n.rotation = Vector3(0.0, PI + (i - 1) * 0.5, 0.0)
		_blancos[i].dano_recibido = 0.0


func _seleccion() -> Array[ArmamentoNave]:
	if _sel == 3:
		return _tiradores
	return [_tiradores[_sel]]


func _elegir_blanco() -> void:
	for t in _tiradores:
		t.objetivo = _blancos[_i_blanco].nave
	for b in _blancos:
		b.objetivo = _tiradores[mini(_sel, 2)].nave


func _al_impacto(blanco: Node3D, dano: float, distancia: float, arma: String, tirador: String) -> void:
	_registro.push_front("%s → %s: %s %.0f (%.0f m)" % [tirador, blanco.name, arma, dano, distancia])
	if _registro.size() > 9:
		_registro.resize(9)


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_yaw -= evento.relative.x * 0.005
		_pitch = clampf(_pitch - evento.relative.y * 0.005, -1.45, 0.3)
		_vista = -1
	elif evento is InputEventMouseButton and evento.pressed:
		if evento.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist_cam = maxf(_dist_cam * 0.9, 15.0)
		elif evento.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist_cam = minf(_dist_cam * 1.1, 3000.0)
	if not (evento is InputEventKey and evento.pressed and not evento.echo):
		return
	match evento.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			_sel = evento.keycode - KEY_1
			_elegir_blanco()
		KEY_TAB:
			_i_blanco = (_i_blanco + 1) % _blancos.size()
			_elegir_blanco()
		KEY_SPACE:
			var activo := not _seleccion()[0].fuego_libre
			for t in _seleccion():
				t.fuego_libre = activo
		KEY_O:
			var activo := not _seleccion()[0].orientar
			for t in _seleccion():
				t.orientar = activo
		KEY_T:
			for t in _seleccion():
				t.lanzar_torpedos_al_apuntar()
		KEY_A:
			_aliento()
		KEY_X:
			for b in _blancos:
				b.objetivo = _tiradores[mini(_sel, 2)].nave
				b.lanzar_torpedos_al_apuntar()
		KEY_P:
			for t in _seleccion():
				t.purgar()
		KEY_D:
			_i_distancia = (_i_distancia + 1) % DISTANCIAS.size()
			_colocar_blancos()
		KEY_V:
			_vista = (maxi(_vista, 0) + 1) % 4
			_aplicar_vista()
		KEY_R:
			for t in _tiradores + _blancos:
				t.reiniciar_esperas()
		KEY_Y:
			_arcos = not _arcos


func _aliento() -> void:
	var crisol := _tiradores[2]
	if crisol.estado_aliento == ArmamentoNave.EstadoAliento.CARGANDO:
		crisol.cancelar_aliento()
	else:
		crisol.orientar = true
		crisol.cargar_aliento(ArmamentoNave.centro_global_de(_blancos[_i_blanco].nave))


## 0 tiradores · 1 blanco de cerca · 2 estratégica · 3 de lado
func _aplicar_vista() -> void:
	match _vista:
		0:
			_yaw = 0.5
			_pitch = -0.3
			_dist_cam = 320.0
		1:
			_yaw = 0.9
			_pitch = -0.25
			_dist_cam = 170.0
		2:
			_yaw = 0.0
			_pitch = -1.35
			_dist_cam = DISTANCIAS[_i_distancia] * 1.6
		3:
			_yaw = PI * 0.5
			_pitch = -0.12
			_dist_cam = DISTANCIAS[_i_distancia] * 0.9


func _process(_delta: float) -> void:
	match _vista:
		0:
			_foco = _foco.lerp(_tiradores[mini(_sel, 2)].centro_global(), 0.1)
		1:
			_foco = _foco.lerp(_blancos[_i_blanco].centro_global(), 0.1)
		2, 3:
			_foco = _foco.lerp(Vector3(20.0, 0.0, -DISTANCIAS[_i_distancia] * 0.5), 0.1)
		4:
			if is_instance_valid(_seguido):
				_foco = _seguido.global_position
	var dir := Vector3(sin(_yaw) * cos(_pitch), -sin(_pitch), cos(_yaw) * cos(_pitch))
	_camara.global_position = _foco + dir * _dist_cam
	_camara.look_at(_foco, Vector3.UP)
	_texto.text = _hud()
	for t in _tiradores:
		ArcosTiro.mostrar(t, _arcos and t in _seleccion(), _sel < 3)


func _hud() -> String:
	var lineas: Array[String] = []
	var quien: String = "las tres" if _sel == 3 else NOMBRES[_sel]
	lineas.append("Dispara: %s   Blanco: %s a %d m   Fuego libre: %s   Orientar: %s" % [
		quien, _blancos[_i_blanco].nave.name, int(DISTANCIAS[_i_distancia]),
		"sí" if _seleccion()[0].fuego_libre else "no", "sí" if _seleccion()[0].orientar else "no"])
	for t in _tiradores:
		var purga := t.torretas.filter(func(x): return x.purga > 0.0).size()
		var linea := "%s: torpedos listos %d/%d   derribados %d   daño recibido %.0f" % [t.nave.name, t.torpedos_listos(), t.tubos.size(), t.torpedos_derribados, t.dano_recibido]
		if purga > 0:
			linea += "   purgando %d torreta(s)" % purga
		if t.estado_aliento != ArmamentoNave.EstadoAliento.SIN_ALIENTO:
			var estado: String = ["", "listo", "CARGANDO", "APAGÓN", "espera"][t.estado_aliento]
			linea += "   Aliento: %s" % estado
			if t.estado_aliento > ArmamentoNave.EstadoAliento.LISTO:
				linea += " %.0f s" % t.segundos_aliento()
		lineas.append(linea)
	var danos := _blancos.map(func(b): return "%s %.0f" % [b.nave.name, b.dano_recibido])
	lineas.append("Daño recibido: " + ", ".join(danos))
	lineas.append("")
	lineas.append_array(_registro)
	lineas.append("")
	lineas.append("1-4 quién · Tab blanco · Espacio fuego · O orientar · T torpedos · A Aliento · X torpedos enemigos · P purga · D distancia · V vista · R esperas · Y arcos")
	return "\n".join(lineas)


# --- Capturas automáticas --------------------------------------------------------

func _captura(carpeta: String, nombre: String) -> void:
	if DisplayServer.get_name() == "headless":
		print("Captura (sin imagen): ", nombre, "  daño: ", _blancos.map(func(b): return roundi(b.dano_recibido)))
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(carpeta.path_join(nombre + ".png"))
	print("Captura: ", nombre)


func _esperar(segundos: float) -> void:
	await get_tree().create_timer(segundos).timeout


## Espera a que un disparo dé en un casco, para que la captura lo enseñe.
func _hasta_impacto() -> void:
	while not (await get_tree().node_added) is ImpactoCasco:
		pass


## Espera a que dispare una antiproximidad y devuelve su fogonazo.
func _hasta_antiprox() -> Destello:
	while true:
		var d := (await get_tree().node_added) as Destello
		if d and d.sin_luz:
			return d
	return null


## Congela tres fogonazos de la antiproximidad del Martillo de cerca y saca cada
## uno con su luz y sin ella: duran 0,12 s y en una foto suelta no se ven.
func _capturas_antiprox(carpeta: String) -> void:
	_sel = 1
	_arcos = false
	for b in _blancos:
		b.reiniciar_esperas()
		b.objetivo = _tiradores[1].nave
		b.lanzar_torpedos_al_apuntar()
	for i in 3:
		var d := await _hasta_antiprox()
		# La señal llega antes del _process: con dos, el destello ya ha corrido.
		await get_tree().process_frame
		await get_tree().process_frame
		get_tree().paused = true
		# La cámara al costado de la boca, algo de lado para ver la chapa.
		var fuera := d.global_position - _tiradores[1].centro_global()
		_yaw = atan2(fuera.x, fuera.z) + 0.5
		_pitch = -0.45
		_dist_cam = 55.0
		_vista = 5
		_foco = d.global_position
		_process(0.0)
		var luz: LuzCorta
		for l in _tiradores[1]._luces_costado:
			if l and l.visible and (luz == null or l._t < luz._t):
				luz = l
		if luz == null:
			print("Antiproximidad: ninguna luz encendida")
			get_tree().paused = false
			continue
		print("Antiproximidad: luz de energía %.1f y alcance %.0f m" % [luz.light_energy, luz.omni_range])
		var fotos: Array[Image] = []
		for con_luz: bool in [true, false]:
			luz.visible = con_luz
			await get_tree().process_frame
			await get_tree().process_frame
			await _captura(carpeta, "antiprox_%d_%s" % [i + 1, "con_luz" if con_luz else "sin_luz"])
			fotos.append(get_viewport().get_texture().get_image())
		_medir_luz(fotos[0], fotos[1])
		get_tree().paused = false
		await _esperar(0.4)


## Cuánto cambia la foto con la luz: parte de la pantalla que se nota más clara
## y cuánta queda quemada en blanco.
func _medir_luz(con: Image, sin: Image) -> void:
	con.resize(320, 180)
	sin.resize(320, 180)
	var claros := 0
	var quemados := 0
	var mayor := 0.0
	for y in 180:
		for x in 320:
			var l := con.get_pixel(x, y).get_luminance()
			var mas := l - sin.get_pixel(x, y).get_luminance()
			mayor = maxf(mayor, mas)
			claros += int(mas > 0.03)
			quemados += int(l > 0.97)
	print("Antiproximidad: %.1f %% de la pantalla más clara (hasta +%.2f), %.2f %% quemada" % [claros / 576.0, mayor, quemados / 576.0])


func _secuencia_capturas(carpeta: String) -> void:
	DirAccess.make_dir_recursive_absolute(carpeta)
	$Interfaz.visible = false
	if "--solo-antiprox" in OS.get_cmdline_user_args():
		await _esperar(0.5)
		await _capturas_antiprox(carpeta)
		get_tree().quit()
		return
	await _esperar(0.5)
	# 1. Martillo disparando ráfagas al blanco central (vista del tirador).
	_sel = 1
	_i_blanco = 1
	_elegir_blanco()
	_tiradores[1].orientar = true
	_tiradores[1].fuego_libre = true
	_vista = 0
	_aplicar_vista()
	_dist_cam = 110.0
	await _esperar(4.0)
	await _captura(carpeta, "01_rafagas_martillo")
	await _esperar(1.1)
	await _captura(carpeta, "02_rafagas_trazo")
	# 2. Impactos vistos desde el blanco.
	_vista = 1
	_aplicar_vista()
	_dist_cam = 120.0
	await _esperar(2.0)
	await _hasta_impacto()
	await _esperar(0.1)
	await _captura(carpeta, "03_impactos")
	await _esperar(0.3)
	await _captura(carpeta, "03b_impactos_vapor")
	await _esperar(1.3)
	await _hasta_impacto()
	await _esperar(0.45)
	await _captura(carpeta, "04_impactos_b")
	_tiradores[1].fuego_libre = false
	# 3. Las tres naves en fuego libre, vista estratégica.
	_sel = 3
	for t in _tiradores:
		t.fuego_libre = true
		t.orientar = true
	_vista = 2
	_aplicar_vista()
	await _esperar(5.0)
	await _captura(carpeta, "05_estrategica_fuego")
	for t in _tiradores:
		t.fuego_libre = false
	await _esperar(3.0)
	# 4. Torpedos del Martillo.
	_sel = 1
	_tiradores[1].lanzar_torpedos_al_apuntar()
	await _esperar(1.5)
	for t in get_tree().get_nodes_in_group(Torpedo.GRUPO):
		_seguido = t
	_vista = 4
	_yaw = 2.2
	_pitch = -0.25
	_dist_cam = 30.0
	await _esperar(2.0)
	await _captura(carpeta, "06_torpedos_estela")
	_vista = 1
	_aplicar_vista()
	_dist_cam = 220.0
	while is_instance_valid(_seguido) and _seguido.is_in_group(Torpedo.GRUPO):
		await get_tree().process_frame
	await _esperar(0.15)
	await _captura(carpeta, "07_torpedo_impacto")
	await _esperar(0.9)
	await _captura(carpeta, "07b_torpedo_burbuja")
	# 5. Antiproximidad: los blancos lanzan contra el Martillo.
	for b in _blancos:
		b.reiniciar_esperas()
		b.objetivo = _tiradores[1].nave
		b.lanzar_torpedos_al_apuntar()
	_vista = 0
	_aplicar_vista()
	_dist_cam = 170.0
	await _esperar(7.0)
	await _captura(carpeta, "08_antiproximidad")
	await _esperar(0.8)
	await _captura(carpeta, "09_antiproximidad_b")
	await _esperar(4.0)
	# 6. Purga del Martillo.
	_tiradores[1].purgar()
	_dist_cam = 120.0
	await _esperar(3.0)
	await _captura(carpeta, "10_purga")
	# 7. Aliento de Batis.
	_sel = 2
	_i_blanco = 1
	_elegir_blanco()
	_aliento()
	_vista = 0
	_aplicar_vista()
	_yaw = -2.6
	_pitch = -0.2
	_dist_cam = 240.0
	await _esperar(8.0)
	await _captura(carpeta, "11_aliento_carga_mitad")
	await _esperar(6.6)
	await _captura(carpeta, "12_aliento_carga_final")
	_vista = 3
	_aplicar_vista()
	await _esperar(1.2)
	await _captura(carpeta, "13_aliento_rayo")
	await _esperar(1.05)
	await _captura(carpeta, "14_aliento_colapso")
	await _esperar(0.5)
	await _captura(carpeta, "15_aliento_explosion")
	await _esperar(1.8)
	await _captura(carpeta, "16_aliento_bola_ilumina")
	_vista = 0
	_aplicar_vista()
	_yaw = -2.6
	_pitch = -0.2
	_dist_cam = 240.0
	await _esperar(0.5)
	await _captura(carpeta, "17_crisol_apagon")
	print("Capturas terminadas. Daño: ", _blancos.map(func(b): return b.dano_recibido))
	print("Torpedos derribados por el Martillo: ", _tiradores[1].torpedos_derribados)
	for l in _registro:
		print("  ", l)
	get_tree().quit()
