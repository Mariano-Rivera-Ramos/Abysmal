## Escena de demostración: un recorrido guiado por lo que ya funciona, para
## enseñar el juego. Junta todas las pruebas (hereda de prueba_ataque_arca.gd,
## que a su vez hereda del movimiento), así que en cualquier momento se puede
## tomar el mando con las mismas teclas.
##
## Capítulos (avanzan solos; Intro salta al siguiente):
##   0  Portada            la flota a oscuras y el principio rector
##   1  La Forja de Batis  Ascua, Martillo y Crisol de cerca, y los estados de las gemas
##   2  Formaciones        Escolta, Cuña, Línea, Columna y Despliegue
##   3  Rutas y cola       tres órdenes encadenadas con Mayús; el camino de cada nave
##   4  Niebla y sonar     Couch General, Comandante y Abisal (de fácil a difícil); la bengala
##   5  Ataque al Arca     fuego libre, el Arca responde, torpedos y antiproximidad, Aliento de Batis
##   6  Juego libre        todas las teclas de prueba_ataque_arca
##
## Teclas del recorrido:
##   Intro      capítulo siguiente      Retroceso  capítulo anterior
##   M          parar / seguir el avance automático
##   Fin        ir al juego libre       K          ocultar el texto del recorrido
## Mover la cámara (WASD, flechas, rueda, botón central o los dos botones a la vez) suelta la cámara automática.
##
## Capturas: godot --path . res://escenas/demostracion.tscn -- --capturas=<carpeta>
extends "res://escenas/prueba_ataque_arca.gd"

const APAGADA := preload("res://datos/estados_gema/apagada.tres")
const FUNCIONANDO := preload("res://datos/estados_gema/funcionando.tres")
const SOBRECARGADA := preload("res://datos/estados_gema/sobrecargada.tres")
const DANADA := preload("res://datos/estados_gema/danada.tres")

const TITULOS := [
	"Abysmal",
	"La flota de la Forja de Batis",
	"Formaciones",
	"Rutas y órdenes en cola",
	"Niebla de guerra y sonar",
	"Ataque al Arca enemiga",
	"Juego libre",
]
## Desde donde la flota ataca al Arca (a unos 450 m, al oeste).
const PUESTO_ATAQUE := Vector3(-1210, 0, 160)
## Las tres órdenes encadenadas del capítulo de rutas; la última deja a la flota
## en el puesto de ataque.
const TRAMOS := [Vector3(-1450, 0, -380), Vector3(-1100, 0, -300), PUESTO_ATAQUE]
## Velocidad del tiempo mientras la flota marcha (el Crisol va a 10 m/s).
const ACELERADO := 4.0

var _cap := -1
## Cada capítulo comprueba este número tras cada espera: si cambió, el
## capítulo se abandonó y deja de dar órdenes.
var _gen := 0
var _auto := true
## Patrulla del Arca enemiga en el juego libre: se mueve, así que hace ruido y
## el sonar deja su rastro aunque no le dispares.
var _patrulla: Tween
const CENTRO_PATRULLA := POS_ARCA + Vector3(-80, 0, 0)
## Martillo enemigo quieto al costado del Arca enemiga, del lado contrario al
## rombo de la patrulla para que el Arca no choque con él al moverse.
const SEPARACION_MARTILLO := 170.0
var martillo_enemigo: ArmamentoNave
var _carpeta := ""

var _panel: PanelContainer
var _titulo: Label
var _cuerpo: Label
var _pie: Label

## Cámara automática: hacia dónde va y a quién sigue.
var _cam_activa := true
var _cam_centro := Vector3.ZERO
var _cam_dist := 1400.0
var _cam_incl := -55.0
var _seguir: Variant = null
var _orbita := 0.0


func _ready() -> void:
	super()
	_crear_interfaz()
	_luz.visible = true
	if _carpeta.is_empty():
		ir_a(0)


