## Prueba de ataques contra un Arca enemiga quieta, con la niebla de guerra.
## Junta tres pruebas: el movimiento y las formaciones (hereda de
## prueba_movimiento.gd, así que se mueve igual), los ataques de la Forja
## (ArmamentoNave) y la niebla (SistemaVision). El Arca de la Forja es el
## Crisol (biblia: tecnologia/naves.md#el-arca); la enemiga lleva la afinación
## zafiro y no se mueve.
##
## Todo disparo abre la niebla mientras brilla: fogonazos, trazos, impactos,
## explosiones de torpedo y el Aliento dejan ver un momento la zona.
##
## Teclas (además de las de la prueba de movimiento):
##   Espacio   fuego libre de las elegidas contra el Arca
##   Q         torpedos: las elegidas salen de la formación, giran y lanzan
##   E         Aliento de Batis del Crisol propio (gira, carga 15 s y dispara)
##   P         purgar las torretas de las elegidas
##   X         el Arca enemiga abre fuego / deja de disparar
##   V         nivel de niebla: Couch General · Comandante · Abisal
##   N         niebla sí / no        C  recuadros de contacto sí / no
##   B         bengala donde apunta el ratón
##   Z         cámara al Arca        R  reiniciar daño y esperas
## Una orden de movimiento devuelve a las naves a la formación.
##
## Capturas: godot --path . res://escenas/prueba_ataque_arca.tscn -- --capturas=<carpeta>
extends "res://escenas/prueba_movimiento.gd"

const PERFILES := [
	preload("res://datos/dificultad/couch_general.tres"),
	preload("res://datos/dificultad/comandante.tres"),
	preload("res://datos/dificultad/abisal.tres"),
]
const ZAFIRO := preload("res://datos/afinaciones/zafiro_hielo.tres")
const BENGALA := preload("res://datos/proyectiles/bengala.tres")
## A campo abierto, a unos 750 m de donde sale la flota.
const POS_ARCA := Vector3(-760, 40, 160)

var vision: SistemaVision
var marcas: MarcasContacto
var arca: ArmamentoNave
var _nivel := 2
var _registro: Array[String] = []
## tirador -> impactos en el Arca (para las capturas).
var _impactos := {}


func _ready() -> void:
	_crear_arca()
	vision = SistemaVision.new()
	vision.name = "Vision"
	vision.perfil = PERFILES[_nivel].duplicate()
	vision.mapa = _mapa.get_node("Relieve")
	add_child(vision)
	marcas = MarcasContacto.new()
	marcas.vision = vision
	$Interfaz.add_child(marcas)
	$Interfaz.move_child(marcas, 0)
	super()
	# En el abismo no hay luz de trabajo: lo que se ve lo alumbran las armas.
	_luz.visible = false


func _crear_arca() -> void:
	var n: Node3D = CRISOL.casco.modelo.instantiate()
	n.name = "Arca enemiga"
	add_child(n)
	n.position = POS_ARCA
	# Mirando a la flota, algo de costado para que se vean los impactos en el flanco.
	n.rotation.y = PI * 0.5 + 0.5
	arca = ArmamentoNave.montar(n, CRISOL, 1, ZAFIRO)
	arca.giro_grados_s = 0.0
	arca.impacto.connect(_al_impacto.bind(n.name))
	# Un motor quieto (sin proceso) solo para que la flota la rodee y no la atraviese.
	var m := MotorNave.montar(n, CRISOL.casco)
	m.parar()
	m.process_mode = Node.PROCESS_MODE_DISABLED


func crear_flota(n: int) -> void:
	super(n)
	for m in motores:
		var arm := ArmamentoNave.de(m.nave)
		arm.objetivo = arca.nave
		arm.giro_grados_s = m.giro_grados_s
		if not arm.impacto.is_connected(_al_impacto):
			arm.impacto.connect(_al_impacto.bind(m.nave.name))


func ordenar(punto: Vector3, rumbo := NAN, en_cola := false) -> void:
	for m in (motores if _automatico else seleccion):
		ArmamentoNave.de(m.nave).orientar = false
	super(punto, rumbo, en_cola)


func _al_impacto(blanco: Node3D, dano: float, distancia: float, arma: String, tirador: String) -> void:
	if blanco == arca.nave:
		_impactos[tirador] = _impactos.get(tirador, 0) + 1
	_registro.push_front("%s → %s: %s %.0f (%.0f m)" % [tirador, blanco.name, arma, dano, distancia])
	if _registro.size() > 6:
		_registro.resize(6)


# --- Órdenes de ataque ------------------------------------------------------------

func _elegidas() -> Array[MotorNave]:
	return motores if _automatico or seleccion.is_empty() else seleccion


