## Las capturas y medidas de batalla_ataque.gd (las lanza con --capturas=<carpeta>).
extends RefCounted

const Escena := preload("res://escenas/batalla_ataque.gd")

var e: Escena


func _init(escena: Escena) -> void:
	e = escena


func hacer(carpeta: String) -> void:
	e._automatico = true
	Capturas.preparar(e, carpeta)
	if "--solo-final" in OS.get_cmdline_user_args():
		await _capturar_final(carpeta)
		e.get_tree().quit()
		return
	if "--solo-bengalas" in OS.get_cmdline_user_args():
		await _capturar_bengalas(carpeta)
		e.get_tree().quit()
		return
	if "--solo-apuntar-aliento" in OS.get_cmdline_user_args():
		await _capturar_apuntar_aliento(carpeta)
		e.get_tree().quit()
		return
	if "--solo-ayuda" in OS.get_cmdline_user_args():
		await _capturar_ayuda(carpeta)
		e.get_tree().quit()
		return
	if "--solo-ping" in OS.get_cmdline_user_args():
		await _capturar_ping(carpeta)
		e.get_tree().quit()
		return
	# Mide y fotografía con los blancos enteros.
	ReglasPartida.actual.naves_hundibles = false
	await e._esperar(0.5)
	if "--punteria" in OS.get_cmdline_user_args():
		await _medir_punteria(carpeta)
		e.get_tree().quit()
		return
	e._texto.visible = false
	e.crear_flota(e.tamano_inicial)
	await e._esperar(1.5)
	# 1. Al empezar: flota quieta, oculta, todas elegidas.
	e._vista(e.centro_flota(), 1400.0, -60.0)
	await e._esperar(1.0)
	await e._foto(carpeta, "01_ui_inicio")
	# 2. Un grupo de cinco elegido y a toda máquina hacia la avanzada.
	e.seleccion.clear()
	e.seleccion.append_array(e.motores.slice(0, 5))
	e._automatico = false
	e.poner_formacion(FormacionFlota.Tipo.CUNA)
	e.ordenar(e.centro_flota().lerp(e.POS_ARCA, 0.45), NAN, false, GrupoFlota.TODA)
	await e._esperar(4.0)
	e._pivote.position = e.centro_flota()
	await e._esperar(0.5)
	await e._foto(carpeta, "02_ui_grupo_toda_maquina")
	# 3. Todas atacan al Martillo de la avanzada: se acercan y disparan (el medidor sube a Delatada).
	e.seleccion = e.motores.duplicate()
	e.ordenes.atacar(e.martillo_enemigo.nave, GrupoFlota.TODA)
	var t := 0.0
	while t < 40.0 and e.dano_martillo < 1.0:
		await e._esperar(0.5)
		t += 0.5
		e._pivote.position = e._pivote.position.lerp(e.centro_flota().lerp(e.POS_ARCA, 0.4), 0.3)
	await e._esperar(4.0)
	print("Grupos enemigos despiertos tras atacar a la avanzada: ", e.ias.filter(func(ia): return ia.activa).map(func(ia): return ia.name))
	await e._esperar(12.0)
	await e._foto(carpeta, "03_ui_atacando")
	print("Disparos de la avanzada: ", e.enemigas.slice(0, 3).reduce(func(a, m): return a + ArmamentoNave.de(m.nave).disparos_hechos, 0))
	# 4. Una sola nave elegida desde su tarjeta.
	e.seleccion.clear()
	e.seleccion.append(e.motores[1])
	await e._esperar(0.5)
	await e._foto(carpeta, "04_ui_una_nave")
	# 5-7. Cada botón de dificultad reinicia el escenario con su niebla y su luz.
	var nombres := ["couch_general", "comandante", "abisal"]
	for i in 3:
		e.reiniciar_con_dificultad(i)
		await e._esperar(3.0)
		e._vista(e.centro_flota().lerp(e.PATRULLA_CENTRO, 0.5), 1600.0, -60.0)
		await e._esperar(1.0)
		await e._foto(carpeta, "%02d_dificultad_%s" % [5 + i, nombres[i]])
	# 8. En Armchair, todas atacan al Martillo enemigo mientras se mueve.
	e.reiniciar_con_dificultad(0)
	e._patrullar_martillo()
	await e._esperar(1.0)
	e.seleccion = e.motores.duplicate()
	e.ordenes.atacar(e.martillo_enemigo.nave, GrupoFlota.TODA)
	await _seguir_al_martillo(30.0)
	print("Impactos en el Martillo enemigo en 30 s: ", e.impactos_martillo)
	await e._foto(carpeta, "08_atacando_martillo_en_movimiento")
	# 9-11. El despliegue enemigo sin niebla: todo, la avanzada y la armada.
	e.reiniciar_con_dificultad(0)
	e.vision.activa = false
	for v in [["09_despliegue", Vector3(-100, 0, 0), 3000.0], ["10_avanzada", e.POS_ARCA, 700.0], ["11_armada", e.POS_ARMADA, 1300.0]]:
		e._vista(v[1], v[2], -60.0)
		await e._esperar(1.5)
		await e._foto(carpeta, v[0])
	e.get_tree().quit()