## Además del Arca, un Martillo enemigo que no se mueve, a su lado, con el
## mismo rumbo y la misma afinación (zafiro). No dispara: está de escolta.
func _crear_arca() -> void:
	super()
	if not is_instance_valid(martillo_enemigo) or martillo_enemigo.esta_hundida:
		_crear_martillo_escolta()


func _crear_martillo_escolta() -> void:
	var n: Node3D = MARTILLO.casco.modelo.instantiate()
	n.name = "Martillo enemigo"
	add_child(n)
	n.rotation.y = arca.nave.rotation.y
	# Al costado de babor del Arca (su -X local), lejos del rombo de la patrulla.
	var costado := -arca.nave.global_transform.basis.x
	n.global_position = Vector3(POS_ARCA.x, PLANO, POS_ARCA.z) + costado * SEPARACION_MARTILLO
	martillo_enemigo = ArmamentoNave.montar(n, MARTILLO, 1, ZAFIRO)
	martillo_enemigo.giro_grados_s = 0.0
	martillo_enemigo.impacto.connect(_al_impacto.bind(n.name))
	martillo_enemigo.hundida.connect(_al_hundirse_enemiga)
	# Motor sin proceso, como el del Arca: solo para que la flota lo rodee.
	var m := MotorNave.montar(n, MARTILLO.casco)
	m.parar()
	m.process_mode = Node.PROCESS_MODE_DISABLED


## Las naves solo se hunden en el juego libre: el recorrido las necesita
## enteras. Cada capítulo repone las que falten y empieza sin daño.
func _reponer_naves() -> void:
	ArmamentoNave.naves_hundibles = _cap == TITULOS.size() - 1
	var sin_arca := arca.esta_hundida
	var sin_martillo := martillo_enemigo.esta_hundida
	Hundimiento.limpiar(self, 1)
	if sin_arca:
		_crear_arca()
	elif sin_martillo:
		_crear_martillo_escolta()
	if motores.size() < _cuantas(_tamano):
		crear_flota(_tamano)
	arca.dano_recibido = 0.0
	martillo_enemigo.dano_recibido = 0.0
	for m in motores:
		ArmamentoNave.de(m.nave).dano_recibido = 0.0


## R en el juego libre también repone el Martillo de escolta.
func _reponer_arca() -> void:
	_parar_patrulla()
	_reponer_naves()
	if _cap == TITULOS.size() - 1:
		_patrullar()


func _al_hundirse_enemiga(n: Node3D) -> void:
	super(n)
	if n == arca.nave and _patrulla:
		_patrulla.kill()
		_patrulla = null


func _exit_tree() -> void:
	ArmamentoNave.naves_hundibles = true


func _crear_interfaz() -> void:
	_panel = PanelContainer.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.0, 0.02, 0.04, 0.72)
	estilo.border_color = Color(1.0, 0.45, 0.2, 0.6)
	estilo.border_width_top = 2
	estilo.content_margin_left = 28
	estilo.content_margin_right = 28
	estilo.content_margin_top = 14
	estilo.content_margin_bottom = 16
	_panel.add_theme_stylebox_override("panel", estilo)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -560
	_panel.offset_right = 560
	_panel.offset_top = -190
	_panel.offset_bottom = -40
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var caja := VBoxContainer.new()
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.add_theme_constant_override("separation", 6)
	_panel.add_child(caja)
	_titulo = Label.new()
	_titulo.add_theme_font_size_override("font_size", 30)
	_titulo.add_theme_color_override("font_color", Color(1.0, 0.62, 0.35))
	caja.add_child(_titulo)
	_cuerpo = Label.new()
	_cuerpo.add_theme_font_size_override("font_size", 18)
	_cuerpo.add_theme_color_override("font_color", Color(0.8, 0.9, 0.95))
	_cuerpo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cuerpo.custom_minimum_size.x = 1060
	caja.add_child(_cuerpo)
	$Interfaz.add_child(_panel)
	_pie = Label.new()
	_pie.add_theme_font_size_override("font_size", 14)
	_pie.add_theme_color_override("font_color", Color(0.6, 0.7, 0.75))
	_pie.add_theme_color_override("font_outline_color", Color.BLACK)
	_pie.add_theme_constant_override("outline_size", 4)
	_pie.anchor_left = 1.0
	_pie.anchor_right = 1.0
	_pie.anchor_top = 1.0
	_pie.anchor_bottom = 1.0
	_pie.offset_left = -900
	_pie.offset_right = -20
	_pie.offset_top = -30
	_pie.offset_bottom = -8
	_pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pie.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Interfaz.add_child(_pie)


