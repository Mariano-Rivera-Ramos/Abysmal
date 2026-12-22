## Prueba de la interfaz de batalla "Mando clásico" (boceto A), al estilo
## Total War, sobre la prueba de ataque al Arca: el mismo mapa, la misma flota
## de la Forja y el mismo Arca enemiga quieta, con la niebla en Abisal.
##
## Todo lo de la prueba de ataque funciona igual (teclas y ratón); la interfaz
## (nucleo/interfaz/hud_batalla.gd) añade:
##   - medidor de ruido de la flota, arriba a la izquierda
##   - reloj y estado del Arca enemiga, arriba en el centro
##   - minimapa con el barrido del sonar: clic izq. lleva la cámara, clic der.
##     manda a las elegidas en sigilo (Mayús = en cola)
##   - tarjetas de las naves: clic elige, Mayús suma, doble clic va a la nave;
##     pestañas por grupo
##   - botones de formación, marcha y armas (con la tecla de cada uno en la
##     ayuda). Escudo y modo silencio salen apagados: aún no existen.
##   H oculta la interfaz. Bengala: el botón (o B) deja poner varias zonas y
##   luego dispararlas todas (ver nucleo/interfaz/punteria_bengalas.gd).
##
## Empieza con 10 naves (T cambia entre 5, 10 y 20), en Abisal sin círculos de
## luz: solo alumbran gemas, motores, fogonazos y explosiones (O los vuelve a
## poner; ver prueba_ataque_arca.gd).
##
## Dificultad: tres botones arriba a la derecha (Couch General · Comandante ·
## Abisal) reinician el escenario con esa dificultad: niebla y luz de ese nivel
## (en Abisal, sin círculos de luz), flota en su salida, Arca y Martillo
## enemigos sin daño, memoria de la niebla y contactos borrados, reloj a cero.
##
## Martillo enemigo: patrulla en círculo, a toda máquina, a unos 500 m de la
## salida de la flota, para probar los ataques contra un blanco que se mueve.
## No dispara.
##
## Final: la batalla termina al hundirse toda la flota enemiga (victoria) o toda
## la tuya (derrota); el panel deja repetirla o seguir mirando. Ver
## biblia/juego/batallas.md#final-de-la-batalla.
##
## Capturas: godot --path . res://escenas/prueba_ui_batalla.tscn -- --capturas=<carpeta>
## Añade --solo-final para hacer solo los paneles de victoria y de derrota.
## Añade --solo-bengalas para hacer solo la puntería de bengalas en cada nivel.
## Añade --solo-ping para hacer solo un ping tuyo y otro del enemigo.
## Puntería contra el Martillo, sin y con tiro adelantado (añade --punteria):
## godot --path . res://escenas/prueba_ui_batalla.tscn -- --capturas=<carpeta> --punteria
extends "res://escenas/prueba_ataque_arca.gd"

var hud: HudBatalla

## Martillo enemigo que patrulla cerca: blanco en movimiento.
var martillo_enemigo: MotorNave
## Impactos que ha recibido el Martillo enemigo (para las capturas).
var impactos_martillo := 0
## Daño que recibe el Martillo enemigo (para comparar andanadas).
var dano_martillo := 0.0
## Patrulla del Martillo: círculo entre la salida de la flota y el Arca.
const PATRULLA_CENTRO := Vector3(-1100, 0, -420)
const PATRULLA_RADIO := 260.0
const PATRULLA_PUNTOS := 8
var _punto_patrulla := 0
## La batalla ya tiene resultado.
var terminada := false


func _ready() -> void:
	hud = HudBatalla.new()
	hud.name = "HudBatalla"
	hud.escena = self
	$Interfaz.add_child(hud)
	super()
	_crear_martillo_enemigo()
	_texto.visible = false
	# Aquí se juzga cómo se ve la batalla: sin los círculos de luz.
	_solo_luz_natural = true
	_aplicar_luz_natural()
	if not _automatico:
		crear_flota(10)
		get_window().mode = Window.MODE_MAXIMIZED


# --- Dificultad -----------------------------------------------------------------------

