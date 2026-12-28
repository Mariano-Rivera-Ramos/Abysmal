## Título, selección de rango y glosario.
extends "res://pruebas/base_pruebas.gd"


func todas() -> void:
	await _prueba_glosario()
	await _prueba_titulo()


## Espera a que la escena actual sea `ruta` (tope: 10 s).
func _hasta_escena(ruta: String) -> bool:
	var fin := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < fin:
		await arbol.process_frame
		if arbol.current_scene and arbol.current_scene.scene_file_path == ruta:
			return true
	return false


## Al cambiar de nave la cámara del título hace zoom, y el ratón la gira y la acerca.
func _prueba_vitrina_titulo(t: Node) -> void:
	var f: Node = t._fondo
	f.dique.vaiven = 0.0
	var segundos: float = f.dique.SEGUNDOS_ZOOM + 0.3
	await arbol.create_timer(segundos).timeout
	var cerca: float = f.dique._distancia
	t.cambiar_nave(1)
	_comprobar(is_equal_approx(f.dique._distancia, cerca), "el Crisol sale con la cámara donde estaba (a %.1f m, y estaba a %.1f)" % [f.dique._distancia, cerca])
	var rueda := InputEventMouseButton.new()
	rueda.button_index = MOUSE_BUTTON_WHEEL_UP
	rueda.pressed = true
	f._unhandled_input(rueda)
	_comprobar(is_equal_approx(f.dique._distancia, cerca), "la rueda espera a que acabe el zoom (%.1f m)" % f.dique._distancia)
	await arbol.create_timer(segundos).timeout
	var lejos: float = f.dique._distancia
	_comprobar(lejos > cerca * 5.0, "y luego se aleja hasta encuadrarlo (de %.0f a %.0f m)" % [cerca, lejos])
	t.cambiar_nave(-1)
	await arbol.create_timer(segundos).timeout
	_comprobar(is_equal_approx(f.dique._distancia, cerca), "al volver a la Vigilia se acerca (%.1f m)" % f.dique._distancia)
	var guinada: float = f.dique._guinada
	var arrastre := InputEventMouseMotion.new()
	arrastre.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	arrastre.relative = Vector2(100, 0)
	f._unhandled_input(arrastre)
	_comprobar(not is_equal_approx(f.dique._guinada, guinada), "arrastrar gira la nave (guiñada %.2f)" % f.dique._guinada)
	f._unhandled_input(rueda)
	_comprobar(f.dique._distancia < cerca, "la rueda la acerca (de %.1f a %.1f m)" % [cerca, f.dique._distancia])


## Un rango por nivel de dificultad, y los pendientes a la vista.
func _prueba_seleccion_rango(s: Node) -> void:
	_comprobar(s.botones.size() == s.PERFILES.size() and s.botones[2].has_focus(), "un rango por dificultad, con Línea marcado la primera vez")
	for i in s.RANGOS.size():
		var r: RangoDef = s.RANGOS[i]
		var pendientes: int = r.reglas.values().count(false) + int(not r.conducta_lista)
		var textos := _textos(s.columnas[i])
		_comprobar(textos.contains(s.PERFILES[i].nombre) and textos.count(s.PRONTO) == pendientes, "%s avisa de lo que falta (%d)" % [s.PERFILES[i].nombre, pendientes])
	# Sin pantalla, la ventana mide 64 px: se mide con la más pequeña del juego.
	var antes := arbol.root.size
	arbol.root.size = Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"), ProjectSettings.get_setting("display/window/size/viewport_height"))
	await arbol.process_frame
	await arbol.process_frame
	_comprobar(s.volver.get_global_rect().end.y <= s.size.y, "y todo cabe en la pantalla (ventana de %s)" % s.size)
	arbol.root.size = antes
	await _prueba_practica_rango(s.practicas)


const DEPRISA := 8.0