func _rotulo(cuerpo: String) -> void:
	_titulo.text = TITULOS[_cap]
	_cuerpo.text = cuerpo


# --- Capítulos -----------------------------------------------------------------------

func ir_a(i: int) -> void:
	i = clampi(i, 0, TITULOS.size() - 1)
	_gen += 1
	_cap = i
	_preparar_capitulo()
	_correr(i, _gen)


func _correr(i: int, id: int) -> void:
	match i:
		0: await _portada(id)
		1: await _forja(id)
		2: await _formaciones(id)
		3: await _rutas(id)
		4: await _niebla(id)
		5: await _ataque(id)
		6: await _libre(id)
	if id != _gen or i >= TITULOS.size() - 1:
		return
	if not await _pausa(2.0, id):
		return
	while not _auto:
		if not await _pausa(0.25, id):
			return
	ir_a(i + 1)


## Deja todo como al empezar un capítulo, venga de donde venga.
func _preparar_capitulo() -> void:
	Engine.time_scale = 1.0
	_seguir = null
	_orbita = 0.0
	_cam_activa = true
	_parar_patrulla()
	_reponer_naves()
	seleccion = motores.duplicate()
	arca.fuego_libre = false
	# Las órdenes de ataque y el disparo automático, solo en el juego libre.
	soltar_objetivo(motores)
	_automaticas.clear()
	_alto_fuego.clear()
	disparo_automatico = _cap == TITULOS.size() - 1
	for m in motores:
		var arm := ArmamentoNave.de(m.nave)
		arm.fuego_libre = false
		arm.orientar = false
		if arm.estado_aliento == ArmamentoNave.EstadoAliento.CARGANDO:
			arm.cancelar_aliento()
		if arm.estado_aliento != ArmamentoNave.EstadoAliento.APAGON:
			AplicadorGemas.aplicar_a_todas(m.nave, arm.afinacion, FUNCIONANDO)
	_texto.visible = false
	_panel.visible = true
	marcas.visible = true
	_lineas.visible = true


## Espera en tiempo real (no le afecta acelerar el tiempo). Devuelve false si
## el capítulo se abandonó mientras tanto.
func _pausa(s: float, id: int) -> bool:
	await get_tree().create_timer(s, true, false, true).timeout
	return id == _gen


func _foto_si(nombre: String) -> void:
	if not _carpeta.is_empty():
		await _foto(_carpeta, nombre)


func _encuadrar(centro: Vector3, distancia: float, inclinacion: float, seguir: Variant = null, orbita := 0.0) -> void:
	_cam_activa = true
	_cam_centro = centro
	_cam_dist = distancia
	_cam_incl = inclinacion
	_seguir = seguir
	_orbita = orbita


func _niebla_en(nivel: int, activa: bool, luz: bool) -> void:
	poner_nivel(nivel)
	vision.activa = activa
	_luz.visible = luz


func _motor_de(diseno: DisenoNave) -> MotorNave:
	for m in motores:
		if ArmamentoNave.de(m.nave).diseno == diseno:
			return m
	return motores[0]


func _crisol() -> MotorNave:
	return _motor_de(CRISOL)