## Reinicia el escenario con la dificultad `i` (0 Couch General · 1 Comandante ·
## 2 Abisal): la niebla y la luz de ese nivel, y todo como al empezar.
func reiniciar_con_dificultad(i: int) -> void:
	# En Abisal, como al abrir la escena: sin círculos de luz. En los otros dos
	# niveles no aplica (solo existe en Abisal).
	_solo_luz_natural = true
	poner_nivel(i)  # cambia el perfil y borra lo explorado
	vision.activa = true
	vision.contactos.clear()
	vision.identificadas.clear()
	get_tree().call_group(PingSonar.GRUPO, &"queue_free")
	_atacantes.clear()
	_persecuciones.clear()
	_sueltas.clear()
	_automaticas.clear()
	Hundimiento.limpiar(self)
	if arca.esta_hundida:
		_crear_arca()
	arca.dano_recibido = 0.0
	arca.reiniciar_esperas()
	arca.fuego_libre = false
	_registro.clear()
	_impactos.clear()
	impactos_martillo = 0
	dano_martillo = 0.0
	# Lo que siga en el agua (disparos, torpedos, bengalas) se va con la flota que lo lanzó.
	for c in get_children():
		if c is DisparoArma or c is Torpedo or c is Bengala or c is BrasaBengala:
			c.queue_free()
	# Formación de salida y sin fuego libre, como al abrir la escena.
	tipo = FormacionFlota.Tipo.ESCOLTA
	crear_flota(_tamano)
	fuego_libre(false, motores)
	_reponer_enemigas()
	terminada = false
	bengalas.reiniciar()
	hud.reiniciar()


# --- Final de la batalla --------------------------------------------------------------

## Repite la batalla con la misma dificultad (botón del panel final).
func repetir_batalla() -> void:
	reiniciar_con_dificultad(_nivel)


## Termina cuando un bando se queda sin naves. Si caen a la vez las últimas de
## los dos, es victoria: la flota enemiga está destruida.
func _revisar_final() -> void:
	var quedan := enemigos().size()
	if terminada:
		# R o T han repuesto las naves: empieza otra.
		if quedan > 0 and not motores.is_empty():
			terminada = false
			hud.reiniciar()
		return
	if quedan > 0 and not motores.is_empty():
		return
	terminada = true
	var perdidas := _cuantas(_tamano) - motores.size()
	if quedan == 0:
		hud.mostrar_final(true, "Flota enemiga destruida\nNaves perdidas: %d de %d" % [perdidas, _cuantas(_tamano)])
	else:
		hud.mostrar_final(false, "Has perdido toda tu flota\nNaves enemigas a flote: %d" % quedan)


func perfil_de(i: int) -> PerfilDificultad:
	return PERFILES[i]


# --- Martillo enemigo en movimiento ---------------------------------------------------

## ¿Sigue a flote? Al hundirse, su motor aún existe hasta el final del fotograma.
func _hay_martillo_enemigo() -> bool:
	return is_instance_valid(martillo_enemigo) and not martillo_enemigo.is_queued_for_deletion()


## Las enemigas, sin daño y en su sitio; el Martillo, nuevo si se hundió.
func _reponer_enemigas() -> void:
	if _hay_martillo_enemigo():
		_colocar_martillo_enemigo()
	else:
		_crear_martillo_enemigo()


## R repone también el Martillo si se hundió.
func _reponer_arca() -> void:
	var falta := not _hay_martillo_enemigo()
	if falta:
		Hundimiento.limpiar(self, 1)
	super()
	if falta:
		_crear_martillo_enemigo()


func _crear_martillo_enemigo() -> void:
	var n: Node3D = MARTILLO.casco.modelo.instantiate()
	n.name = "Martillo enemigo"
	add_child(n)
	ArmamentoNave.montar(n, MARTILLO, 1, ZAFIRO).hundida.connect(_al_hundirse_enemiga)
	martillo_enemigo = MotorNave.montar(n, MARTILLO.casco)
	martillo_enemigo.mapa = _mapa.get_node("Relieve")
	martillo_enemigo.marcha = GrupoFlota.TODA
	_colocar_martillo_enemigo()


## Lo pone al principio de la patrulla, sin daño, y lo manda al siguiente punto.
func _colocar_martillo_enemigo() -> void:
	var n := martillo_enemigo.nave
	var arm := ArmamentoNave.de(n)
	arm.dano_recibido = 0.0
	arm.reiniciar_esperas()
	n.global_position = _punto_de_patrulla(0)
	n.look_at(_punto_de_patrulla(1), Vector3.UP)
	_punto_patrulla = 1
	martillo_enemigo.ir_a(_punto_de_patrulla(1))


func _punto_de_patrulla(i: int) -> Vector3:
	var a := TAU * float(i % PATRULLA_PUNTOS) / PATRULLA_PUNTOS
	return PATRULLA_CENTRO + Vector3(cos(a), 0.0, sin(a)) * PATRULLA_RADIO + Vector3(0, PLANO, 0)


func _process(delta: float) -> void:
	super(delta)
	if is_instance_valid(martillo_enemigo) and martillo_enemigo.falta() < 80.0:
		_punto_patrulla += 1
		martillo_enemigo.ir_a(_punto_de_patrulla(_punto_patrulla))
	if not _automatico:
		_revisar_final()


