## Ratón, teclado y avisos dentro de la batalla.
extends "res://pruebas/base_pruebas.gd"


func todas() -> void:
	await _prueba_arrastre()
	await _prueba_punteria_bengalas()
	await _prueba_punteria_aliento()
	await _prueba_controles_batalla()
	await _prueba_alto_el_fuego()
	await _prueba_ayuda_en_batalla()


## El botón de ayuda para la batalla, abre el glosario encima y, al cerrarlo, la deja como estaba.
func _prueba_ayuda_en_batalla() -> void:
	print("Ayuda en batalla")
	var e: Node = load("res://escenas/batalla_ataque.tscn").instantiate()
	arbol.root.add_child(e)
	await _avanzar(0.2)
	var hud: HudBatalla = e.hud
	# Una nave de la batalla justo donde sale la flota de la práctica, que tiene su propio mundo.
	var estorbo: Node3D = e.motores[0].nave
	estorbo.global_position = Vector3(0, e.PLANO, 0)
	# Con una salva a medias: el resto no puede salir durante la pausa.
	var en_salva := ArmamentoNave.de(e.motores[-1].nave)
	var tubos := en_salva.lanzar_torpedos()
	hud._botones["ayuda"].pressed.emit()
	await arbol.process_frame
	var g: Node = hud._glosario.get_child(0)
	var p: PracticaFormaciones = g.practica
	_comprobar(arbol.paused and p.can_process() and not e.can_process() and arbol.root.disable_3d, "el botón para la batalla y abre el glosario, que sigue vivo")
	var otras: Array = p.motores[0].esquive.otras()
	_comprobar(otras.size() == p.motores.size() - 1 and otras.all(func(m): return m in p.motores), "las naves de la práctica no esquivan a las de la batalla (ven %d)" % otras.size())
	_comprobar(p.motores.all(func(m): return not ArmamentoNave.de(m.nave).is_physics_processing()), "ni disparan a sus torpedos")
	var antes: Array = [hud._t_batalla, e.motores.map(func(m): return m.nave.global_transform)]
	var nave_practica := p.motores[0].nave
	var salida := nave_practica.global_position
	p.ordenar(Vector3(200, 0, 0), NAN, GrupoFlota.TODA)
	await _avanzar(2.0)
	_comprobar(MotorNave.distancia_plana(nave_practica.global_position, salida) > 1.0, "con la batalla en pausa, la práctica obedece")
	var en_agua := arbol.get_nodes_in_group(Torpedo.GRUPO).size()
	_comprobar(tubos > 1 and en_agua < tubos, "ni salen los torpedos que faltaban de una salva (%d de %d en el agua)" % [en_agua, tubos])
	_comprobar([hud._t_batalla, e.motores.map(func(m): return m.nave.global_transform)] == antes, "y la batalla no se mueve")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	arbol.root.push_input(esc)
	_comprobar(arbol.paused, "hasta que se van las naves de la práctica, la batalla no sigue")
	for i in 3:
		await arbol.process_frame
	_comprobar(not arbol.paused and not arbol.root.disable_3d and not is_instance_valid(hud._glosario) and hud._pausa == null, "Esc cierra el glosario y la batalla sigue, sin el panel de pausa")
	_comprobar(not is_instance_valid(nave_practica) and arbol.get_nodes_in_group(MotorNave.GRUPO).all(func(n): return e.is_ancestor_of(n)), "sin naves de la práctica en ella")
	hud.abrir_glosario()
	await arbol.process_frame
	_comprobar(arbol.paused and is_instance_valid(hud._glosario), "y se puede volver a abrir")
	hud.cerrar_glosario()
	for i in 3:
		await arbol.process_frame
	e.queue_free()
	await arbol.process_frame