## Si la flota está lejos de `punto`, la pone ahí en formación (por si se
## saltaron capítulos); si ya está cerca, solo la vuelve a formar.
func _flota_en(punto: Vector3, rumbo: float) -> void:
	var c := _centro_flota()
	var lejos := MotorNave.distancia_plana(c, punto) > 250.0
	for g in grupos.duplicate():
		grupos.erase(g)
		g.queue_free()
	for m in motores:
		if lejos:
			var p := m.nave.global_position - c
			m.nave.global_position = Vector3(punto.x + p.x, m.nave.global_position.y, punto.z + p.z)
			m.nave.rotation.y = rumbo
		m.parar()
	var g := _nuevo_grupo(motores)
	g.formar(motores, tipo, separacion)
	if lejos:
		var puestos := g.puestos_mundo()
		for i in g.motores.size():
			g.motores[i].nave.global_position = puestos[i]
			g.motores[i].nave.rotation.y = g.rumbo
			g.motores[i].parar()
	else:
		g.mover_a(punto, rumbo)


func _hacia_arca(desde: Vector3) -> float:
	var d := POS_ARCA - desde
	d.y = 0.0
	return MotorNave.rumbo_de(d)


# 0. Portada: la flota a oscuras; solo se ven sus gemas.
func _portada(id: int) -> void:
	_niebla_en(2, true, false)
	_rotulo("«La oscuridad no es ausencia de mundo. Es un mundo que todavía no puedes comprender».\n\nUn RTS de flotas submarinas en un océano alienígena: cazar en la oscuridad por recursos que te obligan a hacer ruido.")
	_encuadrar(_centro_flota(), 700.0, -25.0, _centro_flota, 0.06)
	if not await _pausa(1.5, id):
		return
	await _foto_si("00_portada")
	await _pausa(8.0, id)


# 1. Las tres naves de cerca y los estados de las gemas.
func _forja(id: int) -> void:
	_niebla_en(2, false, true)
	var fichas := [
		[ASCUA, "Ascua — escolta ligera (40 m/s). Explora con un ping reforzado de 1.300 m: la Forja no se esconde, así que delatarse le importa poco. Una torreta de bola mediana, dos tubos de torpedos y cuatro antiproximidad."],
		[MARTILLO, "Martillo — nave de línea (25 m/s), el grueso de la flota. Dos torretas dobles en la línea central, dos tubos de torpedos y seis antiproximidad por todo el costado."],
		[CRISOL, "Crisol — el Arca de la Forja (10 m/s). Proa ancha que acaba en la boca del Aliento de Batis, torreta triple delante de la torre y doble en la popa, diez antiproximidad. Sin torpedos."],
	]
	# De cerca, sin anillos, flechas ni recuadros: que se vea la nave.
	seleccion.clear()
	marcas.visible = false
	_lineas.visible = false
	for f in fichas:
		var m := _motor_de(f[0])
		_rotulo(f[1])
		_encuadrar(m.nave.global_position, maxf(m.radio * 2.6, 45.0), -16.0, m.nave, 0.22)
		if not await _pausa(2.5, id):
			return
		await _foto_si("01_%s" % String(f[0].casco.nombre).to_lower())
		if not await _pausa(4.5, id):
			return
	# Las gemas del Crisol: cada componente lleva la suya y cambia de estado.
	var crisol := _crisol()
	var arm := ArmamentoNave.de(crisol.nave)
	var estados := [
		[APAGADA, "Apagadas: sin energía, el casco se funde con la oscuridad."],
		[FUNCIONANDO, "Funcionando: cada componente tiene su propia gema; brillan y vibran cuando trabajan."],
		[SOBRECARGADA, "Sobrecargadas: más potencia y más luz. Se te ve más."],
		[DANADA, "Dañadas: parpadean y fallan."],
	]
	_encuadrar(crisol.nave.global_position, maxf(crisol.radio * 2.4, 60.0), -22.0, crisol.nave, 0.12)
	for e in estados:
		_rotulo("Gemas — " + e[1])
		AplicadorGemas.aplicar_a_todas(crisol.nave, arm.afinacion, e[0])
		if not await _pausa(1.5, id):
			return
		await _foto_si("01_gemas_%s" % String(e[0].resource_path.get_file().get_basename()))
		if not await _pausa(1.5, id):
			return
	AplicadorGemas.aplicar_a_todas(crisol.nave, arm.afinacion, FUNCIONANDO)
	seleccion = motores.duplicate()
	marcas.visible = true
	_lineas.visible = true