func _al_impacto(blanco: Node3D, dano: float, distancia: float, arma: String, tirador: String) -> void:
	if is_instance_valid(martillo_enemigo) and blanco == martillo_enemigo.nave:
		impactos_martillo += 1
		dano_martillo += dano
	super(blanco, dano, distancia, arma, tirador)


func _unhandled_input(e: InputEvent) -> void:
	if not _automatico:
		if e is InputEventKey and e.pressed and not e.echo:
			if e.keycode == KEY_H:
				hud.visible = not hud.visible
				get_viewport().set_input_as_handled()
				return
	super(e)


# --- Capturas ------------------------------------------------------------------------

func _capturar(carpeta: String) -> void:
	_automatico = true
	DirAccess.make_dir_recursive_absolute(carpeta)
	get_window().size = Vector2i(1920, 1080)
	if "--solo-final" in OS.get_cmdline_user_args():
		await _capturar_final(carpeta)
		get_tree().quit()
		return
	if "--solo-bengalas" in OS.get_cmdline_user_args():
		await _capturar_bengalas(carpeta)
		get_tree().quit()
		return
	if "--solo-ping" in OS.get_cmdline_user_args():
		await _capturar_ping(carpeta)
		get_tree().quit()
		return
	# Mide y fotografía con los blancos enteros.
	ArmamentoNave.naves_hundibles = false
	await _esperar(0.5)
	if "--punteria" in OS.get_cmdline_user_args():
		await _medir_punteria(carpeta)
		get_tree().quit()
		return
	_texto.visible = false
	crear_flota(10)
	await _esperar(1.5)
	# 1. Al empezar: flota quieta, en silencio, todas elegidas.
	_vista(_centro_flota(), 1400.0, -60.0)
	await _esperar(1.0)
	await _foto(carpeta, "01_ui_inicio")
	# 2. Un grupo de cinco elegido y a toda máquina hacia el Arca.
	seleccion.clear()
	seleccion.append_array(motores.slice(0, 5))
	_automatico = false
	poner_formacion(FormacionFlota.Tipo.CUNA)
	ordenar(_centro_flota().lerp(POS_ARCA, 0.45), NAN, false, GrupoFlota.TODA)
	await _esperar(4.0)
	_pivote.position = _centro_flota()
	await _esperar(0.5)
	await _foto(carpeta, "02_ui_grupo_toda_maquina")
	# 3. Todas atacan el Arca: se acercan y disparan (el ruido sube a Delatado).
	seleccion = motores.duplicate()
	atacar(arca.nave, GrupoFlota.TODA)
	var t := 0.0
	while t < 40.0 and arca.dano_recibido < 1.0:
		await _esperar(0.5)
		t += 0.5
		_pivote.position = _pivote.position.lerp(_centro_flota().lerp(POS_ARCA, 0.4), 0.3)
	await _esperar(4.0)
	await _foto(carpeta, "03_ui_atacando")
	# 4. Una sola nave elegida desde su tarjeta.
	seleccion.clear()
	seleccion.append(motores[1])
	await _esperar(0.5)
	await _foto(carpeta, "04_ui_una_nave")
	# 5-7. Cada botón de dificultad reinicia el escenario con su niebla y su luz.
	var nombres := ["couch_general", "comandante", "abisal"]
	for i in 3:
		reiniciar_con_dificultad(i)
		await _esperar(3.0)
		_vista(_centro_flota().lerp(PATRULLA_CENTRO, 0.5), 1600.0, -60.0)
		await _esperar(1.0)
		await _foto(carpeta, "%02d_dificultad_%s" % [5 + i, nombres[i]])
	# 8. En Couch General, todas atacan al Martillo enemigo mientras se mueve.
	reiniciar_con_dificultad(0)
	await _esperar(1.0)
	seleccion = motores.duplicate()
	atacar(martillo_enemigo.nave, GrupoFlota.TODA)
	await _seguir_al_martillo(30.0)
	print("Impactos en el Martillo enemigo en 30 s: ", impactos_martillo)
	await _foto(carpeta, "08_atacando_martillo_en_movimiento")
	get_tree().quit()