## El alto el fuego se mantiene: el disparo automático no lo deshace.
func _prueba_alto_el_fuego() -> void:
	print("Alto el fuego")
	var e: Node = load("res://escenas/batalla_ataque.tscn").instantiate()
	arbol.root.add_child(e)
	await arbol.process_frame
	e.vision.activa = false  # sin niebla: el enemigo siempre está a la vista
	var m: MotorNave = e.motores[0]
	var lista: Array[MotorNave] = [m]
	e.seleccion = lista
	var arm := ArmamentoNave.de(m.nave)
	# Blanco quieto y a tiro.
	var blanco: MotorNave = e.martillo_enemigo
	blanco.parar()
	blanco.process_mode = Node.PROCESS_MODE_DISABLED
	e.set_process(false)
	var alcance: float = arm.alcance_principal()
	blanco.nave.global_position = m.nave.global_position + Vector3(alcance * 0.5, 0, 0)
	e.ordenes.revisar_ya()
	e.ordenes.revisar(0.1)
	_comprobar(arm.fuego_libre, "sin orden dispara sola al enemigo a tiro")
	e.ordenes.alternar_fuego()
	_comprobar(not arm.fuego_libre and not e.ordenes.puede_disparar(m), "el alto el fuego la calla")
	e.ordenes.revisar(1.0)
	_comprobar(not arm.fuego_libre, "sigue callada tras la revisión del disparo automático")
	var antes := arm.disparos_hechos
	await _avanzar(5.0)
	_comprobar(arm.disparos_hechos == antes, "ni un disparo en 5 s con el enemigo a tiro")
	e.ordenar(m.nave.global_position + Vector3(0, 0, 60))
	e.ordenes.revisar(1.0)
	_comprobar(not arm.fuego_libre, "sigue callada tras una orden de movimiento")
	e.ordenes.alternar_fuego()
	e.ordenes.revisar(1.0)
	_comprobar(arm.fuego_libre, "al levantarlo vuelve a disparar sola")
	# Con el enemigo fuera de alcance, el botón también apaga (no enciende).
	blanco.nave.global_position = m.nave.global_position + Vector3(alcance * 5.0, 0, 0)
	e.ordenes.revisar(1.0)
	e.ordenes.alternar_fuego()
	blanco.nave.global_position = m.nave.global_position + Vector3(alcance * 0.5, 0, 0)
	e.ordenes.revisar(1.0)
	_comprobar(not arm.fuego_libre, "el alto el fuego dado sin nadie a tiro también vale")
	e.ordenes.atacar(blanco.nave)
	_comprobar(arm.fuego_libre, "una orden de ataque levanta el alto el fuego")
	e.ordenes.alternar_fuego()
	e.ordenes.revisar(1.0)
	_comprobar(not arm.fuego_libre and e.ordenes.atacantes.has(m), "callada conserva el objetivo marcado")
	e.ordenes.alternar_fuego()
	_comprobar(arm.fuego_libre and arm.objetivo == blanco.nave, "al levantarlo sigue con su objetivo")
	e.torpedos(lista)
	e.ordenes.alternar_fuego()
	_comprobar(not arm._torpedos_al_apuntar and not arm.orientar, "anula los torpedos que esperaban a girar")
	e.queue_free()
	await arbol.process_frame