## La batalla con su botón de ayuda, el glosario abierto encima y la vuelta.
func _capturar_ayuda(carpeta: String) -> void:
	e.crear_flota(e.tamano_inicial)
	e._vista(e.centro_flota(), 900.0, -60.0)
	await e._esperar(2.0)
	await e._foto(carpeta, "01_boton_ayuda")
	e.hud.abrir_glosario()
	await e._esperar(3.0)
	await e._foto(carpeta, "02_glosario_sobre_la_batalla")
	e.hud.cerrar_glosario()
	await e._esperar(0.5)
	await e._foto(carpeta, "03_de_vuelta")


## Un ping tuyo, con lo que marca, y otro enemigo, que delata a quien lo lanza.
func _capturar_ping(carpeta: String) -> void:
	e._texto.visible = false
	e.crear_flota(10)
	await e._esperar(1.5)
	e._vista(e.centro_flota(), 2600.0, -65.0)
	e.ping()
	await e._esperar(0.5)
	await e._foto(carpeta, "01_ping_onda")
	await e._esperar(1.5)
	await e._foto(carpeta, "02_ping_marca_enemigos")
	print("Enemigas marcadas por el ping: %d de %d" % [e.vision.contactos_actuales().filter(func(c): return e.vision.identificadas.has(c.unidad)).size(), e.enemigos().size()])
	await e._esperar(12.0)
	e.vision.contactos.clear()
	e.vision.identificadas.clear()
	var quien := MotorNave.mas_cercana(e.enemigos(), e.centro_flota())
	var p := PingSonar.lanzar(quien)
	if p == null:
		p = PingSonar.ultimo_de(quien)  # acaba de hacer uno por su cuenta
	await e._esperar(0.8)
	await e._foto(carpeta, "03_ping_enemigo")
	print("Ping de %s, oído por tu flota: %s" % [quien.name, "sí" if p.oido_por.has(0) else "no"])


## Hunde el Crisol enemigo y luego tu flota, y fotografía cada resultado.
func _capturar_final(carpeta: String) -> void:
	e.crear_flota(5)
	e._automatico = false
	await e._esperar(1.0)
	e.arca.recibir_dano(1e6)
	await e._esperar(2.0)
	await e._foto(carpeta, "01_victoria")
	e.repetir_batalla()
	await e._esperar(1.0)
	for m in e.motores.duplicate():
		ArmamentoNave.de(m.nave).recibir_dano(1e6)
	await e._esperar(2.0)
	await e._foto(carpeta, "02_derrota")


