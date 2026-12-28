## Las capturas y medidas de prueba_ataque_arca.gd (las lanza con --capturas=<carpeta>).
extends RefCounted

const Escena := preload("res://escenas/prueba_ataque_arca.gd")

var e: Escena


func _init(escena: Escena) -> void:
	e = escena


func hacer(carpeta: String) -> void:
	e._automatico = true
	Capturas.preparar(e, carpeta)
	e._texto.visible = false
	print("Arca en agua libre: ", e.relieve().es_navegable(e.POS_ARCA))
	if "--solo-aliento" in OS.get_cmdline_user_args():
		await _capturar_aliento(carpeta)
		e.get_tree().quit()
		return
	if "--solo-apagavelas" in OS.get_cmdline_user_args():
		await _capturar_apagavelas(carpeta)
		e.get_tree().quit()
		return
	if "--solo-hundimiento" in OS.get_cmdline_user_args():
		await _capturar_hundimiento(carpeta)
		e.get_tree().quit()
		return
	# El resto de la secuencia necesita al Arca entera hasta el final.
	ReglasPartida.actual.naves_hundibles = false
	if "--solo-angulo" in OS.get_cmdline_user_args():
		await _capturar_angulo(carpeta)
		e.get_tree().quit()
		return
	if "--solo-bengala" in OS.get_cmdline_user_args():
		await _capturar_bengala(carpeta)
		e.get_tree().quit()
		return
	var g := e.grupos[0]
	var medio := e.centro_flota().lerp(e.POS_ARCA, 0.5)
	await e._esperar(1.5)
	# 1. Antes de disparar: en Línea el Arca no se ve; sin niebla, sí.
	e._vista(medio, 1300.0, -60.0)
	e.vision.activa = false
	await e._esperar(0.6)
	await e._foto(carpeta, "01_sin_niebla")
	e.vision.activa = true
	await e._esperar(1.5)
	await e._foto(carpeta, "02_abisal_antes_de_disparar")
	# 2. Fuego libre de toda la flota: los fogonazos y los impactos abren la niebla.
	e.ordenes.fuego_libre(true)
	await e._esperar(2.5)
	await e._foto(carpeta, "03_abisal_primeras_rafagas")
	e._vista(e.POS_ARCA, 520.0, -40.0)
	await e._esperar(1.0)
	# Cada foto, justo cuando un impacto deja ver el Arca.
	await _hasta_ver_arca(6.0)
	await e._foto(carpeta, "04_abisal_impactos_en_el_arca")
	await e._esperar(1.0)
	await _hasta_ver_arca(6.0)
	await e._foto(carpeta, "05_abisal_impactos_b")
	# 3. La flota avanza disparando (formación en marcha).
	e.ordenar(e.centro_flota() + Vector3(250, 0, -350))
	await e._esperar(7.0)
	e._vista(e.centro_flota().lerp(e.POS_ARCA, 0.4), 1000.0, -55.0)
	await e._esperar(0.2)
	await e._foto(carpeta, "06_abisal_disparando_en_marcha")
	await e._hasta_llegar(g, 90.0, false)
	# 4. Alto el fuego: la niebla vuelve a cerrarse.
	e.ordenes.fuego_libre(false)
	e._vista(e.centro_flota().lerp(e.POS_ARCA, 0.5), 1100.0, -60.0)
	await e._esperar(3.0)
	await e._foto(carpeta, "07_abisal_alto_el_fuego")
	# 5. Torpedos: no llevan luz; se ven donde estallan.
	for m in e.motores:
		ArmamentoNave.de(m.nave).reiniciar_esperas()
	e.torpedos()
	await e._esperar(5.0)
	e._vista(e.centro_flota().lerp(e.POS_ARCA, 0.5), 800.0, -50.0)
	await e._esperar(0.1)
	await e._foto(carpeta, "08_abisal_torpedos_en_camino")
	var sin_torpedos := func(): return e.get_tree().get_nodes_in_group(Torpedo.GRUPO).is_empty()
	var t := await e._hasta(func(): return sin_torpedos.call() or e.arca.torpedos_derribados > 0, 25.0)
	e._vista(e.POS_ARCA, 450.0, -40.0)
	await e._esperar(0.25)
	await e._foto(carpeta, "09_abisal_antiproximidad_del_arca")
	await e._hasta(sin_torpedos, 25.0 - t)
	await e._esperar(0.2)
	await e._foto(carpeta, "10_abisal_torpedos_estallan")
	# 6. El Arca responde: sus fogonazos la delatan desde la oscuridad.
	e.arca_dispara(true)
	e._vista(e.centro_flota().lerp(e.POS_ARCA, 0.5), 1000.0, -55.0)
	await _hasta_ver_arca(10.0)
	await e._foto(carpeta, "11_abisal_el_arca_responde")
	await e._esperar(2.5)
	await e._foto(carpeta, "11b_abisal_estela_enemiga")
	e.arca_dispara(false)
	await e._esperar(3.0)
	# 7. Aliento de Batis: la carga se ve venir, el rayo y la explosión alumbran todo.
	e.aliento()
	var crisol := e._con_aliento(e.motores).nave
	e._vista(crisol.global_position.lerp(e.POS_ARCA, 0.3), 700.0, -35.0)
	await e._esperar(9.0)
	await e._foto(carpeta, "12_abisal_aliento_carga")
	var arm_crisol := ArmamentoNave.de(crisol)
	await e._hasta(func(): return arm_crisol.estado_aliento != ArmamentoNave.EstadoAliento.CARGANDO)
	e._vista(crisol.global_position.lerp(e.POS_ARCA, 0.5), 900.0, -40.0)
	await e._esperar(0.4)
	await e._foto(carpeta, "13_abisal_aliento_rayo")
	await e._esperar(1.2)
	await e._foto(carpeta, "14_abisal_aliento_explosion")
	await e._esperar(2.0)
	await e._foto(carpeta, "15_abisal_aliento_ilumina")
	# 8. Staff y Armchair: el mismo fuego libre en las otras nieblas.
	# Antes, la flota se acerca a unos 450 m para que todas las torretas lleguen
	# (la mediana del Ascua alcanza 750 m y las del flanco lejano quedaban fuera).
	var hacia := e.centro_flota() - e.POS_ARCA
	hacia.y = 0.0
	e.ordenar(e.POS_ARCA + hacia.normalized() * 450.0, MotorNave.rumbo_de(-hacia))
	await e._hasta_llegar(e.grupos.back(), 90.0, false)
	e._impactos.clear()
	e.ordenes.fuego_libre(true)
	e._vista(e.centro_flota().lerp(e.POS_ARCA, 0.5), 850.0, -55.0)
	e.poner_nivel(1)
	await e._esperar(2.0)
	await _hasta_varios_disparando(3, 10.0)
	await e._foto(carpeta, "16_comandante_fuego_libre")
	e.poner_nivel(0)
	await e._esperar(2.0)
	await _hasta_varios_disparando(3, 10.0)
	await e._foto(carpeta, "17_couch_fuego_libre")
	print("Impactos por nave en las capturas 16 y 17: ", e._impactos)
	# 9. Línea, bengala sobre el Arca.
	e.ordenes.fuego_libre(false)
	e.poner_nivel(2)
	await e._esperar(4.0)
	e.lanzar_bengala(e.POS_ARCA)
	await e._hasta(func(): return e.get_tree().get_nodes_in_group(SistemaVision.GRUPO_LUZ).any(
			func(l): return l.get_parent() is Bengala and l.light_energy > 1.0), 30.0)
	await e._esperar(1.0)
	e._vista(e.POS_ARCA, 700.0, -50.0)
	await e._esperar(0.2)
	await e._foto(carpeta, "18_abisal_bengala")
	print("Daño al Arca: %.0f   torpedos derribados por el Arca: %d" % [e.arca.dano_recibido, e.arca.torpedos_derribados])
	print("Impactos por nave: ", e._impactos)
	for l in e._registro:
		print("  ", l)
	e.get_tree().quit()