func _prueba_punteria_bengalas() -> void:
	print("Apuntar varias bengalas")
	var e: Node = load("res://escenas/batalla_ataque.tscn").instantiate()
	arbol.root.add_child(e)
	await arbol.process_frame
	e.set_process(false)
	var b: PunteriaBengalas = e.bengalas
	b.set_process(false)
	var def: ProyectilDef = load("res://datos/proyectiles/bengala.tres")
	_comprobar(def.duracion_luz_impacto == 12.0 and def.recarga_bengala == 15.0, "arde 12 s y recarga en 15 s")
	e.seleccion = e.motores.slice(0, 3)
	# Separados más que RADIO_CLIC en píxeles fijos: la ventana sin pantalla es diminuta.
	var centro: Vector2 = arbol.root.get_visible_rect().size * 0.5
	var donde := [centro - Vector2(40, 0), centro, centro + Vector2(40, 0)]
	var en_agua := func() -> int: return e.partida.get_children().filter(func(n): return n is Bengala and not n.is_queued_for_deletion()).size()
	var recargar := func() -> void:
		for m in e.motores:
			ArmamentoNave.de(m.nave).espera_bengala = 0.0
	var donde_estaba: Vector3 = e._pivote.position
	b.alternar()
	_comprobar(b.activa and b.disponibles() == 3, "una bengala por nave elegida")
	_clic(b, donde[0])
	_clic(b, donde[1])
	_comprobar(b.zonas.size() == 2 and en_agua.call() == 0, "el clic izquierdo pone zonas sin disparar")
	_clic(b, donde[1], MOUSE_BUTTON_RIGHT)
	_comprobar(b.zonas.size() == 1 and b.activa, "el derecho quita la última")
	# Con los dos botones se mueve el mapa: ni pone ni quita zonas, sea cual sea el primero.
	for orden in [[MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT], [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_LEFT]]:
		_dos_botones(e._unhandled_input, orden, donde[1], Vector2(30, 0))
		_comprobar(b.zonas.size() == 1 and b.activa, "mover el mapa con los dos botones no toca las zonas")
	e._pivote.position = donde_estaba
	_clic(b, donde[1])
	_clic(b, donde[2])
	_clic(b, donde[0])
	_comprobar(not b.activa and en_agua.call() == 3 and b.disponibles() == 0, "con todas puestas, el siguiente clic dispara")
	_comprobar(b.entrada(_evento_clic(donde[0], MOUSE_BUTTON_LEFT, true)), "un doble clic al disparar no mueve la flota")
	b.alternar()
	_comprobar(not b.activa, "sin bengalas cargadas no se activa")
	ArmamentoNave.de(e.motores[0].nave)._physics_process(14.9)
	_comprobar(b.disponibles() == 0, "a los 14,9 s sigue recargando")
	ArmamentoNave.de(e.motores[0].nave)._physics_process(0.2)
	_comprobar(b.disponibles() == 1, "a los 15 s vuelve a tener una")
	recargar.call()
	var salva := b.ultima_salva.duplicate()
	b.alternar()
	_clic(b, donde[1])
	_clic(b, donde[1], MOUSE_BUTTON_LEFT, true)
	_comprobar(not b.activa and en_agua.call() == 6 and b.ultima_salva == salva, "el doble clic repite las últimas zonas")
	recargar.call()
	b.alternar()
	_clic(b, donde[0])
	_clic(b, donde[2])
	_clic(b, donde[2], MOUSE_BUTTON_LEFT, true)
	_comprobar(en_agua.call() == 8 and b.ultima_salva.size() == 2, "otro clic sobre la última zona dispara solo las puestas, aunque sea rápido")
	recargar.call()
	b.alternar()
	_clic(b, donde[0], MOUSE_BUTTON_RIGHT)
	_comprobar(not b.activa and en_agua.call() == 8, "el derecho sin zonas sale sin disparar")
	_comprobar(not AjustesBatalla.PERFILES[2].mostrar_alcance_bengala and AjustesBatalla.PERFILES[1].mostrar_alcance_bengala and AjustesBatalla.PERFILES[0].mostrar_alcance_bengala, "el alcance se enseña en todos los niveles menos en Línea")
	e.queue_free()
	await arbol.process_frame