# 2. Las cinco formaciones, vistas desde arriba.
func _formaciones(id: int) -> void:
	_niebla_en(2, false, true)
	var textos := [
		"Escolta: el Arca en el centro y las escoltas en aspa a su alrededor.",
		"Cuña: punta adelante para entrar en contacto.",
		"Línea: todas de frente, para que todas las torretas lleguen.",
		"Columna: en fila, para pasar por los chasmos estrechos.",
		"Despliegue: abiertas, para cubrir más agua y no caer juntas.",
	]
	var antes := separacion
	separacion = 160.0
	Engine.time_scale = 2.0
	_encuadrar(_centro_flota(), 1150.0, -72.0, _centro_flota)
	for t in 5:
		_rotulo(textos[t] + "\nLas naves eligen su puesto por tamaño y se recolocan sin chocar (tiempo ×2).")
		poner_formacion(t as FormacionFlota.Tipo)
		if not await _pausa(6.0, id):
			return
		await _foto_si("02_%d_%s" % [t + 1, ["escolta", "cuna", "linea", "columna", "despliegue"][t]])
		if not await _pausa(1.0, id):
			return
	poner_formacion(FormacionFlota.Tipo.ESCOLTA)
	separacion = antes
	if not await _pausa(4.0, id):
		return
	Engine.time_scale = 1.0


# 3. Tres órdenes en cola: el camino de cada nave rodea la roca según su tamaño.
func _rutas(id: int) -> void:
	_niebla_en(2, false, true)
	_rotulo("Mayús + clic derecho encadena órdenes. Cada nave calcula su camino según el tamaño de su casco: el Crisol no cabe por donde pasa un Ascua. La formación marcha a la velocidad de la más lenta (tiempo ×%d)." % int(ACELERADO))
	if grupos.is_empty():
		_flota_en(_centro_flota(), MotorNave.rumbo_de(Vector3.RIGHT))
	ordenar(TRAMOS[0])
	ordenar(TRAMOS[1], NAN, true)
	ordenar(TRAMOS[2], _hacia_arca(TRAMOS[1]), true)
	var medio := (_centro_flota() + TRAMOS[0] + TRAMOS[1] + TRAMOS[2]) / 4.0
	_encuadrar(medio, 1500.0, -70.0)
	if not await _pausa(2.0, id):
		return
	await _foto_si("03_cola_tres_ordenes")
	Engine.time_scale = ACELERADO
	_encuadrar(medio, 1100.0, -62.0, _centro_flota)
	var t := 0.0
	var g: GrupoFlota = grupos.back()
	while t < 45.0 and (g.ocupado() or not g.cola.is_empty()):
		if not await _pausa(0.5, id):
			return
		t += 0.5
		if t == 10.0:
			await _foto_si("03_cola_en_marcha")
	Engine.time_scale = 1.0
	await _foto_si("03_cola_llega")
	await _pausa(1.0, id)