## Espera a que haya disparos de al menos `n` naves distintas en el agua.
func _hasta_varios_disparando(n: int, tope: float) -> void:
	var varias := func() -> bool:
		var tiradores := {}
		for d in e.partida.get_children():
			if d is DisparoArma and is_instance_valid(d.tirador) and d.tirador != e.arca.nave:
				tiradores[d.tirador] = true
		return tiradores.size() >= n
	await e._hasta(varias, tope)


func _hasta_ver_arca(tope: float) -> void:
	await e._hasta(func(): return e.vision.visibilidad_de(e.arca.nave) >= 0.8, tope)


## El disparo del Aliento en varios momentos (segundos desde que sale el rayo).
## En cada uno se para el juego y se hacen dos fotos: la boca de cerca y el rayo
## entero.
func _capturar_aliento(carpeta: String) -> void:
	await e._esperar(1.5)
	e.aliento()
	var crisol := ArmamentoNave.de(e._con_aliento(e.motores).nave)
	while crisol.segundos_aliento() > 0.05:
		await e.get_tree().process_frame
	await _fotos_aliento(carpeta, crisol, "0_carga_final")
	while crisol.estado_aliento == ArmamentoNave.EstadoAliento.CARGANDO:
		await e.get_tree().process_frame
	var t := 0.0
	for paso in [[0.08, "1_avanza"], [0.35, "2_estalla"], [0.8, "3_sostiene"], [1.2, "4_se_va"], [2.2, "5_burbujas"]]:
		while t < paso[0] - 0.001:
			await e.get_tree().process_frame
			t += e.get_process_delta_time()
		await _fotos_aliento(carpeta, crisol, paso[1])
	await _capturar_aliento_perdido(carpeta, crisol)