## Cada pantallita: su luz, su enemigo que ataca a su manera, y vuelta a empezar.
func _prueba_practica_rango(practicas: Array[PracticaRango]) -> void:
	for i in practicas.size():
		var p := practicas[i]
		_comprobar(p.perfil == load("res://escenas/seleccion_rango.gd").PERFILES[i] and p._vision._unidades().size() == p.motores.size() + p.enemigas.size(),
			"la pantallita de %s lleva su niebla y solo ve sus naves" % p.perfil.nombre)
	# Mismos pasos de física, DEPRISA veces más seguidos.
	var ritmo := Engine.physics_ticks_per_second
	Engine.time_scale = DEPRISA
	Engine.physics_ticks_per_second = int(ritmo * DEPRISA)
	practicas[0]._empezar()
	practicas[1]._empezar()
	practicas[1].ordenar(practicas[1].centro + Vector3(-230, 0, 0))
	await _avanzar(11.0 / DEPRISA)
	_comprobar(practicas[1].fase == PracticaRango.Fase.RONDA, "en Staff, quieto o en sigilo no te descubren")
	practicas[1].ordenar(practicas[1].centro, NAN, GrupoFlota.TODA)
	await _avanzar(5.0 / DEPRISA)
	_comprobar(practicas[1].fase == PracticaRango.Fase.ATAQUE, "a toda máquina te oyen y atacan")
	practicas[2]._empezar()
	for p in practicas:
		await _hasta_fase(p, PracticaRango.Fase.ATAQUE)
		_comprobar(p.fase == PracticaRango.Fase.ATAQUE, "en %s, el enemigo acaba atacando" % p.perfil.nombre)
		_comprobar(p.enemigas.all(func(m: MotorNave) -> bool: return ArmamentoNave.de(m.nave).objetivo in p.motores.map(func(o: MotorNave) -> Node3D: return o.nave)), "y dispara a tus naves")
	await _hasta_fase(practicas[2], PracticaRango.Fase.RONDA)
	_comprobar(practicas[2].fase == PracticaRango.Fase.RONDA and practicas[2].motores.size() == PracticaRango.NAVES.size(), "y vuelve a empezar")
	var burbujas: Array = []
	for p: PracticaRango in practicas:
		burbujas.append(p._pantalla.find_children("Rafagas*", "GPUParticles3D", true, false).size())
	_comprobar(not burbujas.has(0), "cada una con las chispas y burbujas de sus impactos %s" % [burbujas])
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = ritmo


func _hasta_fase(p: PracticaRango, fase: PracticaRango.Fase) -> void:
	for i in 90:
		if p.fase == fase:
			return
		await _avanzar(0.5 / DEPRISA)


## Pulsa la entrada del título con ese texto.
func _entrar(texto: String) -> void:
	for b: Button in arbol.current_scene.botones:
		if b.text == texto:
			b.pressed.emit()
			return
	_comprobar(false, "el título tiene la entrada %s" % texto)