# 4. La niebla: lo que no alumbras no lo ves; el sonar marca dónde suena algo.
func _niebla(id: int) -> void:
	_flota_en(PUESTO_ATAQUE, _hacia_arca(PUESTO_ATAQUE))
	var medio := PUESTO_ATAQUE.lerp(POS_ARCA, 0.5)
	_niebla_en(0, true, false)
	_encuadrar(medio, 1250.0, -60.0)
	_rotulo("Couch General, el nivel más fácil: niebla clásica, como Age of Empires II. Cada nave ve en un radio de 700 m, el relieve no tapa y lo explorado queda en el mapa. El Arca enemiga, a 450 m, se ve.")
	if not await _pausa(5.0, id):
		return
	await _foto_si("04_couch")
	_niebla_en(1, true, false)
	_rotulo("Comandante: línea de visión, como Company of Heroes 3. Tus naves ven en línea recta hasta 354 m y las paredes, el relieve y las naves enemigas tapan la vista. El Arca, a 450 m, ya no se ve: hay que acercarse.")
	if not await _pausa(5.0, id):
		return
	await _foto_si("04_comandante")
	_niebla_en(2, true, false)
	# Couch ya lo identificó; en Abisal empieza sin identificar.
	# Se borra cuando el Arca ya se ha fundido en la oscuridad (tarda ~0,3 s),
	# o volvería a identificarse.
	if not await _pausa(1.0, id):
		return
	vision.identificadas.clear()
	vision.contactos.clear()
	# El Arca avanza despacio: el sonar la oye, sin identificar, y deja estela.
	var nave_arca := arca.nave
	var avance := -nave_arca.global_transform.basis.z
	avance = Vector3(avance.x, 0.0, avance.z).normalized()
	var paseo := create_tween()
	var puesto_arca := nave_arca.global_position
	paseo.tween_property(nave_arca, "global_position", puesto_arca + avance * 60.0, 9.0)
	_rotulo("Abisal, el más difícil: niebla total. El Arca enemiga está a 450 m y no se ve. Cada 2 s sale un barrido de sonar que marca dónde ha captado algo; los puntos se apagan en 10 s y su estela delata rumbo y velocidad.")
	if not await _pausa(6.0, id):
		paseo.kill()
		nave_arca.global_position = puesto_arca
		return
	await _foto_si("04_abisal")
	paseo.kill()
	# Vuelve a su puesto para la bengala y el ataque.
	create_tween().tween_property(nave_arca, "global_position", puesto_arca, 2.5)
	if not await _pausa(3.0, id):
		return
	_niebla_en(2, true, false)
	_rotulo("Bengala sobre el Arca: la luz la revela, pero también dice al enemigo que lo has encontrado.")
	var bengala := lanzar_bengala(POS_ARCA)
	_encuadrar(POS_ARCA, 750.0, -50.0)
	# Vuela a 30 m/s: la foto, cuando ya alumbra al Arca.
	var t := 0.0
	while t < 25.0 and is_instance_valid(bengala) and not bengala.encendida():
		if not await _pausa(0.5, id):
			return
		t += 0.5
	if not await _pausa(1.5, id):
		return
	await _foto_si("04_bengala")
	await _pausa(3.0, id)