## La Apagavelas de un Tenebrario contra el Arca enemiga: los faroles que se
## apagan, el pulso que avanza, el Arca a oscuras y la vuelta de la luz.
func _capturar_apagavelas(carpeta: String) -> void:
	var nave := e.motores[0].nave
	var arm := ArmamentoNave.de(nave)
	e._lineas.visible = false
	e.arcos_visibles = false
	e.vision.activa = false
	await e._esperar(1.5)
	e.aliento()
	e.seleccion.clear()
	var def: ApagavelasDef = arm._aliento.arma
	for s in [1.0, 8.0, 14.5]:
		await e._hasta(func(): return def.segundos_carga - arm.segundos_aliento() >= s)
		await _foto_parada(carpeta, "carga_%04.1fs" % s, nave.global_position, 330.0, -30.0)
	await e._hasta(func(): return arm.estado_aliento != ArmamentoNave.EstadoAliento.CARGANDO)
	var pulso: PulsoApagavelas = null
	for h in e.partida.get_children():
		if h is PulsoApagavelas:
			pulso = h
	for d in [60.0, 250.0, 500.0]:
		await e._hasta(func(): return pulso.frente >= d)
		var donde := pulso.desde + pulso.direccion * pulso.frente
		await _foto_parada(carpeta, "pulso_%03.0fm_cerca" % d, donde, 380.0, -25.0)
		await _foto_parada(carpeta, "pulso_%03.0fm_estrategica" % d, nave.global_position.lerp(e.POS_ARCA, 0.5), 1100.0, -60.0)
	await _foto_parada(carpeta, "arca_1_antes", e.POS_ARCA, 330.0, -30.0)
	await e._hasta(func(): return e.arca.sin_energia(), 5.0)
	print("Apagavelas: el Arca queda %.1f s sin energía" % e.arca.segundos_sin_energia())
	await e._esperar(0.3)
	await _foto_parada(carpeta, "arca_2_alcanzada", e.POS_ARCA, 330.0, -30.0)
	await e._esperar(1.5)
	await _foto_parada(carpeta, "arca_3_a_oscuras", e.POS_ARCA, 330.0, -30.0)
	await e._hasta(func(): return not e.arca.sin_energia())
	await e._esperar(0.3)
	await _foto_parada(carpeta, "arca_4_vuelve", e.POS_ARCA, 330.0, -30.0)