## El botón Aliento sin naves elegidas: pasa de un Arca a otra y se elige a dónde dispara.
func _prueba_punteria_aliento() -> void:
	print("Apuntar el Aliento entre Arcas")
	var pantalla := _pantalla_de_prueba()
	var e: Node = load("res://escenas/batalla_ataque.tscn").instantiate()
	pantalla.add_child(e)
	await arbol.process_frame
	e.set_process(false)
	var p: PunteriaAliento = e.punteria_aliento
	var crisol: MotorNave = e.arcas()[0]
	var otra: MotorNave = e._nave(e.TENEBRARIO, e.salida() + Vector3(0, 0, 500))
	e.motores.append(otra)
	var en_camara := func(m: MotorNave) -> bool: return MotorNave.distancia_plana(e._pivote.position, m.nave.global_position) < 0.1
	e.seleccion.clear()
	var vistas := []
	for i in 3:
		e.aliento()
		vistas.append(p.arca)
		_comprobar(p.activa() and en_camara.call(p.arca), "pulsación %d: apunta con la cámara en %s" % [i + 1, p.arca.nave.name])
	_comprobar(vistas == [crisol, otra, crisol] and e.seleccion.is_empty(), "pasa de una a otra, vuelve a la primera y no elige nada")
	var arm := ArmamentoNave.de(crisol.nave)
	_comprobar(arm.estado_aliento == ArmamentoNave.EstadoAliento.LISTO, "solo con apuntar no carga")
	RocaBatalla.mapa = null
	var enemiga: MotorNave = e.martillo_enemigo
	for m: MotorNave in e.motores:
		if m != crisol:
			m.nave.global_position += Vector3(0, 0, 3000)
	enemiga.nave.global_position = crisol.nave.global_position + Vector3(0, 0, -800)
	await _avanzar(0.1)
	_comprobar(not e._visible(enemiga.nave) and not p.trayecto(Vector3.FORWARD).choca, "el trazo no delata a un enemigo oculto")
	e.vision.activa = false
	var t := p.trayecto(Vector3.FORWARD)
	_comprobar(t.choca and absf(t.hasta.z - enemiga.nave.global_position.z) < 100.0, "y se para en uno a la vista")
	e.vision.activa = true
	# A un punto del agua, sin enemigo debajo: la nave gira hacia él y el derecho cancela.
	var pos := Vector2(960, 850)
	var punto: Vector3 = e.punto_bajo_raton(pos)
	arm.objetivo = null
	_clic(p, pos)
	_comprobar(arm.estado_aliento == ArmamentoNave.EstadoAliento.CARGANDO and not p.activa(), "el clic izquierdo dispara y deja de apuntar")
	var antes := absf(arm.angulo_a_objetivo())
	await _avanzar(1.0)
	_comprobar(arm.punto_objetivo_aliento().is_equal_approx(punto) and absf(arm.angulo_a_objetivo()) < antes - 3.0, "gira hacia el punto elegido (de %.0f° a %.0f°)" % [antes, absf(arm.angulo_a_objetivo())])
	e.aliento()
	e.aliento()
	_comprobar(p.arca == crisol, "se puede volver al Arca que carga")
	_clic(p, pos, MOUSE_BUTTON_RIGHT)
	_comprobar(arm.estado_aliento == ArmamentoNave.EstadoAliento.LISTO and not arm.orientar and p.activa(), "el derecho cancela la carga y sigue apuntando")
	_clic(p, pos, MOUSE_BUTTON_RIGHT)
	_comprobar(not p.activa(), "otro derecho sale")
	e.aliento()
	e.seleccion.append(crisol)
	_comprobar(not p.activa(), "elegir una nave sale")
	pantalla.queue_free()
	await arbol.process_frame