## Puntería de bengalas con el ratón, en Staff y en Línea: tres zonas
## puestas y el cursor en una cuarta; luego, la salva encendida.
func _capturar_bengalas(carpeta: String) -> void:
	e.crear_flota(5)
	for nivel in [1, 2]:
		e.reiniciar_con_dificultad(nivel)
		var nombre: String = ["", "comandante", "abisal"][nivel]
		e._vista(e.centro_flota(), 900.0, -60.0)
		await e._esperar(2.0)
		e.bengalas.alternar()
		for p in [Vector2(760, 330), Vector2(960, 300), Vector2(1160, 330)]:
			_clic_bengala(p)
		var mover := InputEventMouseMotion.new()
		mover.position = Vector2(1330, 480)
		e.bengalas.entrada(mover)
		await e._esperar(0.3)
		await e._foto(carpeta, "bengalas_%s_1_zonas" % nombre)
		_clic_bengala(Vector2(1160, 330))
		var encendidas := func(): return e.partida.get_children().filter(func(n): return n is Bengala and n.encendida()).size() == 3
		await e._hasta(encendidas, 30.0)
		await e._esperar(1.0)
		await e._foto(carpeta, "bengalas_%s_2_encendidas" % nombre)


## Pasa por dos Arcas, un Crisol y un Tenebrario, y dispara el Crisol a un punto.
func _capturar_apuntar_aliento(carpeta: String) -> void:
	e.crear_flota(5)
	e.motores.append(e._nave(e.TENEBRARIO, e.salida() + Vector3(0, 0, 500)))
	e.seleccion.clear()
	e._vista(e.centro_flota(), 1300.0, -60.0)
	await e._esperar(2.0)
	var mover := InputEventMouseMotion.new()
	for nombre in ["1_crisol", "2_tenebrario", "3_crisol_otra_vez"]:
		e.punteria_aliento.siguiente()
		mover.position = Vector2(1350, 330)
		e.punteria_aliento.entrada(mover)
		await e._esperar(0.5)
		await e._foto(carpeta, "apuntar_%s" % nombre)
	e.disparar_aliento(e.punteria_aliento.arca, e.punto_bajo_raton(mover.position))
	await e._esperar(6.0)
	await e._foto(carpeta, "apuntar_4_cargando")


func _clic_bengala(pos: Vector2) -> void:
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.position = pos
	for pulsado in [true, false]:
		clic.pressed = pulsado
		e.bengalas.entrada(clic)


## Deja correr el ataque con la cámara entre la flota y el Martillo enemigo.
func _seguir_al_martillo(segundos: float) -> void:
	for i in int(segundos / 0.5):
		await e._esperar(0.5)
		e._pivote.position = e._pivote.position.lerp(e.centro_flota().lerp(e.martillo_enemigo.nave.global_position, 0.5), 0.3)


## Toda la flota ataca al Martillo enemigo que patrulla, 40 s sin tiro
## adelantado y 40 s con él, desde el mismo reinicio en Armchair.
## Imprime impactos, disparos y porcentaje de acierto de cada vuelta.
func _medir_punteria(carpeta: String) -> void:
	e._texto.visible = false
	e.crear_flota(10)
	for anticipar in [false, true]:
		ReglasPartida.actual.anticipar = anticipar
		e.reiniciar_con_dificultad(0)
		e._patrullar_martillo()
		await e._esperar(1.0)
		for m in e.motores:
			ArmamentoNave.de(m.nave).disparos_hechos = 0
		e.impactos_martillo = 0
		e.dano_martillo = 0.0
		e.seleccion = e.motores.duplicate()
		e.ordenes.atacar(e.martillo_enemigo.nave, GrupoFlota.TODA)
		await _seguir_al_martillo(40.0)
		var disparos := 0
		for m in e.motores:
			disparos += ArmamentoNave.de(m.nave).disparos_hechos
		var nombre := "con_anticipacion" if anticipar else "sin_anticipacion"
		print("Puntería %s: %d impactos de %d disparos (%.1f %%), %.0f de daño en 40 s" % [nombre, e.impactos_martillo, disparos, 100.0 * e.impactos_martillo / maxf(disparos, 1.0), e.dano_martillo])
		await e._foto(carpeta, "punteria_%s" % nombre)
	ReglasPartida.actual.anticipar = true