## Un ping tuyo, con lo que marca, y otro enemigo, que delata a quien lo lanza.
func _capturar_ping(carpeta: String) -> void:
	_texto.visible = false
	crear_flota(10)
	await _esperar(1.5)
	_vista(_centro_flota(), 2600.0, -65.0)
	ping()
	await _esperar(0.5)
	await _foto(carpeta, "01_ping_onda")
	await _esperar(1.5)
	await _foto(carpeta, "02_ping_marca_enemigos")
	print("Enemigas marcadas por el ping: %d de %d" % [vision.contactos_actuales().filter(func(c): return vision.identificadas.has(c.unidad)).size(), enemigos().size()])
	await _esperar(12.0)
	vision.contactos.clear()
	vision.identificadas.clear()
	var quien: Node3D = null
	for n in enemigos():
		if quien == null or MotorNave.distancia_plana(n.global_position, _centro_flota()) < MotorNave.distancia_plana(quien.global_position, _centro_flota()):
			quien = n
	var p := PingSonar.lanzar(quien)
	if p == null:
		p = PingSonar.ultimo_de(quien)  # acaba de hacer uno por su cuenta
	await _esperar(0.8)
	await _foto(carpeta, "03_ping_enemigo")
	print("Ping de %s, oído por tu flota: %s" % [quien.name, "sí" if p.oido_por.has(0) else "no"])


## Hunde a un bando y luego al otro, y fotografía cada resultado.
func _capturar_final(carpeta: String) -> void:
	crear_flota(5)
	_automatico = false
	await _esperar(1.0)
	for n in enemigos():
		ArmamentoNave.de(n).recibir_dano(1e6)
	await _esperar(2.0)
	await _foto(carpeta, "01_victoria")
	repetir_batalla()
	await _esperar(1.0)
	for m in motores.duplicate():
		ArmamentoNave.de(m.nave).recibir_dano(1e6)
	await _esperar(2.0)
	await _foto(carpeta, "02_derrota")


## Puntería de bengalas con el ratón, en Comandante y en Abisal: tres zonas
## puestas y el cursor en una cuarta; luego, la salva encendida.
func _capturar_bengalas(carpeta: String) -> void:
	crear_flota(5)
	for nivel in [1, 2]:
		reiniciar_con_dificultad(nivel)
		var nombre: String = ["", "comandante", "abisal"][nivel]
		_vista(_centro_flota(), 900.0, -60.0)
		await _esperar(2.0)
		bengalas.alternar()
		for p in [Vector2(760, 330), Vector2(960, 300), Vector2(1160, 330)]:
			_clic_bengala(p)
		var mover := InputEventMouseMotion.new()
		mover.position = Vector2(1330, 480)
		bengalas.entrada(mover)
		await _esperar(0.3)
		await _foto(carpeta, "bengalas_%s_1_zonas" % nombre)
		_clic_bengala(Vector2(1160, 330))
		var encendidas := func(): return get_children().filter(func(n): return n is Bengala and n.encendida()).size() == 3
		await _hasta(encendidas, 30.0)
		await _esperar(1.0)
		await _foto(carpeta, "bengalas_%s_2_encendidas" % nombre)


func _clic_bengala(pos: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.pressed = true
	e.position = pos
	bengalas.entrada(e)


## Deja correr el ataque con la cámara entre la flota y el Martillo enemigo.
func _seguir_al_martillo(segundos: float) -> void:
	for i in int(segundos / 0.5):
		await _esperar(0.5)
		_pivote.position = _pivote.position.lerp(_centro_flota().lerp(martillo_enemigo.nave.global_position, 0.5), 0.3)


## Toda la flota ataca al Martillo enemigo que patrulla, 40 s sin tiro
## adelantado y 40 s con él, desde el mismo reinicio en Couch General.
## Imprime impactos, disparos y porcentaje de acierto de cada vuelta.
func _medir_punteria(carpeta: String) -> void:
	_texto.visible = false
	crear_flota(10)
	for anticipar in [false, true]:
		ArmamentoNave.anticipar = anticipar
		reiniciar_con_dificultad(0)
		await _esperar(1.0)
		for m in motores:
			ArmamentoNave.de(m.nave).disparos_hechos = 0
		impactos_martillo = 0
		dano_martillo = 0.0
		seleccion = motores.duplicate()
		atacar(martillo_enemigo.nave, GrupoFlota.TODA)
		await _seguir_al_martillo(40.0)
		var disparos := 0
		for m in motores:
			disparos += ArmamentoNave.de(m.nave).disparos_hechos
		var nombre := "con_anticipacion" if anticipar else "sin_anticipacion"
		print("Puntería %s: %d impactos de %d disparos (%.1f %%), %.0f de daño en 40 s" % [nombre, impactos_martillo, disparos, 100.0 * impactos_martillo / maxf(disparos, 1.0), dano_martillo])
		await _foto(carpeta, "punteria_%s" % nombre)
	ArmamentoNave.anticipar = true