## Doble Retroceso, la F con y sin nave elegida y el panel de órdenes.
func _prueba_controles_batalla() -> void:
	print("Cámara y panel de órdenes")
	var pantalla := _pantalla_de_prueba()
	var e: Node = load("res://escenas/batalla_ataque.tscn").instantiate()
	pantalla.add_child(e)
	await arbol.process_frame
	e.set_process(false)
	var pulsar := func(tecla: Key, eco := false) -> void:
		var t := InputEventKey.new()
		t.keycode = tecla
		t.pressed = true
		t.echo = eco
		e._unhandled_input(t)
	var lejos_de := func(p: Vector3) -> float: return MotorNave.distancia_plana(e._pivote.position, p)
	var distancia: float = e._distancia
	var inclinacion: float = e._brazo.rotation.x
	var desordenar := func() -> void:
		e._vista(Vector3(900, 0, 900), 300.0, -20.0)
		e._pivote.rotation.y = 1.0
	desordenar.call()
	pulsar.call(KEY_BACKSPACE)
	pulsar.call(KEY_BACKSPACE, true)
	_comprobar(e._distancia == 300.0, "un solo Retroceso, aunque se mantenga pulsado, no toca la cámara")
	pulsar.call(KEY_BACKSPACE)
	_comprobar(is_equal_approx(e._distancia, distancia) and is_equal_approx(e._brazo.rotation.x, inclinacion) and e._pivote.rotation.y == 0.0
			and lejos_de.call(MotorNave.centro_de(e.motores)) < 0.1, "dos seguidos vuelven a la vista del principio, sobre la flota")
	desordenar.call()
	pulsar.call(KEY_BACKSPACE)
	await arbol.create_timer(MandoCamara.DOBLE_MS / 1000.0 + 0.1).timeout
	pulsar.call(KEY_BACKSPACE)
	_comprobar(e._distancia == 300.0, "dos Retrocesos separados no cuentan")
	e.seleccion.assign([e.motores[-1]])
	pulsar.call(KEY_F)
	_comprobar(lejos_de.call(e.motores[-1].nave.global_position) < 0.1, "F va a la nave elegida")
	e.seleccion.clear()
	pulsar.call(KEY_F)
	var crisol: MotorNave = e.motores.filter(func(m): return ArmamentoNave.de(m.nave).diseno.casco.tonelaje == Tipos.Tonelaje.INSIGNIA)[0]
	_comprobar(lejos_de.call(crisol.nave.global_position) < 0.1 and e.seleccion.is_empty(), "sin nada elegido, F va al Arca y no elige nada")
	var hud: HudBatalla = e.hud
	var panel := hud._ordenes
	var abierto := panel.get_rect()
	hud.plegar_ordenes()
	_comprobar(panel.size.y < 80.0 and panel.get_rect().end.is_equal_approx(abierto.end), "plegado queda la cabecera en su esquina (%s)" % panel.get_rect())
	hud.plegar_ordenes()
	_comprobar(panel.get_rect().is_equal_approx(abierto), "al abrirlo vuelve a su sitio")
	var arrastre := InputEventMouseMotion.new()
	arrastre.button_mask = MOUSE_BUTTON_MASK_LEFT
	arrastre.relative = Vector2(-300, -200)
	hud._arrastrar_ordenes(arrastre)
	_comprobar(panel.position.is_equal_approx(abierto.position + arrastre.relative), "se arrastra por la cabecera")
	arrastre.relative = Vector2(-5000, -5000)
	hud._arrastrar_ordenes(arrastre)
	_comprobar(panel.position == Vector2.ZERO, "y no se sale de la pantalla")
	hud.plegar_ordenes()
	_comprobar(panel.position == Vector2.ZERO, "plegado arriba a la izquierda, se queda ahí")
	pantalla.queue_free()
	await arbol.process_frame


## `b`: PunteriaBengalas o PunteriaAliento.
func _clic(b: Object, pos: Vector2, boton := MOUSE_BUTTON_LEFT, doble := false) -> void:
	var c := _evento_clic(pos, boton, doble)
	b.entrada(c)
	c.pressed = false
	c.double_click = false
	b.entrada(c)