func fuego_libre(activo: bool, lista: Array[MotorNave] = []) -> void:
	for m in (lista if not lista.is_empty() else _elegidas()):
		var arm := ArmamentoNave.de(m.nave)
		arm.objetivo = arca.nave
		arm.fuego_libre = activo


## Saca la nave de su formación y la deja girando hacia el Arca (los tubos y
## el Aliento son fijos: hay que orientar la nave entera).
func _apuntar(m: MotorNave) -> ArmamentoNave:
	for g in grupos.duplicate():
		g.quitar(m)
		if g.motores.is_empty():
			grupos.erase(g)
			g.queue_free()
	m.parar()
	var arm := ArmamentoNave.de(m.nave)
	arm.objetivo = arca.nave
	arm.orientar = true
	return arm


func torpedos(lista: Array[MotorNave] = []) -> void:
	for m in (lista if not lista.is_empty() else _elegidas()):
		var arm := ArmamentoNave.de(m.nave)
		if arm.tubos.is_empty() or arm.torpedos_listos() == 0:
			continue
		_apuntar(m).lanzar_torpedos_al_apuntar()


func aliento() -> void:
	var crisol: MotorNave = null
	for m in _elegidas() + motores:
		if not ArmamentoNave.de(m.nave)._aliento.is_empty():
			crisol = m
			break
	if crisol == null:
		return
	var arm := ArmamentoNave.de(crisol.nave)
	if arm.estado_aliento == ArmamentoNave.EstadoAliento.CARGANDO:
		arm.cancelar_aliento()
		return
	if arm.estado_aliento == ArmamentoNave.EstadoAliento.LISTO:
		_apuntar(crisol)
		arm.cargar_aliento(arca.centro_global())


func arca_dispara(activo: bool) -> void:
	var mejor: Node3D = null
	var mejor_d := INF
	for m in motores:
		var d := m.nave.global_position.distance_to(arca.nave.global_position)
		if not arca.linea_libre_a(m.nave):
			d += 1e6
		if d < mejor_d:
			mejor_d = d
			mejor = m.nave
	arca.objetivo = mejor
	arca.fuego_libre = activo and mejor != null


func poner_nivel(i: int) -> void:
	_nivel = i
	vision.perfil = PERFILES[i].duplicate()


func lanzar_bengala(p: Vector3) -> Bengala:
	var desde := motores[0].nave.global_position
	for m in motores:
		if m.nave.global_position.distance_to(p) < desde.distance_to(p):
			desde = m.nave.global_position
	return Bengala.lanzar(self, desde, Vector3(p.x, maxf(p.y, 0.0) + 60.0, p.z), BENGALA)


# --- Cada fotograma -----------------------------------------------------------------

func _process(delta: float) -> void:
	super(delta)
	# El Arca dispara siempre a la nave más cercana.
	if arca.fuego_libre:
		arca_dispara(true)


func _actualizar_texto() -> void:
	super()
	var p := vision.perfil
	var lineas: Array[String] = []
	lineas.append("")
	lineas.append("Niebla: %s (%s)   Arca enemiga: %s   daño recibido %.0f   dispara: %s" % [
		p.nombre, "sí" if vision.activa else "no",
		"a la vista" if vision.visibilidad_de(arca.nave) > 0.5 else "oculta",
		arca.dano_recibido, "sí" if arca.fuego_libre else "no"])
	var fuego := _elegidas().filter(func(m): return ArmamentoNave.de(m.nave).fuego_libre).size()
	var tubos := 0
	var listos := 0
	var estado_aliento := ""
	for m in motores:
		var arm := ArmamentoNave.de(m.nave)
		tubos += arm.tubos.size()
		listos += arm.torpedos_listos()
		if arm.estado_aliento != ArmamentoNave.EstadoAliento.SIN_ALIENTO:
			estado_aliento = ["", "listo", "CARGANDO", "APAGÓN", "espera"][arm.estado_aliento]
			if arm.estado_aliento > ArmamentoNave.EstadoAliento.LISTO:
				estado_aliento += " %.0f s" % arm.segundos_aliento()
	lineas.append("Fuego libre: %d de %d elegidas   Torpedos listos: %d/%d   Aliento: %s   Derribados por el Arca: %d" % [
		fuego, _elegidas().size(), listos, tubos, estado_aliento, arca.torpedos_derribados])
	lineas.append("Espacio fuego · Q torpedos · E Aliento · P purga · X el Arca dispara · V niebla · N sin niebla · B bengala · C recuadros · Z ver el Arca · R reiniciar")
	lineas.append_array(_registro)
	_texto.text += "\n".join(lineas)