## El título lleva a cada escena y desde ellas se vuelve.
func _prueba_titulo() -> void:
	print("Pantalla de título")
	const TITULO := "res://escenas/titulo.tscn"
	_comprobar(ProjectSettings.get_setting("application/run/main_scene") == TITULO, "el juego arranca en el título")
	arbol.change_scene_to_file(TITULO)
	_comprobar(await _hasta_escena(TITULO), "el título se abre")
	var t := arbol.current_scene
	_comprobar(t.botones.size() == 6 and t.botones[0].has_focus() and not t._fondo._ui.visible, "seis entradas, la primera marcada, y el dique sin interfaz")
	var version: String = ProjectSettings.get_setting("application/config/version")
	_comprobar(t._version.text == "v" + version and FileAccess.get_file_as_string("res://VERSIONES.md").contains("\n## %s " % version), "enseña la versión %s, que está en VERSIONES.md" % version,
		"la versión se cierra a la vez en project.godot y en VERSIONES.md")
	t.cambiar_nave(-1)
	await arbol.create_timer(0.7).timeout
	_comprobar(t._fondo._diseno().casco.nombre == "Vigilia" and t._nombre_nave.text == "VIGILIA", "la flecha izquierda pasa del Crisol a la última, la Vigilia")
	t.cambiar_nave(1)
	await arbol.create_timer(0.7).timeout
	_comprobar(t._fondo._diseno().casco.nombre == "Crisol", "y la derecha vuelve al Crisol")
	for nombre in ["Martillo", "Ascua", "Tenebrario", "Sepulcro", "Vigilia"]:
		t.cambiar_nave(1)
		await arbol.create_timer(0.7).timeout
		var en_dique: String = t._fondo._diseno().casco.nombre
		_comprobar(en_dique == nombre and t._nombre_nave.text == nombre.to_upper(), "la derecha enseña %s (en el dique, %s)" % [nombre, en_dique])
	await _prueba_vitrina_titulo(t)
	const RANGO := "res://escenas/seleccion_rango.tscn"
	const ASTILLERO := "res://escenas/astillero.tscn"
	_olvidar_dificultad()
	_entrar("Escenarios")
	_comprobar(await _hasta_escena(RANGO), "la primera vez, Escenarios pide elegir rango")
	await arbol.process_frame
	await _prueba_seleccion_rango(arbol.current_scene)
	arbol.current_scene.volver.pressed.emit()
	_comprobar(await _hasta_escena(TITULO) and arbol.current_scene.botones.size() == 6, "si se sale sin elegir, se vuelve al menú principal")
	_entrar("Jugar")
	_comprobar(await _hasta_escena(RANGO), "y Jugar también lo pide")
	arbol.current_scene.botones[0].pressed.emit()
	_comprobar(await _hasta_escena(ASTILLERO), "y al elegirlo sigue al astillero, a preparar tus naves")
	AjustesBatalla.ruta = AjustesBatalla.ruta
	_comprobar(AjustesBatalla.elegida() and AjustesBatalla.dificultad == 0, "el rango queda guardado para la próxima vez")
	arbol.change_scene_to_file(TITULO)
	await _hasta_escena(TITULO)
	_entrar("Escenarios")
	_comprobar(arbol.current_scene.botones.size() == 3 and arbol.current_scene.botones[0].has_focus(), "con rango, Escenarios abre Ataque y Defensa sin preguntar")
	_entrar("‹  Volver")
	_comprobar(arbol.current_scene.botones.size() == 6 and arbol.current_scene.botones[1].has_focus(), "y Volver deja marcada Escenarios")
	_entrar("Escenarios")
	_entrar("Ataque")
	_comprobar(await _hasta_escena("res://escenas/batalla_ataque.tscn"), "Ataque lleva a la batalla de ataque")
	await arbol.process_frame
	var b := arbol.current_scene
	_comprobar(b.nivel == 0 and not ReglasPartida.actual.blindaje_por_zonas, "que empieza con las reglas de Armchair (nivel %d)" % b.nivel)
	b.hud.pausar()
	_comprobar(arbol.paused and b.hud._pausa.can_process(), "Esc para la batalla y su panel sigue vivo")
	b.hud.reanudar()
	_comprobar(not arbol.paused and b.hud._pausa == null, "seguir la reanuda")
	b.hud.pausar()
	b.volver_al_titulo()
	_comprobar(await _hasta_escena(TITULO) and not arbol.paused, "desde la pausa se vuelve al título, sin dejarlo parado")
	_comprobar(arbol.current_scene.botones.size() == 3, "con los escenarios abiertos")
	_entrar("‹  Volver")
	_entrar("Dificultad")
	await _hasta_escena(RANGO)
	await arbol.process_frame
	_comprobar(arbol.current_scene.botones[0].has_focus(), "Dificultad abre los rangos con el último marcado")
	arbol.current_scene.botones[1].pressed.emit()
	_comprobar(await _hasta_escena(TITULO) and AjustesBatalla.dificultad == 1, "y al cambiarlo se vuelve al título")
	_entrar("Escenarios")
	_entrar("Defensa")
	_comprobar(await _hasta_escena("res://escenas/batalla_defensa.tscn") and arbol.current_scene.nivel == 1, "Defensa lleva a la defensa, ya en Staff")
	arbol.current_scene.hud._botones["dificultad_0"].pressed.emit()
	_comprobar(arbol.current_scene.nivel == 0 and AjustesBatalla.dificultad == 0, "y cambiar el rango en la batalla también lo guarda")
	arbol.current_scene.volver_al_titulo()
	_comprobar(await _hasta_escena(TITULO), "y se vuelve")
	_entrar("‹  Volver")
	_entrar("Jugar")
	_comprobar(await _hasta_escena(ASTILLERO), "Jugar, con rango, va directo al astillero")
	arbol.current_scene.volver.pressed.emit()
	_comprobar(await _hasta_escena(TITULO), "del que se vuelve al título")
	_entrar("Jugar")
	await _hasta_escena(ASTILLERO)
	AjustesEscaramuza.semilla = 7
	arbol.current_scene.siguiente.pressed.emit()
	_comprobar(await _hasta_escena("res://escenas/escaramuza.tscn"), "con Siguiente se pasa a elegir las flotas y el mapa")
	arbol.current_scene.volver.pressed.emit()
	await _hasta_escena("res://escenas/astillero.tscn")
	arbol.current_scene.siguiente.pressed.emit()
	_comprobar(await _hasta_escena("res://escenas/escaramuza.tscn") and arbol.current_scene._numero.value == 7, "y si se vuelve al astillero, el mapa elegido sigue")
	arbol.current_scene.empezar.pressed.emit()
	_comprobar(await _hasta_escena("res://escenas/batalla_escaramuza.tscn"), "y de ahí a su batalla")
	await arbol.process_frame
	arbol.current_scene.hud.pausar()
	arbol.current_scene.volver_a_preparar()
	_comprobar(await _hasta_escena("res://escenas/escaramuza.tscn") and not arbol.paused, "desde la pausa se vuelve a elegir mapa y flotas")
	arbol.change_scene_to_file(TITULO)
	await _hasta_escena(TITULO)
	_entrar("Editor")
	_comprobar(await _hasta_escena("res://escenas/editor.tscn"), "Editor lleva al editor de naves")
	arbol.current_scene.empezar.pressed.emit()
	_comprobar(await _hasta_escena("res://escenas/batalla_editor.tscn"), "y de ahí a su batalla")
	await arbol.process_frame
	arbol.current_scene.hud.pausar()
	arbol.current_scene.volver_a_preparar()
	_comprobar(await _hasta_escena("res://escenas/editor.tscn") and not arbol.paused, "de la que se vuelve al editor")
	arbol.current_scene._ir(TITULO)
	_comprobar(await _hasta_escena(TITULO), "y de él al título")
	_entrar("Glosario")
	_comprobar(await _hasta_escena("res://escenas/glosario.tscn"), "lleva al glosario")
	arbol.current_scene.volver_al_titulo()
	_comprobar(await _hasta_escena(TITULO), "y se vuelve")
	arbol.unload_current_scene()
	_olvidar_dificultad()
	await arbol.process_frame