## Una foto con el juego parado.
func _foto_parada(carpeta: String, nombre: String, punto: Vector3, distancia: float, grados: float) -> void:
	e.get_tree().paused = true
	e._vista(punto, distancia, grados)
	# La niebla volumétrica tarda unos fotogramas en asentarse.
	for k in 20:
		await e.get_tree().process_frame
	await e._foto(carpeta, nombre)
	e.get_tree().paused = false


## El mismo disparo hacia donde hay más agua libre: no topa con nada y se deshace.
func _capturar_aliento_perdido(carpeta: String, crisol: ArmamentoNave) -> void:
	await e._esperar(6.0)
	var def: AlientoDef = crisol._aliento.arma
	var mejor := -1.0
	var rumbo := 0.0
	for i in 72:
		crisol.nave.rotation.y = TAU * i / 72.0
		var a: Vector3 = crisol._aliento.anc.global_position
		var b := a - crisol.nave.global_basis.z.normalized() * def.alcance_max
		var corte = RocaBatalla.corte(a, b, RocaBatalla.SALIDA_BOCA)
		var fin: Vector3 = corte if corte != null else b
		if ArmamentoNave.choque_segmento(e.get_tree(), a, fin, crisol.nave, crisol.bando, def.ancho_haz).is_empty() and a.distance_to(fin) > mejor:
			mejor = a.distance_to(fin)
			rumbo = crisol.nave.rotation.y
	crisol.nave.rotation.y = rumbo
	print("Aliento sin blanco: %.0f m de agua libre de %.0f" % [mejor, def.alcance_max])
	# Si ni así cabe entero, se acorta para que acabe en el agua y no en la roca.
	def = def.duplicate()
	def.alcance_max = minf(def.alcance_max, mejor - 60.0)
	var boca: Vector3 = crisol._aliento.anc.global_position
	var proa := -crisol.nave.global_basis.z.normalized()
	crisol._aliento.disparar(def)
	var t := 0.0
	for paso in [[0.75, "1_lejos"], [1.5, "2_se_estrecha"], [2.6, "3_burbujas"]]:
		while t < paso[0]:
			await e.get_tree().process_frame
			t += e.get_process_delta_time()
		e.get_tree().paused = true
		for v in [["entero", 0.5, 1900.0], ["punta", 0.8, 500.0]]:
			e._vista(boca + proa * def.alcance_max * v[1], v[2], -45.0)
			for k in 20:
				await e.get_tree().process_frame
			await e._foto(carpeta, "perdido_%s_%s" % [v[0], paso[1]])
		e.get_tree().paused = false


## La flota de 20 dispara 30 s de proa y otros 30 s en ángulo: cuenta los
## disparos de las naves con torretas a proa y a popa y las enseña de cerca.
func _capturar_angulo(carpeta: String) -> void:
	e.vision.activa = false
	e._luz.visible = true
	e._lineas.visible = false
	e.arcos_visibles = false
	for en_angulo in [false, true]:
		e.crear_flota(20)
		var dobles: Array[MotorNave] = []
		dobles.assign(e.motores.filter(func(m): return ArmamentoNave.de(m.nave).se_angula))
		# Todas a tiro y mirando al Arca.
		var hacia := e.centro_flota() - e.POS_ARCA
		hacia.y = 0.0
		e.ordenar(e.POS_ARCA + hacia.normalized() * 500.0, MotorNave.rumbo_de(-hacia))
		await e._hasta_llegar(e.grupos.back(), 90.0, false)
		for m in dobles:
			ArmamentoNave.de(m.nave).se_angula = en_angulo
		e.ordenes.fuego_libre(true)
		await e._esperar(8.0)
		for m in dobles:
			ArmamentoNave.de(m.nave).disparos_hechos = 0
		await e._esperar(30.0)
		var caso := "en_angulo" if en_angulo else "de_proa"
		var total := 0
		for m in dobles:
			var arm := ArmamentoNave.de(m.nave)
			total += arm.disparos_hechos
			print("  %s %s: blanco a %.0f° de la proa y %.0f m, a %.0f m de su puesto, %d disparos" % [caso, m.nave.name, absf(arm.angulo_a_objetivo()), MotorNave.distancia_plana(m.nave.global_position, e.POS_ARCA), m.falta(), arm.disparos_hechos])
		print("Ángulo de tiro, %s: %d disparos en 30 s de %d naves" % [caso, total, dobles.size()])
		e._vista(MotorNave.centro_de(dobles), 420.0, -65.0)
		await e._esperar(0.5)
		await e._foto(carpeta, "angulo_" + caso)
		e.ordenes.fuego_libre(false)