# --- Entrada ------------------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if not _automatico and e is InputEventKey and e.pressed and not e.echo:
		var hecho := true
		match e.keycode:
			KEY_SPACE:
				var lista := _elegidas()
				fuego_libre(not lista.any(func(m): return ArmamentoNave.de(m.nave).fuego_libre), lista)
			KEY_Q:
				torpedos()
			KEY_E:
				aliento()
			KEY_P:
				for m in _elegidas():
					ArmamentoNave.de(m.nave).purgar()
			KEY_X:
				arca_dispara(not arca.fuego_libre)
			KEY_V:
				poner_nivel((_nivel + 1) % PERFILES.size())
			KEY_N:
				vision.activa = not vision.activa
			KEY_C:
				marcas.visible = not marcas.visible
			KEY_B:
				var p: Variant = _punto_bajo_raton(get_viewport().get_mouse_position())
				if p != null:
					lanzar_bengala(p)
			KEY_Z:
				_pivote.position = Vector3(arca.nave.global_position.x, 0, arca.nave.global_position.z)
			KEY_R:
				arca.dano_recibido = 0.0
				arca.reiniciar_esperas()
				for m in motores:
					var arm := ArmamentoNave.de(m.nave)
					arm.reiniciar_esperas()
					arm.dano_recibido = 0.0
				_registro.clear()
			_:
				hecho = false
		if hecho:
			get_viewport().set_input_as_handled()
			return
	super(e)


# --- Capturas: los ataques en distintos momentos -------------------------------------

## Centro de la flota por las posiciones de las naves (los grupos se deshacen
## cuando las naves salen de la formación para lanzar torpedos o el Aliento).
func _centro_flota() -> Vector3:
	var c := Vector3.ZERO
	for m in motores:
		c += m.nave.global_position
	return c / maxf(motores.size(), 1)


## Espera a que haya disparos de al menos `n` naves distintas en el agua.
func _hasta_varios_disparando(n: int, tope: float) -> void:
	var t := 0.0
	while t < tope:
		var tiradores := {}
		for d in get_children():
			if d is DisparoArma and is_instance_valid(d.tirador) and d.tirador != arca.nave:
				tiradores[d.tirador] = true
		if tiradores.size() >= n:
			return
		await get_tree().process_frame
		t += get_process_delta_time()


func _hasta_ver_arca(tope: float) -> void:
	var t := 0.0
	while t < tope and vision.visibilidad_de(arca.nave) < 0.8:
		await get_tree().process_frame
		t += get_process_delta_time()