# 5. El ataque: cada disparo abre la niebla donde brilla.
func _ataque(id: int) -> void:
	_flota_en(PUESTO_ATAQUE, _hacia_arca(PUESTO_ATAQUE))
	_niebla_en(2, true, false)
	for m in motores:
		ArmamentoNave.de(m.nave).reiniciar_esperas()
	arca.reiniciar_esperas()
	_rotulo("Fuego libre: las torretas de bola apuntan solas dentro de su arco. Cada fogonazo, trazo e impacto alumbra un instante… y te delata.")
	fuego_libre(true, motores)
	_encuadrar(PUESTO_ATAQUE.lerp(POS_ARCA, 0.55), 900.0, -50.0)
	if not await _pausa(3.0, id):
		return
	await _foto_si("05_fuego_libre")
	_encuadrar(POS_ARCA, 520.0, -38.0)
	if not await _pausa(5.0, id):
		return
	await _foto_si("05_impactos_en_el_arca")
	_rotulo("El Arca responde: sus propios fogonazos la sacan de la oscuridad.")
	arca_dispara(true)
	_encuadrar(PUESTO_ATAQUE.lerp(POS_ARCA, 0.5), 950.0, -52.0)
	if not await _pausa(6.0, id):
		return
	await _foto_si("05_el_arca_responde")
	arca.fuego_libre = false
	fuego_libre(false, motores)
	_rotulo("Torpedos: los tubos son fijos, así que cada nave gira entera para lanzar. No llevan luz: se oyen, no se ven. Las antiproximidad del Arca intentan derribarlos.")
	if not await _pausa(2.0, id):
		return
	torpedos(motores)
	_encuadrar(PUESTO_ATAQUE.lerp(POS_ARCA, 0.5), 800.0, -48.0)
	var t := 0.0
	var fotos := 0
	while t < 25.0:
		if not await _pausa(0.25, id):
			return
		t += 0.25
		if fotos == 0 and t >= 5.0:
			fotos = 1
			await _foto_si("05_torpedos_en_camino")
		if t > 6.0 and get_tree().get_nodes_in_group(Torpedo.GRUPO).is_empty():
			break
	await _foto_si("05_torpedos_estallan")
	if not await _pausa(2.0, id):
		return
	# El Aliento de Batis.
	var crisol := _crisol()
	seleccion = motores.duplicate()
	aliento()
	_rotulo("Aliento de Batis: el Crisol gira y carga 15 s; sus gemas brillan cada vez más y la nave ruge, así que el enemigo lo oye venir. Después, 5 s a oscuras y sin energía.")
	_encuadrar(crisol.nave.global_position.lerp(POS_ARCA, 0.3), 650.0, -32.0)
	var arm := ArmamentoNave.de(crisol.nave)
	if not await _pausa(9.0, id):
		return
	await _foto_si("05_aliento_carga")
	t = 0.0
	while arm.estado_aliento == ArmamentoNave.EstadoAliento.CARGANDO and t < 20.0:
		if not await _pausa(0.1, id):
			return
		t += 0.1
	_encuadrar(crisol.nave.global_position.lerp(POS_ARCA, 0.5), 900.0, -40.0)
	if not await _pausa(0.15, id):
		return
	await _foto_si("05_aliento_rayo")
	if not await _pausa(0.5, id):
		return
	await _foto_si("05_aliento_explosion")
	_rotulo("Aliento de Batis: el rayo de lava corre hasta topar con algo, estalla allí mismo y alumbra la zona unos segundos. Daño al Arca enemiga: %.0f." % arca.dano_recibido)
	if not await _pausa(5.0, id):
		return
	await _foto_si("05_aliento_apagon")
	await _pausa(1.0, id)


# 6. Juego libre: se acaba el recorrido y mandas tú.
func _libre(id: int) -> void:
	_niebla_en(2, true, false)
	_rotulo("Ahora mandas tú. Clic izquierdo elige, clic derecho mueve en sigilo (el sonar pasivo no la oye) y doble clic a toda máquina (Mayús en cola); U sobremarcha (+30 % durante 20 s, luego se enfría); J pone a los enemigos en sigilo; clic derecho sobre un enemigo lo ataca y sin orden disparan solas al más cercano a la vista; 1-5 formaciones, Espacio fuego libre, Q torpedos, E Aliento, B bengala, V niebla, R reinicia; arrastrar con los dos botones mueve el mapa. Retroceso vuelve al recorrido.")
	_texto.visible = true
	_cam_activa = false
	_patrullar()
	if not await _pausa(10.0, id):
		return
	_panel.visible = false


## Rombo de 200 m algo al oeste de su puesto (al este está la pared), a la
## marcha del Crisol (10 m/s), girando al empezar cada tramo. Da vueltas hasta
## salir del juego libre.
func _patrullar() -> void:
	_parar_patrulla()
	var nave := arca.nave
	var puntos: Array[Vector3] = []
	for k in 4:
		var ang := k * PI * 0.5
		puntos.append(CENTRO_PATRULLA + Vector3(cos(ang), 0.0, sin(ang)) * 100.0)
	# Del puesto a la primera esquina; luego el rombo en bucle.
	_patrulla = create_tween()
	_tramo(_patrulla, nave, nave.global_position, puntos[0])
	_patrulla.tween_callback(_rombo_en_bucle.bind(nave, puntos))


func _rombo_en_bucle(nave: Node3D, puntos: Array[Vector3]) -> void:
	_patrulla = create_tween().set_loops()
	for i in 4:
		_tramo(_patrulla, nave, puntos[i], puntos[(i + 1) % 4])