## La bengala sobre el Arca y su brasa cayendo, de cerca, en varios momentos
## (segundos desde que se enciende).
func _capturar_bengala(carpeta: String) -> void:
	await e._esperar(1.5)
	e.poner_nivel(2)
	e._vista(e.POS_ARCA, 420.0, -30.0)
	var bengala := e.lanzar_bengala(e.POS_ARCA + Vector3(0, 0, 60))
	while not bengala.encendida():
		await e.get_tree().process_frame
	var t := 0.0
	for s in [1.0, 4.0, 4.3, 7.0, 10.0, 13.0, 15.5]:
		while t < s:
			await e.get_tree().process_frame
			t += e.get_process_delta_time()
		await e._foto(carpeta, "bengala_%04.1fs" % s)


func _fotos_aliento(carpeta: String, crisol: ArmamentoNave, nombre: String) -> void:
	var boca: Vector3 = crisol._aliento.anc.global_position
	for v in [["boca", boca, 260.0, -35.0], ["rayo", boca.lerp(crisol.punto_objetivo_aliento(), 0.5), 800.0, -45.0]]:
		await _foto_parada(carpeta, "%s_%s" % [v[0], nombre], v[1], v[2], v[3])


## Un Ascua, un Martillo y el Crisol se hunden uno tras otro: de cerca, paso a
## paso, y al final los tres pecios desde la cámara estratégica.
func _capturar_hundimiento(carpeta: String) -> void:
	e._lineas.visible = false
	e.arcos_visibles = false
	e.seleccion.clear()
	var elegidas: Array[MotorNave] = []
	for d in [e.ASCUA, e.MARTILLO, e.CRISOL]:
		for m in e.motores:
			if ArmamentoNave.de(m.nave).diseno == d:
				elegidas.append(m)
				break
	for m in elegidas:
		var n := m.nave
		var arm := ArmamentoNave.de(n)
		var nombre := arm.diseno.casco.nombre.to_lower()
		e._vista(n.global_position, maxf(m.largo * 2.2, 70.0), -28.0)
		# A media altura de la caída, para que quepan la nave a flote y el pecio.
		e._pivote.position.y = n.global_position.y * 0.5
		await e._esperar(1.0)
		await e._foto(carpeta, "%s_0_antes" % nombre)
		var y := n.global_position.y
		arm.recibir_dano(arm.casco_max())
		var h: Hundimiento = n.get_node("Hundimiento")
		for paso in [[0.3, "1_revienta"], [1.5, "2_agonia"], [3.0, "3_cae"]]:
			await e._esperar(paso[0])
			await e._foto(carpeta, "%s_%s" % [nombre, paso[1]])
		while not h.posada_en_el_fondo():
			await e.get_tree().process_frame
		await e._esperar(1.0)
		await e._foto(carpeta, "%s_4_toca_fondo" % nombre)
		await e._esperar(Hundimiento.RESCOLDO + 1.0)
		await e._foto(carpeta, "%s_5_pecio" % nombre)
		print("%s: cayó %.1f m, suelo a %.1f, pecio a %.1f, alto del casco %.1f" % [nombre, y - n.global_position.y, RocaBatalla.altura_suelo(n.global_position), n.global_position.y, arm.caja.size.y])
	e._vista(_centro_pecios(), 700.0, -55.0)
	await e._esperar(0.5)
	await e._foto(carpeta, "9_pecios_estrategica")
	e._luz.visible = true
	await e._esperar(0.3)
	await e._foto(carpeta, "9_pecios_con_luz_de_trabajo")


## Centro de los pecios que hay en la escena.
func _centro_pecios() -> Vector3:
	var c := Vector3.ZERO
	var lista := e.get_tree().get_nodes_in_group(Hundimiento.GRUPO)
	for n in lista:
		c += n.global_position
	return c / maxf(lista.size(), 1)