func _capturar(carpeta: String) -> void:
	_automatico = true
	DirAccess.make_dir_recursive_absolute(carpeta)
	_texto.visible = false
	# Todas las capturas del mismo tamaño.
	get_window().size = Vector2i(1920, 1080)
	print("Arca en agua libre: ", (_mapa.get_node("Relieve") as MapaAbismo).es_navegable(POS_ARCA))
	var g := grupos[0]
	var medio := _centro_flota().lerp(POS_ARCA, 0.5)
	await _esperar(1.5)
	# 1. Antes de disparar: en Abisal el Arca no se ve; sin niebla, sí.
	_vista(medio, 1300.0, -60.0)
	vision.activa = false
	await _esperar(0.6)
	await _foto(carpeta, "01_sin_niebla")
	vision.activa = true
	await _esperar(1.5)
	await _foto(carpeta, "02_abisal_antes_de_disparar")
	# 2. Fuego libre de toda la flota: los fogonazos y los impactos abren la niebla.
	fuego_libre(true)
	await _esperar(2.5)
	await _foto(carpeta, "03_abisal_primeras_rafagas")
	_vista(POS_ARCA, 520.0, -40.0)
	await _esperar(1.0)
	# Cada foto, justo cuando un impacto deja ver el Arca.
	await _hasta_ver_arca(6.0)
	await _foto(carpeta, "04_abisal_impactos_en_el_arca")
	await _esperar(1.0)
	await _hasta_ver_arca(6.0)
	await _foto(carpeta, "05_abisal_impactos_b")
	# 3. La flota avanza disparando (formación en marcha).
	ordenar(_centro_flota() + Vector3(250, 0, -350))
	await _esperar(7.0)
	_vista(_centro_flota().lerp(POS_ARCA, 0.4), 1000.0, -55.0)
	await _esperar(0.2)
	await _foto(carpeta, "06_abisal_disparando_en_marcha")
	await _hasta_llegar(g, 90.0, false)
	# 4. Alto el fuego: la niebla vuelve a cerrarse.
	fuego_libre(false)
	_vista(_centro_flota().lerp(POS_ARCA, 0.5), 1100.0, -60.0)
	await _esperar(3.0)
	await _foto(carpeta, "07_abisal_alto_el_fuego")
	# 5. Torpedos: no llevan luz; se ven donde estallan.
	for m in motores:
		ArmamentoNave.de(m.nave).reiniciar_esperas()
	torpedos()
	await _esperar(5.0)
	_vista(_centro_flota().lerp(POS_ARCA, 0.5), 800.0, -50.0)
	await _esperar(0.1)
	await _foto(carpeta, "08_abisal_torpedos_en_camino")
	var t := 0.0
	while t < 25.0 and get_tree().get_nodes_in_group(Torpedo.GRUPO).size() > 0 and arca.torpedos_derribados == 0:
		await get_tree().process_frame
		t += get_process_delta_time()
	_vista(POS_ARCA, 450.0, -40.0)
	await _esperar(0.25)
	await _foto(carpeta, "09_abisal_antiproximidad_del_arca")
	while t < 25.0 and get_tree().get_nodes_in_group(Torpedo.GRUPO).size() > 0:
		await get_tree().process_frame
		t += get_process_delta_time()
	await _esperar(0.2)
	await _foto(carpeta, "10_abisal_torpedos_estallan")
	# 6. El Arca responde: sus fogonazos la delatan desde la oscuridad.
	arca_dispara(true)
	_vista(_centro_flota().lerp(POS_ARCA, 0.5), 1000.0, -55.0)
	await _hasta_ver_arca(10.0)
	await _foto(carpeta, "11_abisal_el_arca_responde")
	await _esperar(2.5)
	await _foto(carpeta, "11b_abisal_estela_enemiga")
	arca_dispara(false)
	await _esperar(3.0)
	# 7. Aliento de Batis: la carga se ve venir, el rayo y la explosión alumbran todo.
	aliento()
	var crisol := motores[0].nave
	for m in motores:
		if not ArmamentoNave.de(m.nave)._aliento.is_empty():
			crisol = m.nave
	_vista(crisol.global_position.lerp(POS_ARCA, 0.3), 700.0, -35.0)
	await _esperar(9.0)
	await _foto(carpeta, "12_abisal_aliento_carga")
	var arm_crisol := ArmamentoNave.de(crisol)
	while arm_crisol.estado_aliento == ArmamentoNave.EstadoAliento.CARGANDO:
		await get_tree().process_frame
	_vista(crisol.global_position.lerp(POS_ARCA, 0.5), 900.0, -40.0)
	await _esperar(0.4)
	await _foto(carpeta, "13_abisal_aliento_rayo")
	await _esperar(1.2)
	await _foto(carpeta, "14_abisal_aliento_explosion")
	await _esperar(2.0)
	await _foto(carpeta, "15_abisal_aliento_ilumina")
	# 8. Comandante y Couch General: el mismo fuego libre en las otras nieblas.
	# Antes, la flota se acerca a unos 450 m para que todas las torretas lleguen
	# (la mediana del Ascua alcanza 750 m y las del flanco lejano quedaban fuera).
	var hacia := _centro_flota() - POS_ARCA
	hacia.y = 0.0
	ordenar(POS_ARCA + hacia.normalized() * 450.0, MotorNave.rumbo_de(-hacia))
	await _hasta_llegar(grupos.back(), 90.0, false)
	_impactos.clear()
	fuego_libre(true)
	_vista(_centro_flota().lerp(POS_ARCA, 0.5), 850.0, -55.0)
	poner_nivel(1)
	await _esperar(2.0)
	await _hasta_varios_disparando(3, 10.0)
	await _foto(carpeta, "16_comandante_fuego_libre")
	poner_nivel(0)
	await _esperar(2.0)
	await _hasta_varios_disparando(3, 10.0)
	await _foto(carpeta, "17_couch_fuego_libre")
	print("Impactos por nave en las capturas 16 y 17: ", _impactos)
	# 9. Abisal, bengala sobre el Arca.
	fuego_libre(false)
	poner_nivel(2)
	await _esperar(4.0)
	lanzar_bengala(POS_ARCA)
	t = 0.0
	while t < 30.0 and get_tree().get_nodes_in_group(SistemaVision.GRUPO_LUZ).filter(func(l): return l.get_parent() is Bengala and l.light_energy > 1.0).is_empty():
		await get_tree().process_frame
		t += get_process_delta_time()
	await _esperar(1.0)
	_vista(POS_ARCA, 700.0, -50.0)
	await _esperar(0.2)
	await _foto(carpeta, "18_abisal_bengala")
	print("Daño al Arca: %.0f   torpedos derribados por el Arca: %d" % [arca.dano_recibido, arca.torpedos_derribados])
	print("Impactos por nave: ", _impactos)
	for l in _registro:
		print("  ", l)
	get_tree().quit()