## El texto de «Formaciones» y su práctica: las naves obedecen como en batalla.
func _prueba_glosario() -> void:
	print("Glosario")
	var g: Node = load("res://escenas/glosario.tscn").instantiate()
	arbol.root.add_child(g)
	await arbol.process_frame
	var gestos: Array = g.tema_abierto.fichas.map(func(f): return f.gesto)
	_comprobar(g.tema_abierto.titulo == "Movimiento" and gestos == FichaCamara.Gesto.values(), "abre en Movimiento, con una ficha por cada control de la cámara (%s)" % [gestos])
	_prueba_camara_glosario(g.practica)
	var en_agua: PracticaFormaciones = g.practica
	en_agua.encuadrar()
	_prueba_recuadro("glosario", en_agua, en_agua._gui_input)
	g.abrir_tema(load("res://datos/glosario/tema_formaciones.tres"))
	var tipos: Array = g.tema_abierto.fichas.map(func(f): return f.formacion)
	_comprobar(tipos == FormacionFlota.NOMBRES.keys(), "Formaciones lleva una ficha por cada formación del juego y en el orden de sus teclas (%s)" % [tipos])
	var p: PracticaFormaciones = g.practica
	var naves := p.motores.duplicate()
	g.botones_ficha[1].pressed.emit()
	var nombres := p.motores.map(func(m): return m.nave.get_node("Armamento").diseno.casco.nombre)
	_comprobar(nombres == ["Martillo", "Ascua", "Ascua", "Ascua"] and p.motores == naves and p.grupo.tipo == FormacionFlota.Tipo.CUNA, "de Escolta a Cuña van navegando las mismas cuatro naves (%s)" % [nombres])
	g.abrir_ficha(g.tema_abierto.fichas[3])
	g.abrir_ficha(g.tema_abierto.fichas[1])
	var marcados: Array = g.botones_ficha.map(func(b): return b.button_pressed)
	_comprobar(marcados == [false, true, false, false, false], "solo queda marcado el dibujo abierto (%s)" % [marcados])
	await arbol.process_frame
	var pantallita := p.get_global_rect()
	var encima: bool = g.botones_ficha.all(func(b):
		var r: Rect2 = b.get_global_rect()
		return r.position.x >= pantallita.position.x - 1.0 and r.end.x <= pantallita.end.x + 1.0 and r.end.y <= pantallita.position.y)
	_comprobar(encima, "los dibujos están encima de la pantallita, sin salirse de su ancho")
	p.grupo.set_physics_process(false)
	for m in p.motores:
		m.set_physics_process(false)
	var navegar := func(segundos: float) -> void:
		for k in int(segundos * 60.0):
			for grupo in p.grupos:
				grupo.paso(1.0 / 60.0)
			for m in p.motores:
				m.paso(1.0 / 60.0)
	var destino := Vector3(100, 0, -50)
	p.ordenar(destino, NAN, GrupoFlota.TODA)
	navegar.call(40.0)
	_comprobar(MotorNave.distancia_plana(p.grupo.centro, destino) < 1.0 and p.grupo.desorden() < 15.0, "un clic lleva la flota formada (a %.0f m del punto, desorden %.0f m)" % [MotorNave.distancia_plana(p.grupo.centro, destino), p.grupo.desorden()])
	var sola: MotorNave = p.motores[1]
	p.seleccion.assign([sola])
	p.ordenar(Vector3(-80, 0, 80), NAN, GrupoFlota.TODA)
	navegar.call(20.0)
	_comprobar(sola.falta() < 10.0 and p.grupo.motores.size() == 3 and p.grupo.desorden() < 15.0, "una sola va por su cuenta (le faltan %.0f m) y las demás no se mueven" % sola.falta())
	var dos: Array[MotorNave] = p.motores.slice(2)
	p.seleccion = dos
	p.ordenar(Vector3(0, 0, 120), NAN, GrupoFlota.TODA)
	navegar.call(30.0)
	_comprobar(p.grupos.size() == 3 and p.grupos[2].motores.size() == 2 and p.grupos[2].desorden() < 15.0 \
			and MotorNave.distancia_plana(MotorNave.centro_de(dos), p.grupos[2].centro) < 60.0 and p.grupo.motores == [p.motores[0]], "dos elegidas van juntas y aparte (desorden %.0f m)" % p.grupos[2].desorden())
	g.botones_ficha[2].pressed.emit()
	navegar.call(30.0)
	_comprobar(p.grupos.size() == 1 and p.grupo.motores.size() == 4 and p.seleccion.size() == 4 and p.grupo.tipo == FormacionFlota.Tipo.LINEA and p.grupo.desorden() < 15.0, "al elegir Línea vuelven a formar las cuatro (desorden %.0f m)" % p.grupo.desorden())
	g.queue_free()
	await arbol.process_frame