## Arrastrar con el botón derecho en la escena de verdad, con su cámara y su mapa.
func _prueba_arrastre() -> void:
	print("Frente al arrastrar")
	var escena: Node = load("res://escenas/prueba_movimiento.tscn").instantiate()
	var pantalla := _pantalla_de_prueba()
	pantalla.add_child(escena)
	await arbol.process_frame
	escena.set_process(false)
	for nodo in escena.motores + escena.grupos:
		nodo.set_physics_process(false)
	var camara: Camera3D = escena.camara
	var medio: Vector2 = escena.get_viewport().get_visible_rect().size * 0.5
	# Hacia dónde mira en pantalla lo que se pide arrastrando de `a` a `b`.
	var mira := func(a: Vector2, b: Vector2) -> Vector2:
		escena._der_desde = escena.punto_bajo_raton(a)
		escena._der_pantalla = a
		var v: Dictionary = escena._vista_arrastre(b)
		if v.is_empty():
			return Vector2.ZERO
		var c: Vector3 = v.centro
		return (camara.unproject_position(c + MotorNave.dir_de(v.rumbo) * 20.0) - camara.unproject_position(c)).normalized()
	# Con la flota a cada lado del arrastre: las ocho direcciones se pueden pedir
	# y no dependen de dónde esté la flota.
	escena.seleccion = escena.motores.duplicate()
	var bien := true
	for lado in [Vector3.ZERO, Vector3(0, 0, 500), Vector3(0, 0, -500), Vector3(500, 0, 0), Vector3(-500, 0, 0)]:
		escena._pivote.position = escena.SALIDA + lado
		for i in 8:
			var dir := Vector2.RIGHT.rotated(TAU * i / 8.0)
			var m: Vector2 = mira.call(medio - dir * 60.0, medio + dir * 60.0)
			# El frente queda a la izquierda del arrastre (de izquierda a derecha, al fondo).
			bien = bien and m.dot(dir.rotated(-PI * 0.5)) > 0.85
	_comprobar(bien, "varias naves: se puede pedir cualquier frente, esté donde esté la flota")
	# Una sola, lejos de ella: va a donde empieza el arrastre y mira al cursor.
	escena.seleccion.assign([escena.motores[-1]])
	var nave: MotorNave = escena.motores[-1]
	escena._pivote.position = nave.nave.global_position * Vector3(1, 0, 1) + Vector3(300, 0, 300)
	var malas := PackedStringArray()
	for i in 8:
		var dir := Vector2.RIGHT.rotated(TAU * i / 8.0)
		var m: Vector2 = mira.call(medio, medio + dir * 100.0)
		var v: Dictionary = escena._vista_arrastre(medio + dir * 100.0)
		if m.dot(dir) <= 0.98 or not v.centro.is_equal_approx(escena._der_desde):
			malas.append("%s: mira a %s, va a %s en vez de %s" % [dir, m, v.centro, escena._der_desde])
	_comprobar(malas.is_empty(), "una sola nave: va a donde empieza el arrastre y mira hacia el cursor %s" % "; ".join(malas))
	# Empezando sobre ella: gira en el sitio.
	var sitio := nave.nave.global_position
	escena._pivote.position = Vector3(sitio.x, 0, sitio.z)
	var sobre := camara.unproject_position(sitio)
	mira.call(sobre, sobre + Vector2(-150, 0))
	escena._soltar_derecho(sobre + Vector2(-150, 0))
	var g: GrupoFlota = escena._grupo_exacto()
	g.set_physics_process(false)
	var lejos := 0.0
	for k in 600:
		g.paso(1.0 / 60.0)
		nave.paso(1.0 / 60.0)
		lejos = maxf(lejos, nave.nave.global_position.distance_to(sitio))
	var final := camara.unproject_position(nave.nave.global_position + nave.proa() * 20.0) - camara.unproject_position(nave.nave.global_position)
	_comprobar(final.normalized().x < -0.98 and lejos < 5.0, "arrastrando desde la propia nave, gira en el sitio (se movió %.1f m)" % lejos)
	# Con la cámara tumbada y el cursor por encima del horizonte no se pierde.
	escena._brazo.rotation.x = deg_to_rad(-15.0)
	var arriba := Vector2(medio.x, 1.0)
	_comprobar(escena.punto_bajo_raton(arriba) == null and mira.call(medio, arriba).y < -0.9, "con el cursor por encima del horizonte sigue apuntando")
	# Los dos botones a la vez: el mapa sigue al ratón, sin elegir ni dar órdenes.
	escena._der_desde = null
	escena.seleccion = escena.motores.duplicate()
	for orden in [[MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT], [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_LEFT]]:
		escena._vista(escena.SALIDA, 1400.0, -55.0)
		var agarrado: Vector3 = escena._pivote.global_position
		var destinos: Array = escena.motores.map(func(m: MotorNave) -> Vector3: return m.destino())
		_dos_botones(escena._unhandled_input, orden, medio, Vector2(40, 30))
		var error := camara.unproject_position(agarrado).distance_to(medio + Vector2(40, 30))
		_comprobar(error < 3.0, "con los dos botones el mapa sigue al ratón (a %.1f px)" % error)
		_comprobar(escena.seleccion.size() == escena.motores.size() and not escena._recuadro.visible \
				and destinos == escena.motores.map(func(m: MotorNave) -> Vector3: return m.destino()), "y ni cambia la selección ni mueve la flota")
	escena._vista(escena.SALIDA, 1400.0, -55.0)
	_prueba_recuadro("batalla", escena, escena._unhandled_input)
	pantalla.queue_free()
	await arbol.process_frame