func _tramo(t: Tween, nave: Node3D, desde: Vector3, hasta: Vector3) -> void:
	var rumbo := MotorNave.rumbo_de(hasta - desde)
	# El ángulo de partida se lee al empezar el tramo, no en cada fotograma.
	t.tween_callback(func() -> void: nave.set_meta(&"rumbo_inicial", nave.rotation.y))
	t.tween_method(_girar_hacia.bind(nave, rumbo), 0.0, 1.0, 3.0)
	t.parallel().tween_property(nave, "global_position", hasta, desde.distance_to(hasta) / 10.0)


func _girar_hacia(k: float, nave: Node3D, rumbo: float) -> void:
	nave.rotation.y = lerp_angle(nave.get_meta(&"rumbo_inicial", nave.rotation.y), rumbo, k)


## Para la patrulla y devuelve el Arca a su puesto, como la deja la escena.
func _parar_patrulla() -> void:
	if _patrulla == null:
		return
	_patrulla.kill()
	_patrulla = null
	arca.nave.global_position = POS_ARCA
	arca.nave.rotation.y = PI * 0.5 + 0.5
	arca.nave.remove_meta(&"rumbo_inicial")


# --- Cada fotograma -------------------------------------------------------------------

func _process(delta: float) -> void:
	super(delta)
	var real := delta / maxf(Engine.time_scale, 0.001)
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_D) \
			or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_RIGHT):
		_cam_activa = false
	_camara_auto(real)
	if _pie:
		_pie.text = "%d/%d · Intro siguiente · Retroceso anterior · M %s · Fin juego libre · K texto%s" % [
			_cap + 1, TITULOS.size(), "seguir" if not _auto else "parar",
			"   ·   tiempo ×%s" % str(Engine.time_scale) if Engine.time_scale != 1.0 else ""]


func _camara_auto(delta: float) -> void:
	if not _cam_activa:
		return
	var c := _cam_centro
	if _seguir is Callable:
		c = _seguir.call()
	elif _seguir is Node3D and is_instance_valid(_seguir):
		c = _seguir.global_position
	var k := 1.0 - exp(-delta * 2.2)
	_pivote.position = _pivote.position.lerp(c, k)
	_distancia = lerpf(_distancia, _cam_dist, k)
	_aplicar_zoom()
	_brazo.rotation.x = lerp_angle(_brazo.rotation.x, deg_to_rad(_cam_incl), k)
	_pivote.rotation.y += _orbita * delta


# --- Entrada --------------------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if not _carpeta.is_empty():
		return
	if e is InputEventKey and e.pressed and not e.echo:
		var hecho := true
		match e.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				ir_a(_cap + 1)
			KEY_BACKSPACE:
				ir_a(_cap - 1)
			KEY_END:
				ir_a(TITULOS.size() - 1)
			KEY_M:
				_auto = not _auto
			KEY_K:
				_panel.visible = not _panel.visible
			_:
				hecho = false
		if hecho:
			get_viewport().set_input_as_handled()
			return
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_MIDDLE] \
			or ambos_botones(e):
		_cam_activa = false
	super(e)


# --- Capturas: el recorrido entero, con fotos en los momentos clave --------------------

func _capturar(carpeta: String) -> void:
	_carpeta = carpeta
	DirAccess.make_dir_recursive_absolute(carpeta)
	# 1600×900 cabe en una pantalla de 1080 con la barra de título; a 1920×1080
	# Windows encogía la ventana a mitad de recorrido.
	get_window().size = Vector2i(1600, 900)
	await _esperar(1.0)
	# Los capítulos pasan solos al siguiente; se espera a llegar al juego libre.
	ir_a(0)
	while _cap < TITULOS.size() - 1:
		await get_tree().process_frame
	print("Daño al Arca: %.0f   torpedos derribados por el Arca: %d" % [arca.dano_recibido, arca.torpedos_derribados])
	print("Impactos por nave: ", _impactos)
	get_tree().quit()