## Los controles de la cámara en la pantallita, y que moverla no dé órdenes.
func _prueba_camara_glosario(p: PracticaFormaciones) -> void:
	var medio := p.size * 0.5
	var destino := p.grupo.destino
	for orden in [[MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT], [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_LEFT]]:
		p.encuadrar()
		# Empieza sobre una nave: el clic a medias tampoco la elige.
		var nave := p.camara.unproject_position(p.motores[0].nave.global_position)
		_dos_botones(p._gui_input, orden, nave, Vector2(40, 0))
		_comprobar(p._pivote.position.x < destino.x - 1.0 and p.seleccion.size() == 4 and p.grupo.destino == destino, "con los dos botones se mueve el mapa (%.0f m), sin elegir naves ni mandarlas" % (p._pivote.position.x - destino.x))
	p.encuadrar()
	var cerca := p.camara.position.z
	p._gui_input(_evento_clic(medio, MOUSE_BUTTON_WHEEL_DOWN, false))
	_comprobar(p.camara.position.z > cerca, "la rueda aleja (de %.0f a %.0f m)" % [cerca, p.camara.position.z])
	var girar := InputEventMouseMotion.new()
	girar.relative = Vector2(100, 0)
	girar.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	p._gui_input(girar)
	_comprobar(absf(p._pivote.rotation.y) > 0.1, "el botón central gira (%.0f°)" % rad_to_deg(p._pivote.rotation.y))
	p.encuadrar()
	var tecla := InputEventKey.new()
	tecla.keycode = KEY_W
	tecla.pressed = true
	Input.parse_input_event(tecla)
	Input.flush_buffered_events()
	p._process(0.2)
	_comprobar(p.has_focus() and p._pivote.position.z < destino.z - 10.0, "W avanza hacia el fondo (%.0f m)" % (p._pivote.position.z - destino.z))
	p.release_focus()
	var parada := p._pivote.position
	p._process(0.2)
	_comprobar(p._pivote.position == parada, "sin el foco, las teclas no mueven la cámara")
	tecla = tecla.duplicate()
	tecla.pressed = false
	Input.parse_input_event(tecla)
	Input.flush_buffered_events()
	p.seleccion.assign([p.motores[3]])
	tecla = tecla.duplicate()
	tecla.keycode = KEY_F
	tecla.pressed = true
	p._gui_input(tecla)
	var lejos := MotorNave.distancia_plana(p._pivote.position, p.motores[3].nave.global_position)
	_comprobar(lejos < 0.1, "F va a la nave elegida (a %.1f m)" % lejos)
	p.elegir_todas()
