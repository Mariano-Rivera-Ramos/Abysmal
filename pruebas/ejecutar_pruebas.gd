## Pruebas de los datos base. Uso:
## godot --headless --fixed-fps 60 --path . -s res://pruebas/ejecutar_pruebas.gd [-- --solo=movimiento,ping]
## Con --solo pasa esas funciones, sin su `_prueba_`. Cuáles pide cada cambio: herramientas/probador/plan.ps1
extends SceneTree

## Ancho y largo de los modelos de la Forja (m), para las pruebas sin modelo.
const MEDIDAS_NAVES := {"crisol": Vector2(41, 196), "martillo": Vector2(18.5, 67), "ascua": Vector2(5, 16)}

## Sale al final si algo falla: quien lo lea debe buscar la causa, no callar la prueba.
const ARREGLAR_LA_RAIZ := """
CÓMO ARREGLARLO: busca la causa, no la tapes.
  1. Explica por qué falla antes de cambiar nada: qué valor sale, cuál se esperaba y quién lo calcula.
  2. Corrige ahí. Si el mismo error puede salir por otro camino, corrige la función común.
  3. No vale subir el margen, alargar la espera, quitar la comprobación ni recortar el efecto o la cantidad.
  4. Si lo que cambió es la regla del juego (biblia), cambia la prueba y dilo en el pull request."""

var _fallos := 0
var _total := 0


func _initialize() -> void:
	# Esperar un fotograma: antes, los nodos añadidos a root no están en el árbol.
	await process_frame
	# La flota guardada de quien pasa las pruebas no se lee ni se toca.
	FlotaJugador.ruta = "user://prueba_flota.json"
	AjustesBatalla.ruta = "user://prueba_ajustes.cfg"
	_borrar_flota_de_prueba()
	var solo := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--solo="):
			solo = a.get_slice("=", 1).split(",", false)
	for nombre in solo:
		var prueba := "_prueba_" + nombre
		_comprobar(has_method(prueba), "existe %s" % prueba)
		if has_method(prueba):
			var desde := Time.get_ticks_msec()
			await call(prueba)
			print("  %.1f s en %s" % [(Time.get_ticks_msec() - desde) / 1000.0, nombre])
	if solo.is_empty():
		await _todas()
	_borrar_flota_de_prueba()
	if _fallos > 0:
		print(ARREGLAR_LA_RAIZ)
	print("\n%d de %d comprobaciones pasaron." % [_total - _fallos, _total])
	quit(1 if _fallos > 0 else 0)


## plan.ps1 lee esta lista para elegir: una llamada por línea.
func _todas() -> void:
	_prueba_diseno_valido()
	_prueba_diseno_invalido()
	_prueba_firma_por_estado()
	_prueba_eco_y_amortiguacion()
	_prueba_caida_con_distancia()
	_prueba_procesador_modelo()
	_prueba_prefijos_forja()
	_prueba_modelo_ascua()
	_prueba_modelo_martillo()
	_prueba_modelo_crisol()
	_prueba_puntos_gema()
	_prueba_modelos_hadal()
	_prueba_zonas_forja()
	_prueba_blindaje()
	_prueba_armas_forja()
	_prueba_parabola()
	_prueba_tiro_adelantado()
	_prueba_punteria()
	await _prueba_origen_disparo()
	await _prueba_aliados_en_trayectoria()
	await _prueba_aliento()
	await _prueba_apagavelas()
	_prueba_arcos_tiro()
	await _prueba_angulo_de_tiro()
	_prueba_perfiles()
	await _prueba_niebla()
	await _prueba_ping()
	await _prueba_rejilla()
	_prueba_formaciones()
	_prueba_crisol_con_chicas()
	_prueba_despegue()
	_prueba_puesto_de_camino()
	_prueba_ordenes_seguidas_y_recodo()
	await _prueba_movimiento()
	_prueba_descarte_de_naves()
	await _prueba_ia_flota()
	await _prueba_arrastre()
	_prueba_atmosferas()
	_prueba_relieve()
	_prueba_mapa_abismo()
	_prueba_roca_batalla()
	_prueba_fondo_abisal()
	_prueba_efectos_armas()
	_prueba_bengala()
	await _prueba_punteria_bengalas()
	await _prueba_punteria_aliento()
	await _prueba_controles_batalla()
	_prueba_generador_explosiones()
	await _prueba_sonidos()
	await _prueba_gestor_luces()
	await _prueba_punto_impacto()
	await _prueba_astillero()
	_prueba_modulos_en_batalla()
	_prueba_flak()
	_prueba_torpedos_de_modulo()
	await _prueba_flota_jugador()
	await _prueba_alto_el_fuego()
	await _prueba_hundimiento()
	await _prueba_final_batalla()
	await _prueba_reaccion_enemiga()
	await _prueba_batalla_defensa()
	_prueba_mapa_escaramuza()
	await _prueba_escaramuza()
	await _prueba_editor()
	await _prueba_editor_hadal()
	await _prueba_glosario()
	await _prueba_ayuda_en_batalla()
	await _prueba_titulo()


## Un barrido del sonar ya, sin esperar a que le toque.
func _barrer(v: SistemaVision) -> void:
	v._t_barrido = v.periodo_barrido
	v._sonar(0.0)


## Un mapa de roca maciza con una trinchera recta de `ancho` m a lo largo de X y una
## llanura aparte, sin añadir a la escena.
func _mapa_con_tallas(ancho := 200.0) -> MapaAbismo:
	var mapa := MapaAbismo.new()
	mapa.modo = MapaAbismo.Modo.ROCA_MACIZA
	mapa.despliegues = PackedVector2Array()
	mapa.tamano = Vector2(1200, 1200)
	mapa.resolucion = 10.0
	var t := TallaTrinchera.new()
	t.ancho = ancho
	t.irregularidad = 0.0
	var c := Curve3D.new()
	c.add_point(Vector3(-600, 0, 0))
	c.add_point(Vector3(600, 0, 0))
	t.curve = c
	mapa.add_child(t)
	var llanura := TallaLlanura.new()
	llanura.radio = 150.0
	llanura.irregularidad = 0.0
	llanura.position = Vector3(0, 0, 400)
	mapa.add_child(llanura)
	return mapa


## [param raiz]: dónde suele estar la causa, si se sabe. Solo se escribe al fallar.
func _comprobar(condicion: bool, descripcion: String, raiz := "") -> void:
	_total += 1
	if condicion:
		print("  ok   ", descripcion)
	else:
		_fallos += 1
		print("  FALLA ", descripcion)
		# El marco 0 es esta función; el 1, la prueba que la llamó.
		for traza in Engine.capture_script_backtraces():
			if traza.get_frame_count() > 1:
				print("        en %s:%d (%s)" % [traza.get_frame_file(1), traza.get_frame_line(1), traza.get_frame_function(1)])
		if raiz:
			print("        raíz: ", raiz)


## Sin ventana la pantalla mide 64×64 y las distancias en píxeles no valen: aquí
## van las escenas que se prueban con el ratón.
func _pantalla_de_prueba() -> SubViewport:
	var pantalla := SubViewport.new()
	pantalla.size = Vector2i(1920, 1080)
	root.add_child(pantalla)
	return pantalla


func _avanzar(segundos: float) -> void:
	for i in int(segundos * Engine.physics_ticks_per_second):
		await physics_frame


## Sin casco la nave cae al fondo, se queda ahí y deja de contar.
func _prueba_hundimiento() -> void:
	print("Hundimiento")
	var e: Node = load("res://escenas/prueba_ui_batalla.tscn").instantiate()
	root.add_child(e)
	await process_frame
	e.vision.activa = false
	e.set_process(false)
	var m: MotorNave = e.motores[-1]
	var g: GrupoFlota = e.grupos[0]
	var n := m.nave
	var arm := ArmamentoNave.de(n)
	var cuantas: int = e.motores.size()
	arm.recibir_dano(arm.casco_max() - 1.0)
	_comprobar(not arm.esta_hundida, "con un punto de casco sigue a flote")
	arm.recibir_dano(1.0)
	_comprobar(arm.esta_hundida and not ArmamentoNave.viva(n), "sin casco se hunde")
	_comprobar(e.motores.size() == cuantas - 1 and not m in g.motores and not m in e.seleccion, "sale de la flota, de su formación y de la selección")
	_comprobar(not n.is_in_group(ArmamentoNave.GRUPO) and not RejillaEspacial.contiene(n), "ya no es blanco ni para disparos")
	var h: Hundimiento = n.get_node("Hundimiento")
	h.set_process(false)
	var desde := n.global_position
	var t := 0.0
	while not h.posada_en_el_fondo() and t < 60.0:
		h.paso(1.0 / 30.0)
		t += 1.0 / 30.0
	var suelo := RocaBatalla.altura_suelo(n.global_position)
	var alto := n.global_position.y - suelo
	_comprobar(h.posada_en_el_fondo() and n.global_position.y < desde.y - 5.0 and alto > -5.0 and alto < arm.caja.size.y + 8.0, "cae %.0f m en %.0f s y queda a %.1f m del suelo" % [desde.y - n.global_position.y, t, alto])
	var quieta := n.global_transform
	for k in 300:
		h.paso(1.0 / 30.0)
	await _avanzar(0.5)
	_comprobar(is_instance_valid(n) and n.global_transform.is_equal_approx(quieta), "el pecio se queda donde cayó")
	# Una enemiga: quien la atacaba la suelta y vuelve al disparo automático.
	var blanco: Node3D = e.martillo_enemigo.nave
	e.seleccion = e.motores.duplicate()
	e.atacar(blanco)
	var arm_blanco := ArmamentoNave.de(blanco)
	arm_blanco.recibir_dano(10000.0)
	e._revisar_ataques(1.0)
	await _avanzar(0.1)
	_comprobar(e._atacantes.is_empty() and not blanco in e.enemigos(), "quien la atacaba la suelta")
	_comprobar(e.motores.all(func(x): return ArmamentoNave.de(x.nave).objetivo != blanco), "nadie le sigue apuntando")
	e.arca.recibir_dano(10000.0)
	e.reiniciar_con_dificultad(1)
	await process_frame
	await process_frame
	_comprobar(get_nodes_in_group(Hundimiento.GRUPO).is_empty() and e.motores.size() == cuantas and not e.arca.esta_hundida and is_instance_valid(e.martillo_enemigo), "al reiniciar no quedan pecios y vuelven todas")
	e.queue_free()
	await process_frame


## La batalla termina cuando un bando se queda sin naves, y se puede repetir.
func _prueba_final_batalla() -> void:
	print("Final de la batalla")
	var e: Node = load("res://escenas/prueba_ui_batalla.tscn").instantiate()
	root.add_child(e)
	await process_frame
	e.set_process(false)
	var cuantas: int = e.motores.size()
	var puestos: Array = e.enemigos().map(func(n: Node3D) -> Vector3: return n.global_position)
	_comprobar(puestos.size() == 6 and not puestos.any(func(p: Vector3) -> bool: return RocaBatalla.es_roca(p)), "el Crisol, 3 Martillos y 2 Ascuas enemigos, ninguno en la roca")
	_comprobar(not RocaBatalla.libre(e.SALIDA, e.arca.nave.global_position, 0.0, 20.0, 10.0), "la meseta tapa el Crisol desde la salida")
	e._process(e.PRIMER_PING + 0.1)
	var ping := PingSonar.ultimo_de(e.ascua_ping.nave)
	_comprobar(ping != null, "un Ascua de la avanzada lanza un ping")
	if ping:
		for i in 120:
			ping.paso(1.0 / 60.0)
		_comprobar(ping.oido_por.has(0), "y tu flota lo oye desde la salida")
	await _prueba_volumen(e.hud)
	e._revisar_final()
	_comprobar(not e.terminada and e.hud._final == null, "con naves en los dos bandos sigue")
	ArmamentoNave.de(e.martillo_enemigo.nave).recibir_dano(10000.0)
	e._revisar_final()
	_comprobar(not e.terminada, "hundir una nave de la avanzada no la termina")
	ArmamentoNave.de(e.motores[-1].nave).recibir_dano(10000.0)
	e.arca.recibir_dano(10000.0)
	e._revisar_final()
	_comprobar(e.terminada and _textos(e.hud._final).contains("Victoria") and _textos(e.hud._final).contains("Naves perdidas: 1 de %d" % cuantas), "hundir el Crisol es victoria aunque queden otras, y cuenta las perdidas")
	e.repetir_batalla()
	await process_frame
	e._revisar_final()
	_comprobar(not e.terminada and e.hud._final == null and e.motores.size() == cuantas and e.enemigos().size() == 6, "repetir empieza otra batalla entera")
	for m in e.motores.duplicate():
		ArmamentoNave.de(m.nave).recibir_dano(10000.0)
	e._revisar_final()
	_comprobar(e.terminada and _textos(e.hud._final).contains("Derrota"), "sin naves propias es derrota")
	e.hud._cerrar_final()
	e._revisar_final()
	_comprobar(e.terminada and e.hud._final == null, "seguir mirando cierra el panel y no vuelve a salir")
	e.queue_free()
	await process_frame


## El volumen se cambia en la pausa, se oye ya y queda guardado sin tocar la dificultad.
func _prueba_volumen(hud: Node) -> void:
	var dificultad := AjustesBatalla._dificultad
	hud.pausar()
	var control: HSlider = hud._pausa.find_child("Volumen", true, false)
	_comprobar(control != null and control.value == 100.0, "la pausa tiene el volumen, al 100 % de serie")
	control.value = 50.0
	_comprobar(is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.25) and not AudioServer.is_bus_mute(0), "a la mitad baja 12 dB (sale %.1f dB)" % AudioServer.get_bus_volume_db(0))
	hud.reanudar()
	await process_frame
	AjustesBatalla.ruta = AjustesBatalla.ruta
	_comprobar(is_equal_approx(AjustesBatalla.volumen, 0.5) and AjustesBatalla._dificultad == dificultad, "queda guardado (%.2f) y la dificultad sigue igual (%d, era %d)" % [AjustesBatalla.volumen, AjustesBatalla._dificultad, dificultad])
	# Como al volver a abrir el juego: lo guardado manda desde el primer sonido.
	AjustesBatalla.ruta = AjustesBatalla.ruta
	AudioServer.set_bus_volume_linear(0, 1.0)
	AjustesBatalla.aplicar_volumen()
	_comprobar(is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.25), "y se aplica al volver a abrir (sale %.1f dB)" % AudioServer.get_bus_volume_db(0))
	AjustesBatalla.volumen = 0.0
	_comprobar(AudioServer.is_bus_mute(0), "a cero, mudo")
	AjustesBatalla.volumen = 1.0
	AjustesBatalla.guardar()


func _textos(nodo: Node) -> String:
	if nodo == null:
		return ""
	return "\n".join(nodo.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))


## Espera a que la escena actual sea `ruta` (tope: 10 s).
func _hasta_escena(ruta: String) -> bool:
	var fin := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < fin:
		await process_frame
		if current_scene and current_scene.scene_file_path == ruta:
			return true
	return false


## Al cambiar de nave la cámara del título hace zoom, y el ratón la gira y la acerca.
func _prueba_vitrina_titulo(t: Node) -> void:
	var f: Node = t._fondo
	f.vaiven = 0.0
	var segundos: float = f.SEGUNDOS_ZOOM + 0.3
	await create_timer(segundos).timeout
	var cerca: float = f._distancia
	t.cambiar_nave(1)
	_comprobar(is_equal_approx(f._distancia, cerca), "el Crisol sale con la cámara donde estaba (a %.1f m, y estaba a %.1f)" % [f._distancia, cerca])
	var rueda := InputEventMouseButton.new()
	rueda.button_index = MOUSE_BUTTON_WHEEL_UP
	rueda.pressed = true
	f._unhandled_input(rueda)
	_comprobar(is_equal_approx(f._distancia, cerca), "la rueda espera a que acabe el zoom (%.1f m)" % f._distancia)
	await create_timer(segundos).timeout
	var lejos: float = f._distancia
	_comprobar(lejos > cerca * 5.0, "y luego se aleja hasta encuadrarlo (de %.0f a %.0f m)" % [cerca, lejos])
	t.cambiar_nave(-1)
	await create_timer(segundos).timeout
	_comprobar(is_equal_approx(f._distancia, cerca), "al volver a la Vigilia se acerca (%.1f m)" % f._distancia)
	var guinada: float = f._guinada
	var arrastre := InputEventMouseMotion.new()
	arrastre.button_mask = MOUSE_BUTTON_MASK_MIDDLE
	arrastre.relative = Vector2(100, 0)
	f._unhandled_input(arrastre)
	_comprobar(not is_equal_approx(f._guinada, guinada), "arrastrar gira la nave (guiñada %.2f)" % f._guinada)
	f._unhandled_input(rueda)
	_comprobar(f._distancia < cerca, "la rueda la acerca (de %.1f a %.1f m)" % [cerca, f._distancia])


## Un rango por nivel de dificultad, y los pendientes a la vista.
func _prueba_seleccion_rango(s: Node) -> void:
	_comprobar(s.botones.size() == s.PERFILES.size() and s.botones[2].has_focus(), "un rango por dificultad, con Línea marcado la primera vez")
	for i in s.RANGOS.size():
		var r: RangoDef = s.RANGOS[i]
		var pendientes: int = r.reglas.values().count(false) + int(not r.conducta_lista)
		var textos := _textos(s.columnas[i])
		_comprobar(textos.contains(s.PERFILES[i].nombre) and textos.count(s.PRONTO) == pendientes, "%s avisa de lo que falta (%d)" % [s.PERFILES[i].nombre, pendientes])
	# Sin pantalla, la ventana mide 64 px: se mide con la más pequeña del juego.
	var antes := root.size
	root.size = Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"), ProjectSettings.get_setting("display/window/size/viewport_height"))
	await process_frame
	await process_frame
	_comprobar(s.volver.get_global_rect().end.y <= s.size.y, "y todo cabe en la pantalla (ventana de %s)" % s.size)
	root.size = antes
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
	for b: Button in current_scene.botones:
		if b.text == texto:
			b.pressed.emit()
			return
	_comprobar(false, "el título tiene la entrada %s" % texto)


## El título lleva a cada escena y desde ellas se vuelve.
func _prueba_titulo() -> void:
	print("Pantalla de título")
	const TITULO := "res://escenas/titulo.tscn"
	_comprobar(ProjectSettings.get_setting("application/run/main_scene") == TITULO, "el juego arranca en el título")
	change_scene_to_file(TITULO)
	_comprobar(await _hasta_escena(TITULO), "el título se abre")
	var t := current_scene
	_comprobar(t.botones.size() == 6 and t.botones[0].has_focus() and not t._fondo._ui.visible, "seis entradas, la primera marcada, y el dique sin interfaz")
	var version: String = ProjectSettings.get_setting("application/config/version")
	_comprobar(t._version.text == "v" + version and FileAccess.get_file_as_string("res://VERSIONES.md").contains("\n## %s " % version), "enseña la versión %s, que está en VERSIONES.md" % version,
		"la versión se cierra a la vez en project.godot y en VERSIONES.md")
	t.cambiar_nave(-1)
	await create_timer(0.7).timeout
	_comprobar(t._fondo._diseno().casco.nombre == "Vigilia" and t._nombre_nave.text == "VIGILIA", "la flecha izquierda pasa del Crisol a la última, la Vigilia")
	t.cambiar_nave(1)
	await create_timer(0.7).timeout
	_comprobar(t._fondo._diseno().casco.nombre == "Crisol", "y la derecha vuelve al Crisol")
	for nombre in ["Martillo", "Ascua", "Tenebrario", "Sepulcro", "Vigilia"]:
		t.cambiar_nave(1)
		await create_timer(0.7).timeout
		var en_dique: String = t._fondo._diseno().casco.nombre
		_comprobar(en_dique == nombre and t._nombre_nave.text == nombre.to_upper(), "la derecha enseña %s (en el dique, %s)" % [nombre, en_dique])
	await _prueba_vitrina_titulo(t)
	const RANGO := "res://escenas/seleccion_rango.tscn"
	const ASTILLERO := "res://escenas/astillero.tscn"
	_olvidar_dificultad()
	_entrar("Escenarios")
	_comprobar(await _hasta_escena(RANGO), "la primera vez, Escenarios pide elegir rango")
	await process_frame
	await _prueba_seleccion_rango(current_scene)
	current_scene.volver.pressed.emit()
	_comprobar(await _hasta_escena(TITULO) and current_scene.botones.size() == 6, "si se sale sin elegir, se vuelve al menú principal")
	_entrar("Jugar")
	_comprobar(await _hasta_escena(RANGO), "y Jugar también lo pide")
	current_scene.botones[0].pressed.emit()
	_comprobar(await _hasta_escena(ASTILLERO), "y al elegirlo sigue al astillero, a preparar tus naves")
	AjustesBatalla.ruta = AjustesBatalla.ruta
	_comprobar(AjustesBatalla.elegida() and AjustesBatalla.dificultad == 0, "el rango queda guardado para la próxima vez")
	change_scene_to_file(TITULO)
	await _hasta_escena(TITULO)
	_entrar("Escenarios")
	_comprobar(current_scene.botones.size() == 3 and current_scene.botones[0].has_focus(), "con rango, Escenarios abre Ataque y Defensa sin preguntar")
	_entrar("‹  Volver")
	_comprobar(current_scene.botones.size() == 6 and current_scene.botones[1].has_focus(), "y Volver deja marcada Escenarios")
	_entrar("Escenarios")
	_entrar("Ataque")
	_comprobar(await _hasta_escena("res://escenas/prueba_ui_batalla.tscn"), "Ataque lleva a la batalla de ataque")
	await process_frame
	var b := current_scene
	_comprobar(b._nivel == 0 and not ArmamentoNave.blindaje_por_zonas, "que empieza con las reglas de Armchair (nivel %d)" % b._nivel)
	b.hud.pausar()
	_comprobar(paused and b.hud._pausa.can_process(), "Esc para la batalla y su panel sigue vivo")
	b.hud.reanudar()
	_comprobar(not paused and b.hud._pausa == null, "seguir la reanuda")
	b.hud.pausar()
	b.volver_al_titulo()
	_comprobar(await _hasta_escena(TITULO) and not paused, "desde la pausa se vuelve al título, sin dejarlo parado")
	_comprobar(current_scene.botones.size() == 3, "con los escenarios abiertos")
	_entrar("‹  Volver")
	_entrar("Dificultad")
	await _hasta_escena(RANGO)
	await process_frame
	_comprobar(current_scene.botones[0].has_focus(), "Dificultad abre los rangos con el último marcado")
	current_scene.botones[1].pressed.emit()
	_comprobar(await _hasta_escena(TITULO) and AjustesBatalla.dificultad == 1, "y al cambiarlo se vuelve al título")
	_entrar("Escenarios")
	_entrar("Defensa")
	_comprobar(await _hasta_escena("res://escenas/batalla_defensa.tscn") and current_scene._nivel == 1, "Defensa lleva a la defensa, ya en Staff")
	current_scene.hud._botones["dificultad_0"].pressed.emit()
	_comprobar(current_scene._nivel == 0 and AjustesBatalla.dificultad == 0, "y cambiar el rango en la batalla también lo guarda")
	current_scene.volver_al_titulo()
	_comprobar(await _hasta_escena(TITULO), "y se vuelve")
	_entrar("‹  Volver")
	_entrar("Jugar")
	_comprobar(await _hasta_escena(ASTILLERO), "Jugar, con rango, va directo al astillero")
	current_scene.volver.pressed.emit()
	_comprobar(await _hasta_escena(TITULO), "del que se vuelve al título")
	_entrar("Jugar")
	await _hasta_escena(ASTILLERO)
	AjustesEscaramuza.semilla = 7
	current_scene.siguiente.pressed.emit()
	_comprobar(await _hasta_escena("res://escenas/escaramuza.tscn"), "con Siguiente se pasa a elegir las flotas y el mapa")
	current_scene.volver.pressed.emit()
	await _hasta_escena("res://escenas/astillero.tscn")
	current_scene.siguiente.pressed.emit()
	_comprobar(await _hasta_escena("res://escenas/escaramuza.tscn") and current_scene._numero.value == 7, "y si se vuelve al astillero, el mapa elegido sigue")
	current_scene.empezar.pressed.emit()
	_comprobar(await _hasta_escena("res://escenas/batalla_escaramuza.tscn"), "y de ahí a su batalla")
	await process_frame
	current_scene.hud.pausar()
	current_scene.volver_a_preparar()
	_comprobar(await _hasta_escena("res://escenas/escaramuza.tscn") and not paused, "desde la pausa se vuelve a elegir mapa y flotas")
	change_scene_to_file(TITULO)
	await _hasta_escena(TITULO)
	_entrar("Editor")
	_comprobar(await _hasta_escena("res://escenas/editor.tscn"), "Editor lleva al editor de naves")
	current_scene.empezar.pressed.emit()
	_comprobar(await _hasta_escena("res://escenas/batalla_editor.tscn"), "y de ahí a su batalla")
	await process_frame
	current_scene.hud.pausar()
	current_scene.volver_a_preparar()
	_comprobar(await _hasta_escena("res://escenas/editor.tscn") and not paused, "de la que se vuelve al editor")
	current_scene._ir(TITULO)
	_comprobar(await _hasta_escena(TITULO), "y de él al título")
	_entrar("Glosario")
	_comprobar(await _hasta_escena("res://escenas/glosario.tscn"), "lleva al glosario")
	current_scene.volver_al_titulo()
	_comprobar(await _hasta_escena(TITULO), "y se vuelve")
	unload_current_scene()
	_olvidar_dificultad()
	await process_frame


## El texto de «Formaciones» y su práctica: las naves obedecen como en batalla.
func _prueba_glosario() -> void:
	print("Glosario")
	var g: Node = load("res://escenas/glosario.tscn").instantiate()
	root.add_child(g)
	await process_frame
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
	await process_frame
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
	await process_frame


## El botón de ayuda para la batalla, abre el glosario encima y, al cerrarlo, la deja como estaba.
func _prueba_ayuda_en_batalla() -> void:
	print("Ayuda en batalla")
	var e: Node = load("res://escenas/prueba_ui_batalla.tscn").instantiate()
	root.add_child(e)
	await _avanzar(0.2)
	var hud: HudBatalla = e.hud
	# Una nave de la batalla justo donde sale la flota de la práctica, que tiene su propio mundo.
	var estorbo: Node3D = e.motores[0].nave
	estorbo.global_position = Vector3(0, e.PLANO, 0)
	# Con una salva a medias: el resto no puede salir durante la pausa.
	var en_salva := ArmamentoNave.de(e.motores[-1].nave)
	var tubos := en_salva.lanzar_torpedos()
	hud._botones["ayuda"].pressed.emit()
	await process_frame
	var g: Node = hud._glosario.get_child(0)
	var p: PracticaFormaciones = g.practica
	_comprobar(paused and p.can_process() and not e.can_process() and root.disable_3d, "el botón para la batalla y abre el glosario, que sigue vivo")
	var otras: Array = p.motores[0]._otras()
	_comprobar(otras.size() == p.motores.size() - 1 and otras.all(func(m): return m in p.motores), "las naves de la práctica no esquivan a las de la batalla (ven %d)" % otras.size())
	_comprobar(p.motores.all(func(m): return not ArmamentoNave.de(m.nave).is_physics_processing()), "ni disparan a sus torpedos")
	var antes: Array = [hud._t_batalla, e.motores.map(func(m): return m.nave.global_transform)]
	var nave_practica := p.motores[0].nave
	var salida := nave_practica.global_position
	p.ordenar(Vector3(200, 0, 0), NAN, GrupoFlota.TODA)
	await _avanzar(2.0)
	_comprobar(MotorNave.distancia_plana(nave_practica.global_position, salida) > 1.0, "con la batalla en pausa, la práctica obedece")
	var en_agua := get_nodes_in_group(Torpedo.GRUPO).size()
	_comprobar(tubos > 1 and en_agua < tubos, "ni salen los torpedos que faltaban de una salva (%d de %d en el agua)" % [en_agua, tubos])
	_comprobar([hud._t_batalla, e.motores.map(func(m): return m.nave.global_transform)] == antes, "y la batalla no se mueve")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc)
	_comprobar(paused, "hasta que se van las naves de la práctica, la batalla no sigue")
	for i in 3:
		await process_frame
	_comprobar(not paused and not root.disable_3d and not is_instance_valid(hud._glosario) and hud._pausa == null, "Esc cierra el glosario y la batalla sigue, sin el panel de pausa")
	_comprobar(not is_instance_valid(nave_practica) and get_nodes_in_group(MotorNave.GRUPO).all(func(n): return e.is_ancestor_of(n)), "sin naves de la práctica en ella")
	hud.abrir_glosario()
	await process_frame
	_comprobar(paused and is_instance_valid(hud._glosario), "y se puede volver a abrir")
	hud.cerrar_glosario()
	for i in 3:
		await process_frame
	e.queue_free()
	await process_frame


## Elegir con el botón izquierdo en `escena` (batalla o pantallita): clic, recuadro y Mayús.
func _prueba_recuadro(nombre: String, escena: Node, entrada: Callable) -> void:
	var naves: Array[MotorNave] = escena.motores
	var en_pantalla := func(m: MotorNave) -> Vector2: return escena._camara.unproject_position(m.nave.global_position)
	var arrastrar := func(caja: Rect2, sumar: bool) -> void:
		entrada.call(_evento_clic(caja.end, MOUSE_BUTTON_LEFT, false))
		var mover := InputEventMouseMotion.new()
		mover.position = caja.position
		mover.button_mask = MOUSE_BUTTON_MASK_LEFT
		entrada.call(mover)
		_comprobar(escena._recuadro.visible and escena._recuadro.get_rect().is_equal_approx(caja), "%s: el recuadro se ve mientras se arrastra" % nombre)
		var soltar := _evento_clic(caja.position, MOUSE_BUTTON_LEFT, false)
		soltar.pressed = false
		soltar.shift_pressed = sumar
		entrada.call(soltar)
	var a: Vector2 = en_pantalla.call(naves[0])
	var b: Vector2 = en_pantalla.call(naves[1])
	var dos := Rect2(a, Vector2.ZERO).expand(b).grow(10.0)
	var dentro := naves.filter(func(m: MotorNave) -> bool: return dos.has_point(en_pantalla.call(m)))
	arrastrar.call(dos, false)
	_comprobar(escena.seleccion == dentro and dentro.size() >= 2 and not escena._recuadro.visible, "%s: el recuadro elige las naves de dentro (%d de %d)" % [nombre, escena.seleccion.size(), naves.size()])
	escena.seleccion.assign([naves[0]])
	arrastrar.call(Rect2(b, Vector2.ZERO).grow(10.0), true)
	_comprobar(naves[0] in escena.seleccion and naves[1] in escena.seleccion, "%s: con Mayús se suman a las que había" % nombre)
	entrada.call(_evento_clic(b, MOUSE_BUTTON_LEFT, false))
	var fin := _evento_clic(b, MOUSE_BUTTON_LEFT, false)
	fin.pressed = false
	entrada.call(fin)
	_comprobar(escena.seleccion == [naves[1]], "%s: un clic elige solo esa nave" % nombre)
	escena.seleccion = naves.duplicate()


## Los controles de la cámara en la pantallita, y que moverla no dé órdenes.
func _prueba_camara_glosario(p: PracticaFormaciones) -> void:
	var medio := p.size * 0.5
	var destino := p.grupo.destino
	for orden in [[MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT], [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_LEFT]]:
		p.encuadrar()
		# Empieza sobre una nave: el clic a medias tampoco la elige.
		var nave := p._camara.unproject_position(p.motores[0].nave.global_position)
		_dos_botones(p._gui_input, orden, nave, Vector2(40, 0))
		_comprobar(p._pivote.position.x < destino.x - 1.0 and p.seleccion.size() == 4 and p.grupo.destino == destino, "con los dos botones se mueve el mapa (%.0f m), sin elegir naves ni mandarlas" % (p._pivote.position.x - destino.x))
	p.encuadrar()
	var cerca := p._camara.position.z
	p._gui_input(_evento_clic(medio, MOUSE_BUTTON_WHEEL_DOWN, false))
	_comprobar(p._camara.position.z > cerca, "la rueda aleja (de %.0f a %.0f m)" % [cerca, p._camara.position.z])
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


## Disparar a una enemiga despierta a todo su grupo, y solo a él.
func _prueba_reaccion_enemiga() -> void:
	print("Reacción del enemigo")
	var e: Node = load("res://escenas/prueba_ui_batalla.tscn").instantiate()
	root.add_child(e)
	await process_frame
	e.set_process(false)
	var avanzada: IaFlota = e.ias[0]
	var escolta: IaFlota = e.ias[1]
	_comprobar(not avanzada.activa and not escolta.activa, "al empezar esperan los dos grupos")
	ArmamentoNave.de(e.motores[0].nave).dispara.emit(e.enemigas[2].nave)
	_comprobar(avanzada.activa and not escolta.activa, "un disparo a un Ascua, aunque falle, despierta solo a la avanzada")
	e.arca.recibir_dano(1.0)
	_comprobar(escolta.activa and e.arca in escolta.armas_fijas, "herir al Crisol despierta a su escolta y al propio Crisol")
	e.reiniciar_con_dificultad(0)
	await process_frame
	_comprobar(e.ias.size() == 2 and not e.ias.any(func(ia): return ia.activa) and e.enemigos().size() == 6, "al reiniciar vuelven a esperar")
	# De verdad: una nave tuya a tiro dispara y la avanzada responde.
	var m: MotorNave = e.motores[0]
	var arm := ArmamentoNave.de(m.nave)
	m.nave.global_position = e.enemigas[1].nave.global_position + Vector3(-400, 0, 0)
	arm.objetivo = e.enemigas[1].nave
	arm.fuego_libre = true
	await _avanzar(20.0)
	var disparos := 0
	for x in e.enemigas.slice(0, 3):
		if is_instance_valid(x):
			disparos += ArmamentoNave.de(x.nave).disparos_hechos
	_comprobar(e.ias[0].activa and disparos > 0, "atacada, la avanzada dispara (%d disparos en 20 s)" % disparos)
	_comprobar(not e.ias[1].activa, "la armada sigue esperando")
	e.queue_free()
	await process_frame


## Defensa: la armada entera, con su Crisol, llega hasta tu flota y ataca.
func _prueba_batalla_defensa() -> void:
	print("Batalla de defensa")
	var e: Node = load("res://escenas/batalla_defensa.tscn").instantiate()
	root.add_child(e)
	await process_frame
	e.set_process(false)
	var cuenta := func(naves: Array) -> Array:
		return [e.CRISOL, e.MARTILLO, e.ASCUA].map(func(d) -> int: return naves.filter(func(n): return ArmamentoNave.de(n).diseno.casco == d.casco).size())
	_comprobar(cuenta.call(e.enemigos()) == [1, 2, 4], "ataca 1 Crisol, 2 Martillos y 4 Ascuas %s" % [cuenta.call(e.enemigos())])
	_comprobar(cuenta.call(e.motores.map(func(m): return m.nave)) == [1, 3, 6], "defiendes con 1 Crisol, 3 Martillos y 6 Ascuas")
	var en_roca: Array = e.enemigos().filter(func(n: Node3D) -> bool: return RocaBatalla.es_roca(n.global_position))
	_comprobar(en_roca.is_empty(), "ninguna sale dentro de la roca %s" % [en_roca.map(func(n): return "%s %s" % [n.name, n.global_position])])
	var ia: IaFlota = e.ias[0]
	_comprobar(e.ias.size() == 1 and ia.activa and MotorNave.de(e.arca.nave) in ia.grupo.motores, "una sola flota con la IA encendida, con el Crisol dentro")
	# La travesía a mano, con tu flota quieta y callada.
	for x in [e.oidos, ia, ia.grupo] + ia.grupo.motores:
		x.set_physics_process(false)
	var t := 0.0
	var cerca := func() -> bool: return MotorNave.distancia_plana(e.arca.nave.global_position, e._centro_flota()) < 700.0
	while t < 420.0 and not cerca.call():
		e.oidos.paso(1.0 / 30.0)
		ia.paso(1.0 / 30.0)
		ia.grupo.paso(1.0 / 30.0)
		for m in ia.grupo.motores:
			m.paso(1.0 / 30.0)
		t += 1.0 / 30.0
	_comprobar(cerca.call(), "su Crisol llega a tu posición en %.0f s (está en %s)" % [t, e.arca.nave.global_position])
	_comprobar(ia.grupo.motores.size() == 7, "y nadie se queda sin camino (%d de 7)" % ia.grupo.motores.size())
	e.repetir_batalla()
	await process_frame
	_comprobar(cuenta.call(e.enemigos()) == [1, 2, 4] and MotorNave.distancia_plana(e.arca.nave.global_position, e.SALIDA_ARMADA) < 300.0, "repetir devuelve la armada a su salida")
	e.arca.recibir_dano(10000.0)
	e._revisar_final()
	_comprobar(e.terminada and _textos(e.hud._final).contains("Victoria"), "hundir su Crisol es victoria")
	e.repetir_batalla()
	await process_frame
	_comprobar(cuenta.call(e.enemigos()) == [1, 2, 4] and MotorNave.de(e.arca.nave) in e.ias[0].grupo.motores, "y al repetir vuelve otro Crisol en la armada")
	e.queue_free()
	await process_frame


## El alto el fuego se mantiene: el disparo automático no lo deshace.
func _prueba_alto_el_fuego() -> void:
	print("Alto el fuego")
	var e: Node = load("res://escenas/prueba_ui_batalla.tscn").instantiate()
	root.add_child(e)
	await process_frame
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
	e._t_revision = 0.0
	e._revisar_ataques(0.1)
	_comprobar(arm.fuego_libre, "sin orden dispara sola al enemigo a tiro")
	e.alternar_fuego()
	_comprobar(not arm.fuego_libre and not e.puede_disparar(m), "el alto el fuego la calla")
	e._revisar_ataques(1.0)
	_comprobar(not arm.fuego_libre, "sigue callada tras la revisión del disparo automático")
	var antes := arm.disparos_hechos
	await _avanzar(5.0)
	_comprobar(arm.disparos_hechos == antes, "ni un disparo en 5 s con el enemigo a tiro")
	e.ordenar(m.nave.global_position + Vector3(0, 0, 60))
	e._revisar_ataques(1.0)
	_comprobar(not arm.fuego_libre, "sigue callada tras una orden de movimiento")
	e.alternar_fuego()
	e._revisar_ataques(1.0)
	_comprobar(arm.fuego_libre, "al levantarlo vuelve a disparar sola")
	# Con el enemigo fuera de alcance, el botón también apaga (no enciende).
	blanco.nave.global_position = m.nave.global_position + Vector3(alcance * 5.0, 0, 0)
	e._revisar_ataques(1.0)
	e.alternar_fuego()
	blanco.nave.global_position = m.nave.global_position + Vector3(alcance * 0.5, 0, 0)
	e._revisar_ataques(1.0)
	_comprobar(not arm.fuego_libre, "el alto el fuego dado sin nadie a tiro también vale")
	e.atacar(blanco.nave)
	_comprobar(arm.fuego_libre, "una orden de ataque levanta el alto el fuego")
	e.alternar_fuego()
	e._revisar_ataques(1.0)
	_comprobar(not arm.fuego_libre and e._atacantes.has(m), "callada conserva el objetivo marcado")
	e.alternar_fuego()
	_comprobar(arm.fuego_libre and arm.objetivo == blanco.nave, "al levantarlo sigue con su objetivo")
	e.torpedos(lista)
	e.alternar_fuego()
	_comprobar(not arm._torpedos_al_apuntar and not arm.orientar, "anula los torpedos que esperaban a girar")
	e.queue_free()
	await process_frame


func _diseno() -> DisenoNave:
	return load("res://datos/cascos/diseno_vigia_carmesi.tres")


func _estado(nombre: String) -> EstadoGemaDef:
	return load("res://datos/estados_gema/%s.tres" % nombre)


func _prueba_diseno_valido() -> void:
	print("Diseño de ejemplo")
	var errores := _diseno().validar()
	_comprobar(errores.is_empty(), "el Vigía carmesí es válido %s" % [errores])


func _prueba_diseno_invalido() -> void:
	print("Validación")
	var d: DisenoNave = _diseno().duplicate(true)
	# La gema-faro necesita grado GEMA: con una esquirla no debe valer.
	d.asignaciones[0].gema = load("res://datos/gemas/esquirla_fumarola.tres")
	var errores := d.validar()
	_comprobar(errores.size() == 1, "detecta una gema de grado insuficiente")
	var mala := AsignacionModulo.new()
	mala.anclaje_id = "anc_no_existe"
	mala.modulo = load("res://datos/modulos/motor_gema.tres")
	mala.gema = load("res://datos/gemas/gema_fumarola.tres")
	d.asignaciones.append(mala)
	_comprobar(d.validar().size() == 2, "detecta un anclaje que no existe")


func _prueba_firma_por_estado() -> void:
	print("Firma según el estado de las gemas")
	var d := _diseno()
	var apagada := d.calcular_ruido(0.0, _estado("apagada"))
	var normal := d.calcular_ruido(0.0, _estado("funcionando"))
	var sobre := d.calcular_ruido(0.0, _estado("sobrecargada"))
	_comprobar(apagada < normal and normal < sobre, "ruido: apagada < funcionando < sobrecargada (%.1f, %.1f, %.1f)" % [apagada, normal, sobre])
	_comprobar(is_equal_approx(apagada, 3.0 + 2.0), "con gemas apagadas solo suena el casco y el motor (%.1f)" % apagada)
	var rapido := d.calcular_ruido(1.0, _estado("funcionando"))
	_comprobar(is_equal_approx(rapido - normal, 20.0), "acelerar suma el ruido de la curva de velocidad")
	var luz_apagada := d.calcular_luz(_estado("apagada"))
	var luz_normal := d.calcular_luz(_estado("funcionando"))
	_comprobar(luz_apagada < luz_normal, "las gemas apagadas no brillan (%.1f < %.1f)" % [luz_apagada, luz_normal])
	var solo_faro := {"anc_sensor_01": _estado("sobrecargada")}
	var mixto := d.calcular_ruido(0.0, _estado("funcionando"), solo_faro)
	_comprobar(mixto > normal and mixto < sobre, "se puede sobrecargar una sola gema")


func _prueba_eco_y_amortiguacion() -> void:
	print("Eco de resonancia")
	var d: DisenoNave = _diseno().duplicate(true)
	var eco := d.calcular_eco()
	for asig in d.asignaciones:
		asig.modulo = asig.modulo.duplicate()
		asig.modulo.amortiguacion = 0.9
	_comprobar(d.calcular_eco() < eco, "amortiguar las gemas baja el eco (Silente)")
	var ruido_amortiguado := d.calcular_ruido(0.0, _estado("funcionando"))
	_comprobar(ruido_amortiguado < _diseno().calcular_ruido(0.0, _estado("funcionando")), "amortiguar las gemas baja el ruido")


func _prueba_caida_con_distancia() -> void:
	print("Caída con la distancia")
	var canon: ArmaDef = load("res://datos/armas/canon_ligero.tres")
	var dano_max := canon.proyectil.dano
	_comprobar(is_equal_approx(canon.dano_a_distancia(0.0), dano_max), "daño completo a quemarropa")
	_comprobar(is_equal_approx(canon.dano_a_distancia(canon.alcance_max), dano_max * 0.4), "40 % del daño al alcance máximo")
	_comprobar(canon.dano_a_distancia(canon.alcance_max + 1.0) == 0.0, "sin daño fuera de alcance")
	_comprobar(canon.radio_luz_a_distancia(canon.alcance_max) < canon.radio_luz_a_distancia(0.0), "el impacto lejano ilumina menos área")
	_comprobar(canon.duracion_luz_a_distancia(canon.alcance_max) < canon.duracion_luz_a_distancia(0.0), "el impacto lejano ilumina menos tiempo")
	_comprobar(canon.luz_fogonazo > 0.0, "el fogonazo de disparo es fijo: no depende de la distancia")


func _prueba_procesador_modelo() -> void:
	print("Importador de modelos")
	var raiz := Node3D.new()
	raiz.name = "Vigia"
	var casco := MeshInstance3D.new()
	casco.name = "casco"
	raiz.add_child(casco)
	var anc := Node3D.new()
	anc.name = "anc_torreta_01"
	anc.position = Vector3(0, 1, 0)
	casco.add_child(anc)
	var raro := Node3D.new()
	raro.name = "anc_volador_01"
	raiz.add_child(raro)
	var gema := MeshInstance3D.new()
	gema.name = "gema_faro"
	raiz.add_child(gema)
	var mov := Node3D.new()
	mov.name = "mov_torreta_01"
	raiz.add_child(mov)
	var informe := ProcesadorModelo.procesar(raiz)
	_comprobar(informe.anclajes == 1, "reconoce un anclaje válido")
	_comprobar(informe.avisos.size() == 1, "avisa del anclaje con tipo desconocido")
	_comprobar(informe.gemas == 1 and gema.material_override != null, "asigna el material de gema")
	_comprobar(mov.is_in_group(&"moviles"), "marca las piezas móviles")
	var anclajes := CascoDef.leer_anclajes_de_escena(raiz)
	_comprobar(anclajes.size() == 1 and anclajes[0].tipo == Tipos.TipoAnclaje.TORRETA, "el casco lee el anclaje como torreta")
	_comprobar(anclajes.size() == 1 and anclajes[0].posicion.is_equal_approx(Vector3(0, 1, 0)), "con su posición relativa al modelo")
	var gemas := AplicadorGemas.buscar_gemas(raiz)
	AplicadorGemas.aplicar_a_todas(raiz, load("res://datos/afinaciones/zafiro_hielo.tres"), _estado("danada"))
	_comprobar(gemas.size() == 1 and gema.get_instance_shader_parameter("grietas") == 0.8, "aplica el estado dañado a la gema")
	raiz.free()


func _prueba_perfiles() -> void:
	print("Perfiles de dificultad")
	var couch: PerfilDificultad = load("res://datos/dificultad/couch_general.tres")
	var abisal: PerfilDificultad = load("res://datos/dificultad/abisal.tres")
	_comprobar(couch.vision == Tipos.Vision.NIEBLA_CLASICA and not couch.ping_delata, "Armchair: niebla clásica y sin castigo por ping")
	_comprobar(abisal.vision == Tipos.Vision.CASI_NULA and abisal.criaturas_reaccionan_al_ruido, "Línea: visión casi nula y todos los sistemas activos")
	var comandante: PerfilDificultad = load("res://datos/dificultad/comandante.tres")
	_comprobar(couch.realce_lectura == 0.0 and comandante.realce_lectura == 0.0, "Armchair y Staff no aclaran el fondo")


func _prueba_niebla() -> void:
	print("Niebla de guerra")
	var mapa: MapaAbismo = load("res://escenas/mapas/mapa_prueba.tscn").instantiate().get_node("Relieve")
	var raiz: Node = mapa.get_parent()
	root.add_child(raiz)
	await process_frame
	var propia := Node3D.new()
	root.add_child(propia)
	propia.global_position = Vector3(-1300, 30, -650)
	SistemaVision.registrar(propia, 0)
	var enemiga := Node3D.new()
	root.add_child(enemiga)
	# A 900 m: fuera del radio de Armchair (700 m) y de Staff (354 m).
	enemiga.global_position = Vector3(-400, 30, -650)
	SistemaVision.registrar(enemiga, 1)
	var v := SistemaVision.new()
	# Radio fijo: la prueba mide la geometría de la niebla, no el balance (el
	# radio de Armchair puede cambiar sin romperla).
	var couch: PerfilDificultad = load("res://datos/dificultad/couch_general.tres").duplicate()
	couch.radio_vision = 700.0
	v.perfil = couch
	v.mapa = mapa
	v.velocidad_aparecer = 1000.0
	v.velocidad_desvanecer = 1000.0
	root.add_child(v)
	v._calcular(1.0)
	_comprobar(v.visibilidad_en(Vector3(-1300, 0, -500)) > 0.9, "Armchair: la nave ve a su alrededor")
	# El borde del radio se difumina en su último 15 %: a 550 m aún se ve pleno.
	_comprobar(v.visibilidad_en(Vector3(-750, 0, -650)) > 0.9, "Armchair: a 550 m ve y el relieve no tapa")
	_comprobar(v.visibilidad_en(Vector3(-400, 0, -650)) < 0.1, "Armchair: a 900 m no ve")
	# Mismo radio fijo: así solo la cresta puede tapar el valle, a 600 m.
	var comandante: PerfilDificultad = load("res://datos/dificultad/comandante.tres").duplicate()
	comandante.radio_vision = 800.0
	v.perfil = comandante
	v._calcular(1.0)
	_comprobar(v.visibilidad_en(Vector3(-1300, 0, -300)) > 0.9, "Staff: ve a campo abierto")
	_comprobar(v.visibilidad_en(Vector3(-700, 0, -650)) < 0.1, "Staff: la cresta oeste tapa el valle")
	# Un casco que no es aliado tapa como un muro; uno aliado, no.
	var detras := Vector3(-1300, 0, -300)
	var ascua: DisenoNave = load("res://datos/cascos/forja/diseno_ascua.tres")
	var muro: Node3D = ascua.casco.modelo.instantiate()
	root.add_child(muro)
	muro.global_position = Vector3(-1300, 30, -500)
	muro.rotation.y = PI * 0.5
	var arm_muro := ArmamentoNave.montar(muro, ascua, 1)
	arm_muro.set_physics_process(false)
	v._calcular(1.0)
	_comprobar(v.visibilidad_en(detras) < 0.1, "Staff: detrás de una nave enemiga no se ve")
	_comprobar(v._muestra(muro) > 0.9, "pero la nave que tapa sí se ve")
	_comprobar(v.visibilidad_en(Vector3(-1450, 0, -500)) > 0.9, "y a su lado también")
	_comprobar(SistemaVision.casco_tapa(arm_muro, propia.global_position, detras), "la IA usa la misma regla: el casco corta la línea")
	_comprobar(not SistemaVision.casco_tapa(arm_muro, propia.global_position, Vector3(-1500, 0, -500)), "y no corta la que pasa de largo")
	v.perfil = couch
	v._calcular(1.0)
	_comprobar(v.visibilidad_en(detras) > 0.9, "Armchair: las naves no tapan la vista")
	v.perfil = comandante
	arm_muro.bando = 0
	v._calcular(1.0)
	_comprobar(v.visibilidad_en(detras) > 0.9, "Staff: una nave aliada no tapa la vista")
	muro.free()
	couch.radio_vision = 450.0
	v.perfil = couch
	var luz := SistemaVision.luz_reveladora(OmniLight3D.new()) as OmniLight3D
	luz.omni_range = 30.0
	luz.light_energy = 3.0
	root.add_child(luz)
	luz.global_position = Vector3(-400, 30, -650)
	v._calcular(1.0)
	_comprobar(v.visibilidad_en(Vector3(-400, 0, -650)) > 0.9, "un fogonazo abre la niebla donde brilla")
	_comprobar(v.explorado_en(Vector3(-400, 0, -650)), "y lo que alumbró queda explorado")
	v._actualizar_enemigos(1.0)
	_comprobar(v.visibilidad_de(enemiga) > 0.9, "la nave enemiga que dispara se ve")
	luz.light_energy = 0.0
	v._calcular(1.0)
	v._actualizar_enemigos(1.0)
	_comprobar(v.visibilidad_de(enemiga) < 0.1, "al apagarse la luz vuelve a la niebla")
	var act := v.contactos_actuales()
	_comprobar(act.size() == 1 and act[0].vista and act[0].posicion == enemiga.global_position,
			"y su recuadro se queda donde se la vio por última vez")
	v.contactos.clear()
	# Sonar: la nave quieta y callada no se oye; si se mueve, deja un punto por
	# barrido y los puntos duran 5 barridos.
	luz.queue_free()
	v._ruido.clear()
	_barrer(v)
	_comprobar(v.contactos.is_empty(), "sonar: una nave quieta y callada no se oye")
	# La cresta oeste queda en medio: a 900 m la roca amortigua el ruido.
	enemiga.global_position += Vector3(0, 0, 30)
	_barrer(v)
	_comprobar(v.contactos.is_empty(), "sonar: tras la cresta, a 900 m, la roca tapa a la que se mueve")
	RocaBatalla.amortigua_sonar = false
	enemiga.global_position += Vector3(0, 0, 30)
	_barrer(v)
	RocaBatalla.amortigua_sonar = true
	_comprobar(v.contactos.size() == 1, "sonar: si la roca no amortigua, a 900 m se la oye a través (%d)" % v.contactos.size())
	v.contactos.clear()
	# Más cerca (650 m) se oye aunque haya roca en medio.
	enemiga.global_position = Vector3(-650, 30, -650)
	v._pos_previa[enemiga] = enemiga.global_position
	for k in 3:
		RocaBatalla.amortigua_sonar = k == 2
		enemiga.global_position += Vector3(0, 0, 30)
		_barrer(v)
	_comprobar(v.contactos.size() == 3, "sonar: la que se mueve deja un punto por barrido (%d)" % v.contactos.size())
	_comprobar(v.contactos_actuales().size() == 1, "y un solo contacto actual")
	var marcas := v.contactos.map(func(c): return c.tras_roca)
	_comprobar(marcas == [false, false, true], "la marca de tras la roca sale solo si la roca amortigua (%s)" % str(marcas))
	var amortigua := ["couch_general", "comandante", "abisal"].map(func(x): return (load("res://datos/dificultad/%s.tres" % x) as PerfilDificultad).roca_amortigua_sonar)
	_comprobar(amortigua == [false, false, true], "la roca amortigua solo en el nivel más difícil (%s)" % str(amortigua))
	# Identificada mientras se la sigue (como si un ping la hubiera identificado).
	v.identificadas[enemiga] = true
	var ultimo: SistemaVision.Contacto = v.contactos[-1]
	_comprobar(ultimo.retraso > 0.0 and v.frescura(ultimo) == 0.0, "latido: el punto no aparece al salir la onda")
	v._t_barrido = ultimo.retraso * 0.5 + 0.01
	_comprobar(v.frescura(ultimo) == 0.0, "ni cuando la onda lo toca")
	v._t_barrido = ultimo.retraso + 0.01
	_comprobar(v.frescura(ultimo) > 0.9, "sino cuando vuelve el eco (el doble de tiempo)")
	for k in 3:
		_barrer(v)
		v._t_barrido = v.periodo_barrido - 0.01
	_comprobar(v.contactos_actuales().size() == 1 and v.contactos_actuales()[0] == ultimo,
			"el recuadro sigue sobre el último punto aunque deje de oírse (hasta perderlo)")
	_comprobar(is_equal_approx(v.presencia(enemiga), 0.4), "y se difumina un escalón por barrido sin oírla (%.2f)" % v.presencia(enemiga))
	_comprobar(v.identificadas.has(enemiga), "la identidad se conserva mientras se sigue el rastro")
	enemiga.global_position += Vector3(0, 0, 0)
	for k in 6:
		_barrer(v)
	_comprobar(v.contactos.is_empty(), "los puntos desaparecen a los 5 barridos")
	_comprobar(not v.identificadas.has(enemiga), "y se pierde con el rastro (quieta y callada 5 barridos)")
	enemiga.global_position = Vector3(-1300, 30, -300)
	v._pos_previa[enemiga] = enemiga.global_position - Vector3(0, 0, 30)
	_barrer(v)
	_comprobar(v.contactos.size() == 1 and not v.contactos[0].tras_roca, "sin roca por medio no lleva la marca (%d contactos)" % v.contactos.size())
	v.contactos.clear()
	# En sigilo el pasivo no la oye moverse; a toda máquina, sí.
	var mot := MotorNave.new()
	mot.velocidad_max = 40.0
	mot.marcha = GrupoFlota.SIGILO
	mot.velocidad = 15.0
	enemiga.set_meta(MotorNave.META, mot)
	v._pos_previa[enemiga] = enemiga.global_position
	for k in 3:
		enemiga.global_position += Vector3(0, 0, 30)
		_barrer(v)
	_comprobar(v.contactos.is_empty(), "sonar: en sigilo la que se mueve no se oye")
	mot.velocidad = 35.0
	enemiga.global_position += Vector3(0, 0, 30)
	_barrer(v)
	_comprobar(v.contactos.size() == 1, "pero se oye mientras aún frena desde toda máquina")
	mot.marcha = GrupoFlota.TODA
	mot.velocidad = 15.0
	enemiga.global_position += Vector3(0, 0, 30)
	_barrer(v)
	_comprobar(v.contactos.size() == 2, "y a toda máquina se oye")
	enemiga.remove_meta(MotorNave.META)
	mot.free()
	for k in 6:
		_barrer(v)
	v.identificadas.erase(enemiga)
	# Un fogonazo muy corto (antiproximidad) abre la niebla aunque se apague
	# antes del siguiente cálculo, y deja de abrirla al caducar.
	var punto := Vector3(-1000, 30, -1000)
	v._calcular(1.0)
	_comprobar(v.visibilidad_en(punto) < 0.1, "(antes del destello, ahí no se ve)")
	SistemaVision.destello_revelador(punto, 24.0, 0.3)
	v._calcular(1.0)
	_comprobar(v.visibilidad_en(punto) > 0.9, "un destello corto abre la niebla aunque su luz ya no exista")
	SistemaVision._destellos.clear()
	SistemaVision.destello_revelador(punto, 24.0, -1.0)
	v._calcular(1.0)
	_comprobar(v.visibilidad_en(punto) < 0.1 and SistemaVision._destellos.is_empty(), "y al caducar deja de abrirla")
	# Torpedos en el radar: los propios, en su sitio; los enemigos pitan en el
	# sonar como las naves, si se les oye.
	var tor := Node3D.new()
	tor.add_to_group(Torpedo.GRUPO)
	tor.set_meta(SistemaVision.META_BANDO, 1)
	root.add_child(tor)
	tor.global_position = propia.global_position + Vector3(0, 0, 600)
	v._calcular(1.0)
	_comprobar(not v.torpedo_en_radar(tor), "radar: el torpedo enemigo en la niebla no se ve en su sitio")
	tor.set_meta(SistemaVision.META_BANDO, 0)
	_comprobar(v.torpedo_en_radar(tor), "radar: el propio sí")
	tor.set_meta(SistemaVision.META_BANDO, 1)
	v.contactos.clear()
	_barrer(v)
	var pitidos := v.contactos.filter(func(k): return k.torpedo)
	_comprobar(pitidos.size() == 1 and pitidos[0].unidad == tor, "sonar: el torpedo enemigo que se oye pita en el barrido")
	var id_tor := tor.get_instance_id()
	v._t_barrido = pitidos[0].retraso + 0.01
	_comprobar(v.contactos_actuales().any(func(k): return k.id == id_tor), "y su marca sale al volver el eco")
	tor.global_position = propia.global_position + Vector3(0, 0, v.alcance_escucha + 200.0)
	v.contactos.clear()
	_barrer(v)
	_comprobar(v.contactos.filter(func(k): return k.torpedo).is_empty(), "sonar: el que está fuera de escucha no")
	# Al estallar desaparece del radar del todo: triángulo y rastro.
	tor.global_position = propia.global_position + Vector3(0, 0, 600)
	for k in 2:
		_barrer(v)
	tor.free()
	v._olvidar_torpedos_acabados()
	_comprobar(v.contactos.filter(func(k): return k.id == id_tor).is_empty() and v.presencia_id(id_tor) == 0.0,
			"el torpedo que estalla desaparece del radar, con su rastro")
	v.contactos.clear()
	for n in [v, propia, enemiga, raiz]:
		n.queue_free()
	await process_frame


## El ping vale para los dos bandos: revela a su alcance, no atraviesa la roca
## y delata a quien lo lanza hasta 2.200 m.
func _prueba_ping() -> void:
	print("Ping de sonar")
	RocaBatalla.mapa = null
	var ascua: DisenoNave = load("res://datos/cascos/forja/diseno_ascua.tres")
	var martillo: DisenoNave = load("res://datos/cascos/forja/diseno_martillo.tres")
	# Lejos de lo que dejan las otras pruebas.
	var o := Vector3(-20000, 30, 0)
	var nueva := func(d: DisenoNave, x: float, bando: int) -> Node3D:
		var n: Node3D = d.casco.modelo.instantiate()
		root.add_child(n)
		n.global_position = o + Vector3(x, 0, 0)
		ArmamentoNave.montar(n, d, bando).set_physics_process(false)
		return n
	var mia: Node3D = nueva.call(ascua, 0.0, 0)
	var cerca: Node3D = nueva.call(martillo, 1200.0, 1)
	var lejos: Node3D = nueva.call(martillo, 2000.0, 1)
	await process_frame
	var abisal: PerfilDificultad = load("res://datos/dificultad/abisal.tres")
	var v := SistemaVision.new()
	v.perfil = abisal
	v.zona = Rect2(o.x - 2500, -2500, 5000, 5000)
	v.set_process(false)
	root.add_child(v)
	var oidos := OidosBando.new()
	oidos.perfil = abisal
	oidos.set_physics_process(false)
	root.add_child(oidos)
	var correr := func(p: PingSonar) -> void:
		p.set_physics_process(false)
		for k in 60:
			p.paso(1.0 / 30.0)
	_comprobar(PingSonar.alcance_de(mia) == 1300.0 and PingSonar.alcance_de(cerca) == 1000.0, "alcance: 1.300 m el Ascua, 1.000 m las demás")
	var p := PingSonar.lanzar(mia)
	_comprobar(p != null and PingSonar.lanzar(mia) == null and PingSonar.espera_de(mia) > 9.0, "una nave no repite el ping hasta pasada la espera")
	correr.call(p)
	_comprobar(v.contactos.size() == 1 and v.contactos[0].unidad == cerca and v.identificadas.has(cerca), "marca e identifica a la quieta que tiene a 1.200 m")
	_comprobar(not v.identificadas.has(lejos), "a la de 2.000 m no llega")
	v._t_barrido = v.contactos[0].retraso + 0.01
	_comprobar(v.contactos_actuales().size() == 1, "y la marca sale al volver el eco")
	_comprobar(v.delatada_por_ping(mia), "la nave propia queda marcada como delatada")
	_comprobar(oidos.rastros().size() == 1 and oidos.rastros()[0].unidad == mia, "el enemigo que la oye sabe dónde está")
	p.paso(PingSonar.ESPERA)
	_comprobar(PingSonar.puede(mia) and not v.delatada_por_ping(mia), "pasada la espera puede repetir")
	# Solo queda la lejana: no la revela, pero ella sí lo oye.
	cerca.global_position = o + Vector3(6000, 0, 0)
	oidos._rastros.clear()
	v.contactos.clear()
	v.identificadas.clear()
	p = PingSonar.lanzar(mia)
	correr.call(p)
	_comprobar(v.contactos.is_empty() and oidos.rastros().size() == 1, "a 2.000 m se delata ante quien no ve")
	p.paso(PingSonar.ESPERA)
	oidos._rastros.clear()
	oidos.perfil = load("res://datos/dificultad/couch_general.tres")
	p = PingSonar.lanzar(mia)
	correr.call(p)
	_comprobar(oidos.rastros().is_empty(), "Armchair: el ping no delata")
	p.paso(PingSonar.ESPERA)
	oidos.perfil = abisal
	# Ping enemigo.
	p = PingSonar.lanzar(lejos)
	correr.call(p)
	_comprobar(v.contactos.size() == 1 and v.contactos[0].unidad == lejos and v.contactos[0].posicion == p.origen, "un ping enemigo a 2.000 m marca dónde se lanzó")
	_comprobar(not v.identificadas.has(lejos), "sin identificar a quien lo lanzó")
	_comprobar(oidos.rastros().is_empty(), "y a esa distancia no te revela")
	p.paso(PingSonar.ESPERA)
	lejos.global_position = o + Vector3(900, 0, 0)
	p = PingSonar.lanzar(lejos)
	correr.call(p)
	_comprobar(oidos.rastros().any(func(r): return r.unidad == mia), "a 900 m sí te revela para su bando")
	for n in [p, v, oidos, mia, cerca, lejos]:
		n.queue_free()
	await process_frame
	# Roca por medio, en el mapa: la cresta oeste, como en la prueba de niebla.
	var mapa: MapaAbismo = load("res://escenas/mapas/mapa_prueba.tscn").instantiate().get_node("Relieve")
	var raiz: Node = mapa.get_parent()
	root.add_child(raiz)
	await process_frame
	var a := Node3D.new()
	root.add_child(a)
	a.global_position = Vector3(-1300, 30, -650)
	SistemaVision.registrar(a, 0)
	var b := Node3D.new()
	root.add_child(b)
	b.global_position = Vector3(-400, 30, -650)
	SistemaVision.registrar(b, 1)
	v = SistemaVision.new()
	v.perfil = abisal
	v.mapa = mapa
	v.set_process(false)
	root.add_child(v)
	p = PingSonar.lanzar(a)
	correr.call(p)
	_comprobar(not v.identificadas.has(b) and v.contactos.is_empty(), "el ping no atraviesa la cresta")
	_comprobar(p.oido_por.has(1), "pero a 900 m se oye a través de ella")
	for n in [p, v, a, b, raiz]:
		n.queue_free()
	await process_frame


func _prueba_rejilla() -> void:
	print("Rejilla de vecinos")
	RejillaEspacial.vaciar()
	var semilla := RandomNumberGenerator.new()
	semilla.seed = 7
	var cosas: Array[Node3D] = []
	for i in 300:
		var n := Node3D.new()
		root.add_child(n)
		n.global_position = Vector3(semilla.randf_range(-2500, 2500), 30, semilla.randf_range(-2500, 2500))
		var radio := 90.0 if i % 50 == 0 else 8.0
		RejillaEspacial.entrar(n, RejillaEspacial.Capa.NAVE if i % 2 == 0 else RejillaEspacial.Capa.CRIATURA, radio)
		n.set_meta(&"radio", radio)
		cosas.append(n)
	RejillaEspacial.refrescar_ya()
	var iguales := true
	for k in 50:
		var p := Vector3(semilla.randf_range(-2500, 2500), 0, semilla.randf_range(-2500, 2500))
		var r := semilla.randf_range(20, 400)
		var a := RejillaEspacial.cerca(p, r)
		var b := cosas.filter(func(n): return Vector2(n.global_position.x - p.x, n.global_position.z - p.z).length() <= r + n.get_meta(&"radio"))
		if a.size() != b.size():
			iguales = false
	_comprobar(iguales, "«cerca» encuentra lo mismo que recorrerlo todo (300 cosas, 50 consultas)")
	var solo_naves := RejillaEspacial.cerca(Vector3.ZERO, 5000.0, RejillaEspacial.Capa.NAVE)
	_comprobar(solo_naves.size() == 150, "las capas filtran: solo naves (%d)" % solo_naves.size())
	var grande := cosas[0]
	grande.global_position = Vector3(1000, 30, 1000)
	RejillaEspacial.refrescar_ya()
	_comprobar(grande in RejillaEspacial.en_segmento(Vector3(1080, 0, 950), Vector3(1080, 0, 1050)), "lo grande se encuentra desde las celdas vecinas que pisa")
	var movida := cosas[1]
	movida.global_position = Vector3(-2000, 30, 2000)
	RejillaEspacial.refrescar_ya()
	_comprobar(movida in RejillaEspacial.cerca(Vector3(-2000, 0, 2000), 5.0), "al moverse cambia de celda")
	var padre := Node3D.new()
	root.add_child(padre)
	movida.reparent(padre)
	RejillaEspacial.refrescar_ya()
	_comprobar(movida in RejillaEspacial.cerca(Vector3(-2000, 0, 2000), 5.0), "cambiar de padre no la saca de la rejilla")
	_comprobar(RejillaEspacial.cantidad(RejillaEspacial.Capa.TORPEDO) == 0 and RejillaEspacial.cantidad(RejillaEspacial.Capa.CRIATURA) == 150, "cuenta por capas (sin torpedos no hace falta buscarlos)")
	var cuantas := RejillaEspacial.cantidad()
	cosas[2].free()
	_comprobar(RejillaEspacial.cantidad() == cuantas - 1, "lo que sale de la escena sale de la rejilla")
	for n in cosas.slice(3):
		n.queue_free()
	cosas[0].queue_free()
	cosas[1].queue_free()
	padre.queue_free()
	await process_frame
	_comprobar(RejillaEspacial.cantidad() == 0, "y la rejilla queda vacía")


func _prueba_atmosferas() -> void:
	print("Perfiles de atmósfera")
	var nombres := ["llanura_abisal", "trinchera", "fumarola_viva", "zona_muerta", "sima", "chasmo"]
	var zonas := {}
	for n in nombres:
		var p: PerfilAtmosfera = load("res://datos/atmosferas/%s.tres" % n)
		zonas[p.zona] = true
	_comprobar(zonas.size() == 6, "hay un perfil por cada zona de la geografía")
	var muerta: PerfilAtmosfera = load("res://datos/atmosferas/zona_muerta.tres")
	var viva: PerfilAtmosfera = load("res://datos/atmosferas/fumarola_viva.tres")
	var llanura: PerfilAtmosfera = load("res://datos/atmosferas/llanura_abisal.tres")
	_comprobar(muerta.cantidad_motas == 0, "la zona muerta no tiene motas vivas (sin microorganismos no hay vida)")
	_comprobar(viva.cantidad_motas > llanura.cantidad_motas * 10, "la fumarola viva tiene mucha más vida que el lado oscuro")
	_comprobar(llanura.alcance_niebla < viva.alcance_niebla and llanura.color_fondo.get_luminance() < viva.color_fondo.get_luminance(),
		"la llanura es lo más oscuro y cerrado")
	var medio := PerfilAtmosfera.mezclar(llanura, viva, 0.5)
	_comprobar(is_equal_approx(medio.alcance_niebla, (llanura.alcance_niebla + viva.alcance_niebla) * 0.5), "mezclar interpola los números")
	_comprobar(medio.color_motas.is_equal_approx(llanura.color_motas.lerp(viva.color_motas, 0.5)), "mezclar interpola los colores")
	_comprobar(PerfilAtmosfera.mezclar(llanura, viva, 0.0).zona == llanura.zona and PerfilAtmosfera.mezclar(llanura, viva, 1.0).zona == viva.zona,
		"los extremos de la mezcla devuelven cada perfil")
	var env := viva.crear_environment()
	_comprobar(env.fog_enabled and env.fog_mode == Environment.FOG_MODE_DEPTH, "el entorno usa niebla por distancia")
	viva.ajustar_niebla_a_distancia(env, 1000.0)
	_comprobar(env.fog_depth_end > 1000.0 and env.fog_depth_begin < 1000.0, "la niebla se coloca alrededor del foco de la cámara")

	var zona := ZonaAtmosfera.new()
	zona.radio = 100.0
	zona.borde = 100.0
	root.add_child(zona)
	_comprobar(is_equal_approx(zona.peso_en(Vector3(50, 0, 0)), 1.0), "una zona manda del todo dentro de su radio")
	var w := zona.peso_en(Vector3(150, 0, 0))
	_comprobar(w > 0.0 and w < 1.0, "y se difumina en el borde (%.2f)" % w)
	_comprobar(zona.peso_en(Vector3(250, 0, 0)) == 0.0, "y no cuenta fuera")
	zona.perfil = muerta
	var atm := Atmosfera.new()
	atm.perfil_base = llanura
	root.add_child(atm)
	_comprobar(atm.perfil_en(Vector3.ZERO).cantidad_motas == 0, "la atmósfera toma el perfil de la zona donde mira la cámara")
	_comprobar(atm.perfil_en(Vector3(500, 0, 0)).cantidad_motas == llanura.cantidad_motas, "y el base fuera de las zonas")
	atm.usar_zonas = false
	atm.solo_luz_natural = true
	atm._crear_nodos()
	atm._actualizar_perfil()
	_comprobar(is_equal_approx(atm._luz.light_energy, llanura.energia_luz_lectura * atm.luz_general_natural)
		and is_equal_approx(atm._entorno.environment.ambient_light_energy, llanura.energia_ambiente * atm.luz_general_natural),
		"con luz natural, la luz general del perfil se multiplica")
	atm.free()
	zona.free()


func _prueba_relieve() -> void:
	print("Relieve de un mapa de batalla")
	var g := GeneradorRelieve.new()
	g.preparar(Vector2(1000, 1000), 10.0)
	_comprobar(g.puntos == Vector2i(101, 101), "la rejilla tiene un punto cada 10 m")
	_comprobar(g.fraccion_navegable() == 0.0, "un mapa empieza siendo roca maciza")
	g.estampar_tramo(Vector2(-500, 0), Vector2(500, 0), 100.0, 100.0)
	g.estampar_tramo(Vector2(0, 100), Vector2(0, 400), 40.0, 40.0, 60.0)
	g.calcular_distancias()
	g.calcular_alturas()
	_comprobar(g.es_navegable(Vector2(0, 0)) and g.es_navegable(Vector2(300, -90)), "la trinchera es navegable")
	_comprobar(not g.es_navegable(Vector2(300, -160)), "fuera de la trinchera hay roca")
	_comprobar(absf(g.altura_en(Vector2(0, 0))) <= g.relieve_suelo + 0.01, "el fondo es plano: es el tablero (%.2f m)" % g.altura_en(Vector2(0, 0)))
	var lejos := g.altura_en(Vector2(300, -480))
	_comprobar(lejos > g.altura_borde, "lejos del borde la roca sube por encima de la primera repisa (%.0f m)" % lejos)
	# 30 m dentro de la roca la pared ya debe estar arriba: es casi vertical.
	var pie := g.altura_en(Vector2(-300, -100 - 30))
	_comprobar(pie > g.altura_borde * 0.6, "las paredes son casi verticales (%.0f m a 30 m del borde)" % pie)
	_comprobar(g.veta[g.indice(g.punto_de(Vector2(70, 300)).x, g.punto_de(Vector2(70, 300)).y)] > 0.0, "el chasmo deja vetas en la roca de al lado")
	_comprobar(g.veta[g.indice(g.punto_de(Vector2(300, -130)).x, g.punto_de(Vector2(300, -130)).y)] == 0.0, "una trinchera normal no tiene vetas")
	var img := g.imagen_navegable()
	_comprobar(img.get_width() == 101 and img.get_pixel(50, 50).r > 0.5, "exporta la máscara navegable como imagen")
	_comprobar(is_equal_approx(GeneradorRelieve._escalonar(0.5, 2), 0.5) and GeneradorRelieve._escalonar(0.3, 3) < 0.3, "las repisas son escalones")


func _prueba_mapa_abismo() -> void:
	print("Mapa del Abismo con tallas")
	var mapa := _mapa_con_tallas()
	var cuello := Curve.new()
	cuello.add_point(Vector2(0.0, 1.0))
	cuello.add_point(Vector2(0.5, 0.3))
	cuello.add_point(Vector2(1.0, 1.0))
	(mapa.get_child(0) as TallaTrinchera).perfil_ancho = cuello
	root.add_child(mapa)
	_comprobar(mapa.relieve != null and mapa.get_child_count(true) > mapa.get_child_count(), "genera el relieve al entrar en la escena")
	_comprobar(mapa.es_navegable(Vector3(-450, 0, 80)), "se navega por el ancho completo de la trinchera")
	_comprobar(not mapa.es_navegable(Vector3(0, 0, 80)), "el cuello de botella estrecha el paso")
	_comprobar(mapa.es_navegable(Vector3(0, 0, 0)), "pero el centro del cuello sigue abierto")
	_comprobar(mapa.es_navegable(Vector3(0, 0, 400)) and not mapa.es_navegable(Vector3(0, 0, 220)), "la llanura abre su propio hueco")
	mapa.position = Vector3(1000, 0, 0)
	mapa.regenerar()
	_comprobar(mapa.es_navegable(Vector3(1000, 0, 0)), "las consultas siguen al mapa cuando se mueve")
	_comprobar(mapa.ultima_duracion_ms < 5000, "regenerar es rápido (%d ms)" % mapa.ultima_duracion_ms,
		"mide las fases de GeneradorRelieve y arregla la que crece; bajar la resolución del mapa solo lo esconde")
	mapa.free()


func _prueba_roca_batalla() -> void:
	print("La roca para disparos y sonar, y se deja morder")
	var mapa := _mapa_con_tallas()
	root.add_child(mapa)
	_comprobar(RocaBatalla.mapa == mapa, "el mapa se apunta solo como roca de la batalla")
	_comprobar(RocaBatalla.libre(Vector3(-400, 0, 0), Vector3(400, 0, 0)), "a lo largo de la trinchera la línea está libre")
	var corte = RocaBatalla.corte(Vector3(0, 0, 0), Vector3(0, 0, 400))
	_comprobar(corte != null and corte.z > 70.0 and corte.z < 140.0, "hacia la pared, la línea se corta en el borde (%s)" % str(corte))
	_comprobar(RocaBatalla.corte_proyectil(Vector3(0, 0, 95), Vector3(0, 0, 105), 0.0) == null, "un disparo recién salido de la boca no choca todavía")
	_comprobar(RocaBatalla.corte_proyectil(Vector3(0, 0, 95), Vector3(0, 0, 105), 100.0) != null, "más adelante sí choca con la roca")
	_comprobar(RocaBatalla.corte(Vector3(0, 0, 105), Vector3(0, 0, -50)) == null, "desde una boca que pisa la pared se sale de la roca sin chocar")
	var d_libre := RocaBatalla.distancia_sonar(Vector3(-300, 0, 0), Vector3(100, 0, 0), 600.0)
	var d_roca := RocaBatalla.distancia_sonar(Vector3(0, 0, 0), Vector3(0, 0, 400), 600.0)
	_comprobar(is_equal_approx(d_libre, 400.0), "sin roca el sonar oye a la distancia real")
	var hasta_roca := RocaBatalla.metros_hasta_roca(Vector3(0, 0, 0), Vector3(0, 0, 400))
	_comprobar(absf(hasta_roca - corte.z) <= 10.0, "los metros hasta la roca son los del corte (%.0f y %.0f m)" % [hasta_roca, corte.z])
	_comprobar(is_equal_approx(d_roca, hasta_roca + (400.0 - hasta_roca) * 2.0), "desde la roca, cada metro cuesta el doble (%.0f m equivalentes)" % d_roca)
	var d_cerca := RocaBatalla.distancia_sonar(Vector3(0, 0, 0), Vector3(0, 0, 250), 600.0)
	_comprobar(d_cerca > 250.0 and d_cerca <= 600.0, "de cerca se oye aunque haya roca (%.0f m equivalentes)" % d_cerca)
	var peor := 0.0
	for k in 72:
		var fin := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 72.0) * 500.0
		var fino = RocaBatalla.corte(Vector3.ZERO, fin)
		var rapido := RocaBatalla.metros_hasta_roca(Vector3.ZERO, fin)
		if fino == null or rapido == INF:
			peor = maxf(peor, 0.0 if fino == null and rapido == INF else INF)
		else:
			peor = maxf(peor, absf(rapido - (fino as Vector3).length()))
	_comprobar(peor <= 15.0, "y saltar el agua libre no se come la roca en ninguna dirección (%.0f m de diferencia)" % peor)
	var oyente := Node3D.new()
	root.add_child(oyente)
	var perfil := PerfilRocaSonar.new(2, 600.0)
	perfil.actualizar([oyente] as Array[Node3D], 0.1, true)
	@warning_ignore("integer_division")
	var al_norte := perfil.metros_en(oyente, PerfilRocaSonar.DIRECCIONES / 4)
	var a_lo_largo := perfil.metros_en(oyente, 0)
	_comprobar(absf(al_norte - hasta_roca) <= 15.0 and a_lo_largo > 500.0, "la onda se dibuja con la misma roca que se oye (%.0f y %.0f m)" % [al_norte, a_lo_largo])
	oyente.free()
	_comprobar(RocaBatalla.tapa_sonar(Vector3(0, 0, 0), Vector3(0, 0, 250)) and not RocaBatalla.tapa_sonar(Vector3(-300, 0, 0), Vector3(100, 0, 0)), "y se sabe si se oye a través de la roca")
	var oye := SistemaVision.escucha([Vector3(0, 0, 0), Vector3(-300, 0, 0)] as Array[Vector3], Vector3(100, 0, 0), 600.0)
	_comprobar(is_equal_approx(oye[0], 100.0) and oye[1] == Vector3.ZERO, "la escucha dice qué nave la oye mejor (%s)" % str(oye))
	var suelo := RocaBatalla.altura_suelo(Vector3(-200, 0, 0))
	var toca = RocaBatalla.corte_suelo(Vector3(-200, suelo + 4.0, 0), Vector3(-196, suelo - 4.0, 0))
	_comprobar(toca != null and absf(toca.y - suelo) < 0.5 and absf(toca.x + 198.0) < 0.6, "un disparo que cae toca el suelo donde lo cruza (%s)" % str(toca))
	_comprobar(RocaBatalla.corte_suelo(Vector3(-200, suelo + 20.0, 0), Vector3(-196, suelo + 12.0, 0)) == null, "por encima del suelo sigue en el agua")

	var alto := mapa.altura_en(Vector3(0, 0, 180))
	_comprobar(mapa.morder(Vector3(0, 0, 180), 15.0, 5.0), "un mordisco en roca alta la toca")
	_comprobar(absf(mapa.altura_en(Vector3(0, 0, 180)) - (alto - 5.0)) < 0.05, "y la baja en el centro (%.1f -> %.1f m)" % [alto, mapa.altura_en(Vector3(0, 0, 180))])
	_comprobar(not mapa.es_navegable(Vector3(0, 0, 180)), "un mordisco pequeño no abre brecha")
	_comprobar(not mapa.morder(Vector3(0, 0, 0), 15.0, 50.0), "morder agua libre no hace nada")
	var avisos := [0, 0]
	mapa.relieve_mordido.connect(func(_z): avisos[0] += 1)
	mapa.brecha_abierta.connect(func(_z): avisos[1] += 1)
	for z in range(100, 260, 20):
		mapa.morder(Vector3(0, 0, z), 30.0, 400.0)
	mapa._aplicar_mordiscos()
	_comprobar(avisos[0] == 1 and avisos[1] == 1, "los mordiscos de un fotograma se avisan juntos, con brecha")
	_comprobar(mapa.es_navegable(Vector3(0, 0, 180)), "mordiscos fuertes abren paso por la pared")
	_comprobar(RocaBatalla.libre(Vector3(0, 0, 0), Vector3(0, 0, 400)), "y por la brecha ya pasan los disparos y el sonido")
	var forma := (mapa.get_child(mapa.get_child_count(true) - 1, true).get_node("Colision").get_child(0) as CollisionShape3D).shape as HeightMapShape3D
	_comprobar(forma.map_data == mapa.relieve.alturas, "la colisión sigue al relieve mordido")
	mapa.free()
	_comprobar(not RocaBatalla.hay_mapa() and RocaBatalla.libre(Vector3.ZERO, Vector3(0, 0, 400)), "sin mapa todo está libre")
	_comprobar(RocaBatalla.corte_suelo(Vector3(0, 10, 0), Vector3(0, -500, 0)) == null, "sin mapa no hay suelo")


func _prueba_prefijos_forja() -> void:
	print("Prefijos y anclajes nuevos (Forja)")
	var raiz := Node3D.new()
	for nombre in ["anc_antiprox_01", "anc_aliento_01", "anc_purga_01", "anc_escudo_01"]:
		var n := Node3D.new()
		n.name = nombre
		raiz.add_child(n)
	var mallas := {}
	for nombre in ["brasa_chimeneas", "luz_casco", "tobera_motores"]:
		var m := MeshInstance3D.new()
		m.name = nombre
		raiz.add_child(m)
		mallas[nombre] = m
	var informe := ProcesadorModelo.procesar(raiz)
	_comprobar(informe.anclajes == 4 and informe.avisos.is_empty(), "reconoce antiprox, aliento, purga y escudo")
	var tipos := CascoDef.leer_anclajes_de_escena(raiz).map(func(a): return a.tipo)
	_comprobar(tipos == [Tipos.TipoAnclaje.ANTIPROX, Tipos.TipoAnclaje.ALIENTO, Tipos.TipoAnclaje.PURGA, Tipos.TipoAnclaje.ESCUDO], "con su tipo correcto")
	_comprobar(mallas.brasa_chimeneas.is_in_group(LucesNave.GRUPO_BRASAS), "brasa_ va al grupo brasas")
	_comprobar(mallas.luz_casco.is_in_group(LucesNave.GRUPO_LUCES), "luz_ va al grupo luces")
	_comprobar(mallas.tobera_motores.is_in_group(LucesNave.GRUPO_TOBERAS), "tobera_ va al grupo toberas")
	raiz.free()
	_prueba_mapa_horneado()


func _prueba_mapa_horneado() -> void:
	print("Mapa horneado de casco")
	var raiz := Node3D.new()
	var mapa := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGB8))
	var mallas: Array[MeshInstance3D] = []
	for k in 2:
		var std := StandardMaterial3D.new()
		std.resource_name = "forja_acero_oscuro"
		if k == 0:
			std.ao_enabled = true
			std.ao_texture = mapa
		var malla := MeshInstance3D.new()
		malla.name = "pieza_%d" % k
		var caja := BoxMesh.new()
		caja.material = std
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, caja.get_mesh_arrays())
		am.surface_set_material(0, std)
		malla.mesh = am
		raiz.add_child(malla)
		mallas.append(malla)
	ProcesadorModelo.procesar(raiz)
	var con := mallas[0].get_surface_override_material(0) as ShaderMaterial
	var sin := mallas[1].get_surface_override_material(0) as ShaderMaterial
	_comprobar(con != null and con.get_shader_parameter(&"usar_horneado") == true and con.get_shader_parameter(&"mapa_horneado") == mapa, "pasa el mapa horneado al shader de casco")
	_comprobar(sin != null and sin.get_shader_parameter(&"usar_horneado") != true, "sin mapa, el material compartido queda igual")
	_comprobar(sin == load(ProcesadorModelo.CARPETA_MATERIALES_CASCO + "forja_acero_oscuro.tres"), "y sigue siendo el compartido")
	raiz.free()
	var nave: Node = (load("res://datos/cascos/forja/ascua.tres") as CascoDef).modelo.instantiate()
	var horneadas := 0
	for n in CascoDef._todos_los_nodos(nave):
		if n is MeshInstance3D:
			for i in n.get_surface_override_material_count():
				var m := n.get_surface_override_material(i) as ShaderMaterial
				if m and m.get_shader_parameter(&"usar_horneado") == true:
					horneadas += 1
	_comprobar(horneadas > 0, "la Ascua importada usa su mapa horneado (%d superficies)" % horneadas)
	nave.free()


func _contar(lista: Array, tipo: Tipos.TipoAnclaje) -> int:
	return lista.filter(func(a): return a.tipo == tipo).size()


func _prueba_modelo_ascua() -> void:
	print("Modelo de la Ascua")
	var casco: CascoDef = load("res://datos/cascos/forja/ascua.tres")
	var a := casco.anclajes
	_comprobar(_contar(a, Tipos.TipoAnclaje.TORRETA) == 1, "1 torreta")
	_comprobar(_contar(a, Tipos.TipoAnclaje.TUBO_PROA) == 2, "2 tubos de torpedos")
	_comprobar(_contar(a, Tipos.TipoAnclaje.ANTIPROX) == 4, "4 antiproximidad (2 por lado)")
	_comprobar(_contar(a, Tipos.TipoAnclaje.PURGA) >= 1, "al menos una salida de purga")
	_comprobar(_contar(a, Tipos.TipoAnclaje.NUCLEO) == 1, "un núcleo")
	var tubo := casco.buscar_anclaje("anc_tubo_01")
	var motor := casco.buscar_anclaje("anc_motor_01")
	_comprobar(tubo != null and motor != null and tubo.posicion.z < -4.0 and motor.posicion.z > 6.0, "la proa mira a -Z y la popa a +Z")
	var errores := (load("res://datos/cascos/forja/diseno_ascua.tres") as DisenoNave).validar()
	_comprobar(errores.is_empty(), "el diseño por defecto es válido %s" % [errores])
	var nave := casco.modelo.instantiate()
	var gemas := AplicadorGemas.buscar_gemas(nave)
	_comprobar(gemas.size() == 2, "2 gemas conductoras, una por costado (%d)" % gemas.size())
	var luces := LucesNave.buscar(nave, LucesNave.GRUPO_LUCES)
	_comprobar(not luces.is_empty() and not LucesNave.buscar(nave, LucesNave.GRUPO_BRASAS).is_empty() and not LucesNave.buscar(nave, LucesNave.GRUPO_TOBERAS).is_empty(), "tiene luces, brasas y toberas")
	LucesNave.fijar(nave, LucesNave.GRUPO_LUCES, 0.0)
	var mat := luces[0].get_surface_override_material(0) as StandardMaterial3D
	_comprobar(mat != null and mat.emission_energy_multiplier == 0.0, "las luces se pueden apagar")
	var otra := casco.modelo.instantiate()
	var mat_otra := LucesNave.buscar(otra, LucesNave.GRUPO_LUCES)[0].mesh.surface_get_material(0) as StandardMaterial3D
	_comprobar(mat_otra.emission_energy_multiplier > 0.0, "apagar una nave no apaga a las demás")
	var moviles := 0
	for n in CascoDef._todos_los_nodos(nave):
		if n.is_in_group(&"moviles"):
			moviles += 1
	_comprobar(moviles >= 3, "la torreta de bola y las antiproximidad son móviles (%d)" % moviles)
	nave.free()
	otra.free()


## En la oscuridad las gemas son puntos: menores que la gema de cerca, visibles de lejos.
func _prueba_puntos_gema() -> void:
	print("Puntos de luz de las gemas")
	var aliento := Vector3(9.67, 9.8, 5.59)
	var lentes := Vector3(23.82, 2.46, 0.46)
	var farol := Vector3(2.12, 3.9, 2.45)
	var punto := func(m: Vector3, d: float) -> float: return SistemaVision.tamano_punto_gema(m, d)
	_comprobar(punto.call(aliento, 300.0) <= 5.5, "el Apagavelas no pasa de 5,5 m (%.1f)" % punto.call(aliento, 300.0))
	_comprobar(punto.call(lentes, 300.0) < punto.call(aliento, 300.0), "las lentes, largas y finas, no son una bola de su largo (%.1f)" % punto.call(lentes, 300.0))
	_comprobar(punto.call(aliento, 300.0) > punto.call(farol, 300.0) * 1.5, "de cerca el Apagavelas se distingue de un farol (%.1f y %.1f)" % [punto.call(aliento, 300.0), punto.call(farol, 300.0)])
	_comprobar(is_equal_approx(punto.call(Vector3.ONE * 0.2, 1100.0), 1100.0 * SistemaVision.PUNTO_GEMA_MIN), "de lejos una gema pequeña se sigue viendo (%.1f m a 1100)" % punto.call(Vector3.ONE * 0.2, 1100.0))


## Las naves de Hadal: que no pesen más que su equivalente de la Forja, que cada farol sea
## una gema, que lleven zonas y que su diseño monte las armas que pidió Mariano.
func _prueba_modelos_hadal() -> void:
	print("Modelos de Hadal")
	for par in [["tenebrario", "crisol", 14, 0, 8], ["sepulcro", "martillo", 2, 2, 4], ["vigilia", "ascua", 3, 2, 4]]:
		var nave := (load("res://modelos/hadal/%s.glb" % par[0]) as PackedScene).instantiate()
		var ref := (load("res://modelos/forja/%s.glb" % par[1]) as PackedScene).instantiate()
		var a := _peso(nave)
		var b := _peso(ref)
		_comprobar(a.triangulos <= b.triangulos and a.superficies <= b.superficies, "%s no pesa más que %s (%s frente a %s)" % [par[0], par[1], a, b])
		var faroles := AplicadorGemas.buscar_gemas(nave).filter(func(g): return String(g.name).begins_with("gema_farol"))
		_comprobar(faroles.size() == par[2], "%s: cada farol es una gema (%d de %d)" % [par[0], faroles.size(), par[2]])
		var lamparas := CascoDef._todos_los_nodos(nave).filter(func(n): return n is Light3D)
		_comprobar(lamparas.is_empty(), "%s: sin lámparas propias" % par[0])
		var zonas := CascoDef.leer_zonas_de_escena(nave)
		_comprobar(Tipos.ZONAS.all(func(z): return zonas.has(z)), "%s: tiene las 6 zonas" % par[0])
		_comprobar(nave.find_child("anc_torreta_02", true, false) != null and nave.find_child("mov_torreta_02", true, false) != null, "%s: dos torretas que giran" % par[0])
		for pieza in CascoDef._todos_los_nodos(nave).filter(func(n): return n is MeshInstance3D and n.name.begins_with("mov_")):
			var anc := nave.find_child(String(pieza.name).replace("mov_", "anc_"), true, false) as Node3D
			var bulto: AABB = pieza.get_aabb()
			_comprobar(pieza.basis.is_equal_approx(anc.basis) and -bulto.position.z > bulto.end.z * 1.5, "%s: los cañones de %s miran a su frente (z de %.1f a %.1f)" % [par[0], pieza.name, bulto.position.z, bulto.end.z], "la pieza mov_ se exportó sin el giro de su anc_ (hadal_juego.py)")
		nave.free()
		ref.free()
		var d: DisenoNave = load("res://datos/cascos/hadal/diseno_%s.tres" % par[0])
		var errores := d.validar()
		_comprobar(errores.is_empty(), "%s: diseño válido (%s)" % [par[0], ", ".join(errores)])
		_comprobar(d.casco.tonelaje == (load("res://datos/cascos/forja/%s.tres" % par[1]) as CascoDef).tonelaje, "%s: mismo tonelaje que %s" % [par[0], par[1]])
		var montadas := {}
		for asig in d.asignaciones:
			var tipo := d.casco.buscar_anclaje(asig.anclaje_id).tipo
			montadas[tipo] = montadas.get(tipo, 0) + 1
		_comprobar(montadas.get(Tipos.TipoAnclaje.TORRETA, 0) == 2 and montadas.get(Tipos.TipoAnclaje.TUBO_PROA, 0) == par[3] and montadas.get(Tipos.TipoAnclaje.ANTIPROX, 0) == par[4], "%s: 2 torretas, %d tubos y %d antiproximidad (por tipo: %s)" % [par[0], par[3], par[4], montadas])
		_comprobar(montadas.get(Tipos.TipoAnclaje.ALIENTO, 0) == (1 if par[0] == "tenebrario" else 0), "%s: solo el Arca lleva superarma" % par[0])
		_comprobar(d.casco.buscar_anclaje("anc_torreta_01").zona == "proa" and d.casco.buscar_anclaje("anc_torreta_02").zona == "popa", "%s: una torreta a proa y otra a popa" % par[0])
	var suya: ArmaDef = load("res://datos/armas/hadal/flak_doble_pesado.tres")
	var triple: ArmaDef = load("res://datos/armas/forja/torreta_triple.tres")
	_comprobar(suya.canones == 2 and is_equal_approx(suya.dano_por_rafaga() / 2.0, triple.dano_por_rafaga() / 3.0 * 1.4) and is_equal_approx(suya.cadencia, triple.cadencia), "cada tubo del Tenebrario pega un 40 %% más que uno de la triple del Crisol (%.2f y %.2f por disparo)" % [suya.dano_por_rafaga() / suya.canones, triple.dano_por_rafaga() / triple.canones])


## Triángulos y superficies que se dibujan de un modelo (sin las cajas de zona).
func _peso(raiz: Node) -> Dictionary:
	var peso := {"triangulos": 0, "superficies": 0}
	for n in CascoDef._todos_los_nodos(raiz):
		if n is MeshInstance3D and n.visible:
			peso.superficies += n.mesh.get_surface_count()
			for i in n.mesh.get_surface_count():
				peso.triangulos += n.mesh.surface_get_array_index_len(i) / 3
	return peso


func _prueba_modelo_crisol() -> void:
	print("Modelo del Crisol")
	var casco: CascoDef = load("res://datos/cascos/forja/crisol.tres")
	var a := casco.anclajes
	_comprobar(_contar(a, Tipos.TipoAnclaje.ALIENTO) == 1, "1 Aliento de Batis")
	_comprobar(_contar(a, Tipos.TipoAnclaje.TORRETA) == 2, "2 torretas (triple delante, doble pesada en la popa)")
	_comprobar(_contar(a, Tipos.TipoAnclaje.ANTIPROX) == 8, "8 antiproximidad (4 por lado)")
	_comprobar(_contar(a, Tipos.TipoAnclaje.TUBO_PROA) == 0, "sin torpedos")
	_comprobar(_contar(a, Tipos.TipoAnclaje.PURGA) == 2, "una chimenea de purga por torreta")
	var aliento := casco.buscar_anclaje("anc_aliento_01")
	var mas_adelante := a.all(func(x): return x.posicion.z >= aliento.posicion.z)
	_comprobar(aliento != null and mas_adelante, "el Aliento está en la punta de la proa")
	var errores := (load("res://datos/cascos/forja/diseno_crisol.tres") as DisenoNave).validar()
	_comprobar(errores.is_empty(), "el diseño por defecto es válido %s" % [errores])
	var nave := casco.modelo.instantiate()
	var gemas := AplicadorGemas.buscar_gemas(nave)
	_comprobar(gemas.size() > 3, "lleva más gemas conductoras que la Ascua (%d)" % gemas.size())
	var largo := 0.0
	for n in CascoDef._todos_los_nodos(nave):
		if n is MeshInstance3D:
			largo = maxf(largo, (n as MeshInstance3D).get_aabb().size.z)
	_comprobar(largo > 170.0 and largo < 200.0, "mide unos 180 m (%.0f)" % largo)
	nave.free()


func _prueba_efectos_armas() -> void:
	print("Efectos de armas")
	var antes := EfectosArmas.bando_jugador
	EfectosArmas.bando_jugador = 0
	_comprobar(EfectosArmas.color_bando(0) == EfectosArmas.COLOR_PROPIO, "estela propia en color propio")
	_comprobar(EfectosArmas.color_bando(1) == EfectosArmas.COLOR_ENEMIGO, "estela enemiga en color enemigo")
	EfectosArmas.bando_jugador = 1
	_comprobar(EfectosArmas.color_bando(1) == EfectosArmas.COLOR_PROPIO, "el color sigue al bando del jugador")
	EfectosArmas.bando_jugador = antes
	var e := EfectosArmas.burbujas(10, 2.0, 1.0, Color(1, 0.2, 0.1), 1)
	var m := e.material_override as ShaderMaterial
	_comprobar(m != null and Color(m.get_shader_parameter("tinte")).is_equal_approx(EfectosArmas.color_bando(1)), "burbujas de estela con el agua teñida")
	_comprobar(e.color_ramp.get_point_count() == 5, "estela caliente que se enfría al color de bando")
	e.free()
	_comprobar(ResourceLoader.exists(ExplosionSubmarina.RUTA_ATLAS), "atlas de explosión de Blender")
	_comprobar(ImpactoCasco.hay_atlas(), "atlas de impacto de Blender")
	var raiz := Node3D.new()
	root.add_child(raiz)
	var ex := EfectosArmas.explosion(raiz, Vector3.ZERO, 6.0, Color(1, 0.3, 0.1), 40.0, 1.0)
	var im := EfectosArmas.impacto(raiz, Vector3.ZERO, 8.0, Color(1, 0.3, 0.1), 40.0, 0.8, Vector3.BACK)
	_comprobar(ex is ExplosionSubmarina and im is ImpactoCasco, "explosión e impacto se crean")
	_comprobar(is_equal_approx(ex.radio, 6.0 * EfectosArmas.ESCALA_ESTALLIDOS) and is_equal_approx(ex._luz.omni_range, 40.0), "se dibujan más grandes sin cambiar la niebla que abren")
	var corto := EfectosArmas.fogonazo(raiz, Vector3.ZERO, 2.0, Color.RED, 24.0, 0.12, 12.0, Vector3.FORWARD, 0.0, true)
	_comprobar(not corto._luz.is_in_group(SistemaVision.GRUPO_LUZ), "la luz corta de la antiproximidad es solo para el ojo")
	var camara := Camera3D.new()
	camara.far = 5000.0
	raiz.add_child(camara)
	camara.make_current()
	camara.global_position = Vector3(0.0, 0.0, 20.0)
	_comprobar(EfectosEffekseer.se_ve(camara, Vector3.ZERO, 10.0), "Effekseer: se ve lo que está en el encuadre")
	_comprobar(not EfectosEffekseer.se_ve(camara, Vector3(0.0, 0.0, 200.0), 10.0), "Effekseer: no se ve detrás de la cámara")
	_comprobar(EfectosEffekseer.se_ve(camara, Vector3(0.0, 0.0, 25.0), 10.0), "Effekseer: sí si asoma aunque su centro quede fuera")
	_comprobar(not EfectosEffekseer.se_ve(camara, Vector3(0.0, 0.0, -4000.0), 1.0), "Effekseer: no se ve lo que queda de un par de píxeles")
	if EfectosEffekseer.disponible():
		var lejos := EfectosEffekseer.lanzar(raiz, "explosion", Vector3(0.0, 0.0, -4000.0), 0.2, Color.RED)
		_comprobar(lejos != null and not lejos.visible, "Effekseer: el que no se distingue nace oculto")
		# Muy cerca: sin pantalla, la ventana de las pruebas es de 64 píxeles.
		camara.global_position = Vector3(0.0, 0.0, -3997.0)
		EfectosEffekseer._revisar()
		_comprobar(lejos != null and lejos.visible, "Effekseer: y aparece al acercar la cámara")
		camara.global_position = Vector3(0.0, 0.0, 20.0)
		EfectosEffekseer._revisar()
		_comprobar(lejos != null and not lejos.visible, "Effekseer: y se oculta al alejarla")
	raiz.queue_free()



func _prueba_bengala() -> void:
	print("Bengala y su brasa")
	var raiz := Node3D.new()
	root.add_child(raiz)
	var def: ProyectilDef = load("res://datos/proyectiles/bengala.tres")
	var bengala := Bengala.lanzar(raiz, Vector3(0, 60, 0), Vector3(0, 60, 0), def)
	bengala._process(0.1)
	var lejana := Bengala.lanzar(raiz, Vector3.ZERO, Vector3(900, 0, 0), def)
	var vuelo := 0.0
	while not lejana.encendida() and vuelo < 60.0:
		lejana._process(0.05)
		vuelo += 0.05
	_comprobar(vuelo < 7.0, "vuela 900 m en menos de 7 s (%.1f s)" % vuelo)
	lejana.free()
	for b in raiz.get_children().filter(func(n): return n is BrasaBengala and n.global_position.x > 1.0):
		b.free()
	var brasas := raiz.get_children().filter(func(n): return n is BrasaBengala)
	_comprobar(bengala.encendida() and brasas.size() == 1, "al encenderse suelta una brasa")
	var brasa: BrasaBengala = brasas[0]
	_comprobar(brasa._luz.is_in_group(SistemaVision.GRUPO_LUZ), "la brasa abre la niebla como toda luz")
	var y_antes := brasa.global_position.y
	var cae := true
	var minimo := INF
	var maximo := 0.0
	# Sin mapa no hay suelo: cae todo el rato. Se mide antes de que empiece a apagarse.
	while brasa._t < def.duracion_brasa * (1.0 - BrasaBengala.APAGADO) - 0.1:
		brasa._process(0.05)
		cae = cae and (brasa.posada() or brasa.global_position.y < y_antes)
		y_antes = brasa.global_position.y
		minimo = minf(minimo, brasa._luz.light_energy)
		maximo = maxf(maximo, brasa._luz.light_energy)
	_comprobar(cae and brasa.global_position.y < 60.0, "la brasa cae")
	_comprobar(maximo > minimo * 3.0, "la brasa parpadea (de %.1f a %.1f)" % [minimo, maximo])
	_comprobar(minimo >= 2.0, "el parpadeo no cierra la niebla")
	while brasa.encendida():
		brasa._process(0.05)
	_comprobar(not brasa._luz.visible and not brasa._nucleo.visible, "la brasa se apaga al final")
	raiz.free()


func _prueba_punteria_bengalas() -> void:
	print("Apuntar varias bengalas")
	var e: Node = load("res://escenas/prueba_ui_batalla.tscn").instantiate()
	root.add_child(e)
	await process_frame
	e.set_process(false)
	var b: PunteriaBengalas = e.bengalas
	b.set_process(false)
	var def: ProyectilDef = load("res://datos/proyectiles/bengala.tres")
	_comprobar(def.duracion_luz_impacto == 12.0 and def.recarga_bengala == 15.0, "arde 12 s y recarga en 15 s")
	e.seleccion = e.motores.slice(0, 3)
	# Separados más que RADIO_CLIC en píxeles fijos: la ventana sin pantalla es diminuta.
	var centro: Vector2 = root.get_visible_rect().size * 0.5
	var donde := [centro - Vector2(40, 0), centro, centro + Vector2(40, 0)]
	var en_agua := func() -> int: return e.get_children().filter(func(n): return n is Bengala and not n.is_queued_for_deletion()).size()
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
	await process_frame


## El botón Aliento sin naves elegidas: pasa de un Arca a otra y se elige a dónde dispara.
func _prueba_punteria_aliento() -> void:
	print("Apuntar el Aliento entre Arcas")
	var pantalla := _pantalla_de_prueba()
	var e: Node = load("res://escenas/prueba_ui_batalla.tscn").instantiate()
	pantalla.add_child(e)
	await process_frame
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
	var punto: Vector3 = e._punto_bajo_raton(pos)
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
	await process_frame


## Doble Retroceso, la F con y sin nave elegida y el panel de órdenes.
func _prueba_controles_batalla() -> void:
	print("Cámara y panel de órdenes")
	var pantalla := _pantalla_de_prueba()
	var e: Node = load("res://escenas/prueba_ui_batalla.tscn").instantiate()
	pantalla.add_child(e)
	await process_frame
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
	await create_timer(MandoCamara.DOBLE_MS / 1000.0 + 0.1).timeout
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
	await process_frame


func _evento_clic(pos: Vector2, boton: MouseButton, doble: bool) -> InputEventMouseButton:
	var c := InputEventMouseButton.new()
	c.button_index = boton
	c.pressed = true
	c.double_click = doble
	c.position = pos
	return c


## Pulsa el izquierdo en `desde`, lleva el ratón a `hasta` y lo suelta, por donde entra el ratón de verdad.
func _arrastrar_en(pantalla: Viewport, desde: Vector2, hasta: Vector2) -> void:
	var c := _evento_clic(desde, MOUSE_BUTTON_LEFT, false)
	c.button_mask = MOUSE_BUTTON_MASK_LEFT
	pantalla.push_input(c, true)
	var m := InputEventMouseMotion.new()
	m.position = hasta
	m.relative = hasta - desde
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	pantalla.push_input(m, true)
	c = _evento_clic(hasta, MOUSE_BUTTON_LEFT, false)
	c.pressed = false
	pantalla.push_input(c, true)


## `b`: PunteriaBengalas o PunteriaAliento.
func _clic(b: Object, pos: Vector2, boton := MOUSE_BUTTON_LEFT, doble := false) -> void:
	var c := _evento_clic(pos, boton, doble)
	b.entrada(c)
	c.pressed = false
	c.double_click = false
	b.entrada(c)


## Pulsa los dos botones en ese orden, arrastra `mover` píxeles y los suelta.
func _dos_botones(entrada: Callable, orden: Array, pos: Vector2, mover: Vector2) -> void:
	var mascaras := {MOUSE_BUTTON_LEFT: MOUSE_BUTTON_MASK_LEFT, MOUSE_BUTTON_RIGHT: MOUSE_BUTTON_MASK_RIGHT}
	var mascara := 0
	for boton in orden:
		mascara |= mascaras[boton]
		var c := _evento_clic(pos, boton, false)
		c.button_mask = mascara
		entrada.call(c)
	var m := InputEventMouseMotion.new()
	m.position = pos + mover
	m.relative = mover
	m.button_mask = mascara
	entrada.call(m)
	for boton in orden:
		mascara &= ~mascaras[boton]
		var c := _evento_clic(pos + mover, boton, false)
		c.pressed = false
		c.button_mask = mascara
		entrada.call(c)


func _prueba_gestor_luces() -> void:
	print("Gestor de luces")
	_comprobar(is_equal_approx(GestorLuces.alcance_util(10.0, 1.0, 1000.0, 0.02), 500.0), "recorta el alcance donde la luz ya no se nota")
	_comprobar(is_equal_approx(GestorLuces.alcance_util(10.0, 1.0, 60.0, 0.02), 60.0), "sin pasar nunca del alcance de la luz")
	var cerca := GestorLuces.pantalla_cubierta(50.0, 200.0, 0.7, 1.78)
	var lejos := GestorLuces.pantalla_cubierta(50.0, 800.0, 0.7, 1.78)
	_comprobar(cerca > lejos and GestorLuces.pantalla_cubierta(50.0, 10.0, 0.7, 1.78) == 1.0, "una luz cuesta más cuanto más pantalla toca")
	_comprobar(GestorLuces.repartir(PackedFloat32Array([1.0, 9.0]), PackedFloat32Array([1.0, 1.0]), 2.0) == PackedFloat32Array([1.0, 1.0]), "si caben todas, todas enteras")
	var pesos := GestorLuces.repartir(PackedFloat32Array([1.0, 9.0, 4.0]), PackedFloat32Array([1.0, 1.0, 1.0]), 1.5)
	_comprobar(pesos[1] == 1.0 and is_equal_approx(pesos[2], 0.5) and pesos[0] == 0.0, "el presupuesto va primero a las que más alumbran")
	# Muchas luces a la vez: el gasto no pasa del presupuesto y los nodos, que
	# leen la niebla y la IA, siguen como estaban.
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.global_position = Vector3(0, 0, 300)
	cam.make_current()
	var luces: Array[OmniLight3D] = []
	for i in 60:
		var l := OmniLight3D.new()
		l.omni_range = 300.0
		l.light_energy = 5.0 + i
		l.omni_attenuation = 1.0
		SistemaVision.luz_reveladora(l)
		root.add_child(l)
		luces.append(l)
	for i in 4:
		await process_frame
	var g := GestorLuces.instancia()
	var tope: float = GestorLuces.NIVELES[GestorLuces.nivel].presupuesto
	_comprobar(g != null and g.encendidas > 0 and g.encendidas < 60 and g.gastado <= tope + 1.0, "60 luces grandes caben en el presupuesto (%d dibujadas)" % (g.encendidas if g else -1),
		"GestorLuces.repartir o el coste de pantalla_cubierta; quitar luces de la escena o subir el presupuesto no lo arregla")
	var intactas := true
	for i in 60:
		intactas = intactas and luces[i].visible and is_equal_approx(luces[i].light_energy, 5.0 + i) and is_equal_approx(luces[i].omni_range, 300.0)
	_comprobar(intactas, "sin tocar los valores que leen la niebla y la IA")
	for l in luces:
		l.free()
	cam.free()
	await process_frame
	_comprobar(g.encendidas == 0, "olvida las luces borradas")
	_prueba_luces_ambiente()
	_prueba_sellar_disco()
	await _prueba_rafagas()


## Las luces de decorado no son fuente de visión, caen siempre en el mismo sitio
## y tienen su parte del presupuesto aunque haya una batalla encima.
func _prueba_luces_ambiente() -> void:
	print("Luces de ambiente")
	var campo := LucesAmbiente.new()
	campo.cantidad = 6
	campo.radio = 50.0
	root.add_child(campo)
	var antes := campo.luces().map(func(l: OmniLight3D) -> Vector3: return l.global_position)
	_comprobar(antes.size() == 6 and campo.luces().all(func(l: OmniLight3D) -> bool: return not l.is_in_group(SistemaVision.GRUPO_LUZ)), "no abren la niebla de guerra")
	campo.recolocar()
	_comprobar(antes == campo.luces().map(func(l: OmniLight3D) -> Vector3: return l.global_position), "la misma semilla da el mismo campo")
	campo.free()


## El círculo que abre la niebla, contra la cuenta celda a celda.
func _prueba_sellar_disco() -> void:
	print("Niebla: círculos de luz")
	var v := SistemaVision.new()
	v.zona = Rect2(0.0, 0.0, 600.0, 400.0)
	v.ancho = ceili(600.0 / v.tamano_celda)
	v.alto = ceili(400.0 / v.tamano_celda)
	v._objetivo.resize(v.ancho * v.alto)
	var esperado := PackedFloat32Array()
	esperado.resize(v.ancho * v.alto)
	var azar := RandomNumberGenerator.new()
	azar.seed = 7
	for k in 40:
		var c := Vector3(azar.randf_range(-50.0, 650.0), 0.0, azar.randf_range(-50.0, 450.0))
		var r := azar.randf_range(1.0, 150.0)
		var fuerza := 1.0 if k % 2 else 0.6
		v._sellar_disco(c, r, fuerza)
		var rc := r / v.tamano_celda
		for i in esperado.size():
			var d := Vector2(i % v.ancho + 0.5, floorf(float(i) / v.ancho) + 0.5).distance_to(Vector2(c.x, c.z) / v.tamano_celda)
			esperado[i] = maxf(esperado[i], clampf((rc - d) / maxf(rc * 0.15, 1.0), 0.0, 1.0) * fuerza)
	var peor := 0.0
	var tocadas := 0
	for i in esperado.size():
		peor = maxf(peor, absf(esperado[i] - v._objetivo[i]))
		tocadas += int(v._objetivo[i] > 0.0)
	_comprobar(peor < 0.0001, "40 círculos al azar abren lo mismo que celda a celda (diferencia %.6f)" % peor)
	_comprobar(v._tocadas.size() == tocadas, "cada celda se apunta una sola vez")
	v.free()


func _prueba_rafagas() -> void:
	print("Ráfagas de partículas")
	var raiz := Node3D.new()
	root.add_child(raiz)
	for i in 30:
		EfectosArmas.impacto(raiz, Vector3.ZERO, 8.0, Color.RED, 60.0, 0.9, Vector3.RIGHT)
		EfectosArmas.explosion(raiz, Vector3.ZERO, 20.0, Color.RED, 60.0, 0.9)
	await process_frame
	await process_frame
	var materiales := {}
	for m: MeshInstance3D in raiz.find_children("*", "MeshInstance3D", true, false):
		if m.get_parent() is ExplosionSubmarina or m.get_parent() is ImpactoCasco:
			materiales[m.material_override] = true
	_comprobar(materiales.size() <= 3, "los estallidos del mismo color comparten material (%d)" % materiales.size())
	var estallido := raiz.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is ExplosionSubmarina)[0] as ExplosionSubmarina
	estallido._process(1.0)
	await process_frame
	_comprobar(estallido.find_children("*", "OmniLight3D", true, false).is_empty() and not estallido.is_queued_for_deletion(),
		"la luz y el foco se van al apagarse, antes que la bola")
	var emisores := raiz.find_children("*", "GPUParticles3D", true, false)
	_comprobar(emisores.size() == 2, "60 estallidos comparten dos emisores (%d)" % emisores.size())
	var b: RafagasParticulas = RafagasParticulas._emisores[[raiz.get_world_3d().scenario, true]]
	_comprobar(b.visible and b._siguiente == 30 * (18 + 3), "cada burbuja tiene su sitio")
	var suben := true
	for i in b._siguiente:
		suben = suben and b._datos[(7 * b._huecos + i) * 4] > 0.0
	_comprobar(suben, "las burbujas de estallidos e impactos suben, ninguna se queda quieta")
	b._process(60.0)
	_comprobar(not b.visible, "el emisor descansa cuando no queda ninguna")
	raiz.free()
	_comprobar(not is_instance_valid(b), "se va con su escena")


## Cada arma suena a lo suyo, el golpe cae cuando se ve reventar y las voces tienen tope.
func _prueba_sonidos() -> void:
	print("Sonidos")
	var escena := Node3D.new()
	root.add_child(escena)
	var casos := {
		"forja/torreta_mediana": "canon_ligero", "forja/torreta_doble": "canon_ligero", "forja/torreta_triple": "canon_pesado",
		"forja/tubo_torpedos": "torpedo", "forja/aliento_batis": "aliento",
		"hadal/flak_mediano": "flak_ligero", "hadal/flak_doble": "flak_mediano", "hadal/flak_doble_pesado": "flak_pesado",
	}
	for id: String in casos:
		var arma: ArmaDef = load("res://datos/armas/%s.tres" % id)
		var sonido: SonidoDef = arma.proyectil.sonido
		_comprobar(sonido != null and sonido.resource_path.get_file() == casos[id] + ".tres" and sonido.tomas.size() == 3 and not sonido.tomas.has(null), "%s suena a %s, con tres tomas (sale %s)" % [id, casos[id], sonido.resource_path.get_file() if sonido else "nada"])
		_comprobar(AudioServer.get_bus_index(sonido.bus) > 0, "su bus existe (%s)" % sonido.bus)
		# Solo el flak es una implosión: lo demás revienta en el acto.
		if not id.begins_with("hadal/"):
			_comprobar(sonido.golpe == 0.0, "%s suena en cuanto estalla (golpe a los %.3f s)" % [id, sonido.golpe])
			continue
		var im := ImplosionHelada.new()
		im.radio = arma.proyectil.radio_explosion
		escena.add_child(im)
		_comprobar(absf(im.segundos_hasta_reventar() - sonido.golpe) < 0.002, "revienta a la vez que se ve (%.3f s y %.3f)" % [sonido.golpe, im.segundos_hasta_reventar()])
		im.free()
	var canonazos := {
		"forja/torreta_mediana": "canonazo_ligero", "forja/torreta_doble": "canonazo_ligero", "forja/torreta_triple": "canonazo_pesado",
		"forja/antiproximidad": "", "forja/tubo_torpedos": "", "hadal/flak_mediano": "",
	}
	for id: String in canonazos:
		var disparo: SonidoDef = (load("res://datos/armas/%s.tres" % id) as ArmaDef).proyectil.sonido_disparo
		var sale := disparo.resource_path.get_file().get_basename() if disparo else ""
		_comprobar(sale == canonazos[id] and (disparo == null or (disparo.tomas.size() == 3 and not disparo.tomas.has(null) and disparo.bus == Sonidos.BUS_DISPAROS and AudioServer.get_bus_index(disparo.bus) > 0)), "%s dispara con «%s» (sale «%s»)" % [id, canonazos[id], sale])
	var tubo: ArmaDef = load("res://datos/armas/forja/tubo_torpedos.tres")
	_comprobar(GeneradorExplosiones.receta_arma(tubo, ExplosionDef.Detonacion.DERRIBO).sonido == GeneradorExplosiones.SONIDO_DERRIBO, "el torpedo derribado tiene el suyo")
	var toma: AudioStream = Sonidos.TORPEDO.otra_toma()
	var repetida := false
	for i in 20:
		var otra := Sonidos.TORPEDO.otra_toma()
		repetida = repetida or otra == toma
		toma = otra
	_comprobar(not repetida, "nunca la misma toma dos veces seguidas")
	# Una implosión a lo lejos es más pequeña y revienta antes: la toma empieza por en medio.
	var flak: SonidoDef = load("res://datos/sonidos/flak_pesado.tres")
	Sonidos.tocar(escena, Vector3.ZERO, flak, flak.golpe - 0.1)
	var s: Sonidos = escena.get_node("Sonidos")
	await physics_frame
	await process_frame
	_comprobar(s._voces.size() == 1 and s._voces[0].playing and s._voces[0].get_playback_position() >= 0.09, "si revienta antes, la toma empieza adelantada (%.3f s, al menos 0,09)" % s._voces[0].get_playback_position())
	for i in Sonidos.MAX_DISPAROS * 2:
		Sonidos.tocar(escena, Vector3.ZERO, load("res://datos/sonidos/canonazo_pesado.tres"))
	var disparos := s._voces.filter(func(v: AudioStreamPlayer3D) -> bool: return v.bus == Sonidos.BUS_DISPAROS).size()
	_comprobar(disparos == Sonidos.MAX_DISPAROS and s._voces.size() == disparos + 1, "los disparos no pasan de %d voces (%d, y %d en total)" % [Sonidos.MAX_DISPAROS, disparos, s._voces.size()])
	for i in Sonidos.MAX_VOCES * 2:
		Sonidos.tocar(escena, Vector3.ZERO, Sonidos.CANON_LIGERO)
	_comprobar(s._voces.size() == Sonidos.MAX_VOCES, "no pasa de %d voces" % Sonidos.MAX_VOCES)
	Sonidos.tocar(escena, Vector3.ZERO, Sonidos.TORPEDO)
	_comprobar(s._voces.any(func(v: AudioStreamPlayer3D) -> bool: return Sonidos.TORPEDO.tomas.has(v.stream)), "con todas ocupadas, un torpedo le quita el sitio a un cañón")
	var en_explosiones := func() -> int: return s._voces.filter(func(v: AudioStreamPlayer3D) -> bool: return v.bus == &"Explosiones").size()
	var antes: int = en_explosiones.call()
	for i in Sonidos.MAX_VOCES:
		Sonidos.tocar(escena, Vector3.ZERO, load("res://datos/sonidos/canonazo_pesado.tres"))
	_comprobar(en_explosiones.call() == antes, "con todas ocupadas, ningún disparo corta una explosión (de %d quedan %d)" % [antes, en_explosiones.call()])
	Sonidos.tocar(escena, Vector3.ZERO, PingSonar.SONIDO)
	for i in Sonidos.MAX_VOCES * 2:
		Sonidos.tocar(escena, Vector3.ZERO, load("res://datos/sonidos/aliento.tres"))
	_comprobar(s._voces.any(func(v: AudioStreamPlayer3D) -> bool: return PingSonar.SONIDO.tomas.has(v.stream)), "y ninguna explosión corta el ping")
	escena.free()
	# El ping: suena el tuyo, no el del enemigo.
	for bando in 2:
		var mundo := Node3D.new()
		root.add_child(mundo)
		var nave := Node3D.new()
		mundo.add_child(nave)
		SistemaVision.registrar(nave, bando)
		PingSonar.lanzar(nave)
		var voces := mundo.get_node_or_null("Sonidos")
		_comprobar((voces != null) == (bando == EfectosArmas.bando_jugador), "ping del bando %d: %s" % [bando, "suena" if voces else "callado"])
		mundo.free()
	await process_frame


func _prueba_generador_explosiones() -> void:
	print("Generador de explosiones")
	var raiz := Node3D.new()
	root.add_child(raiz)
	var mina := ExplosionDef.preset(ExplosionDef.Detonacion.MINA)
	_comprobar(not mina.con_metal and mina.con_columna and mina.radio_min_columna == 0.0, "la mina estalla en agua libre con columna")
	GeneradorExplosiones.detonar(raiz, Vector3.ZERO, ExplosionDef.preset(ExplosionDef.Detonacion.CONTACTO), 1.0, Color(1, 0.3, 0.1), Vector3.BACK, 0.0)
	var piezas := {}
	for n in raiz.get_children():
		var sc: Script = n.get_script()
		piezas[sc.get_global_name() if sc else n.get_class()] = true
	_comprobar(piezas.has("ExplosionSubmarina") and piezas.has("ImpactoCasco") and piezas.has("Destello"), "contacto: pulso, metal y destello")
	var antes := raiz.get_child_count()
	GeneradorExplosiones.detonar(raiz, Vector3.ZERO, ExplosionDef.preset(ExplosionDef.Detonacion.CONTACTO), 1.0, Color.BLACK, Vector3.UP, 50.0)
	var con_metal := false
	for n in raiz.get_children().slice(antes):
		con_metal = con_metal or n is ImpactoCasco
	_comprobar(not con_metal, "lejos del casco no salta metal")
	antes = raiz.get_child_count()
	GeneradorExplosiones.detonar(raiz, Vector3.ZERO, ExplosionDef.preset(ExplosionDef.Detonacion.IMPACTO))
	var con_pulso := false
	for n in raiz.get_children().slice(antes):
		con_pulso = con_pulso or n is ExplosionSubmarina
	_comprobar(not con_pulso, "el golpe directo no hace burbuja de gas")
	var arma_t: ArmaDef = load("res://datos/armas/forja/tubo_torpedos.tres")
	var rt := GeneradorExplosiones.receta_arma(arma_t, ExplosionDef.Detonacion.CONTACTO)
	_comprobar(is_equal_approx(rt.radio, arma_t.proyectil.radio_explosion) and rt == GeneradorExplosiones.receta_arma(arma_t, ExplosionDef.Detonacion.CONTACTO), "receta del arma con el radio del proyectil y guardada")
	_comprobar(is_equal_approx(GeneradorExplosiones.escala_a_distancia(arma_t, 0.0), 1.0) and GeneradorExplosiones.escala_a_distancia(null, 100.0) == 1.0, "escala por distancia de tiro")
	var sec := GeneradorExplosiones.detonar(raiz, Vector3.ZERO, ExplosionDef.preset(ExplosionDef.Detonacion.SECUNDARIA))
	_comprobar(sec._cadena.size() == 5, "la secundaria programa su cadena")
	antes = raiz.get_child_count()
	sec._process(10.0)
	var nuevas := 0
	for n in raiz.get_children().slice(antes):
		if n is GeneradorExplosiones:
			nuevas += 1
	_comprobar(sec._cadena.is_empty() and nuevas == 5, "la cadena se dispara entera")
	for f in ["golpe_directo", "contacto", "proximidad", "mina", "secundaria", "derribo"]:
		_comprobar(load("res://datos/explosiones/%s.tres" % f) is ExplosionDef, "receta %s" % f)
	raiz.queue_free()


func _prueba_punto_impacto() -> void:
	print("Punto de impacto sobre el casco")
	var d: DisenoNave = load("res://datos/cascos/forja/diseno_martillo.tres")
	var n: Node3D = d.casco.modelo.instantiate()
	root.add_child(n)
	var arm := ArmamentoNave.montar(n, d, 1)
	await physics_frame
	await physics_frame
	# Disparo de frente a la proa y de costado, desde lejos.
	var casos := [[Vector3(0, 0, -400), Vector3(0, 0, 400)], [Vector3(400, 0, 0), Vector3(-400, 0, 0)], [Vector3(300, 0, -300), Vector3(-300, 0, 300)]]
	var sobre_malla := true
	var mas_cerca := true
	for c in casos:
		var g := ArmamentoNave.choque_segmento(self, c[0], c[1], null, 0)
		if g.is_empty():
			sobre_malla = false
			continue
		var corte = arm.caja.intersects_segment(c[0], c[1])
		# El punto queda en la malla: un rayo corto hacia dentro lo vuelve a encontrar.
		var s := arm.superficie(g.punto - (c[1] - c[0]).normalized() * 1.0, c[1] - c[0])
		sobre_malla = sobre_malla and not s.is_empty() and (s.punto as Vector3).distance_to(g.punto) < 0.5
		mas_cerca = mas_cerca and c[0].distance_to(g.punto) >= c[0].distance_to(corte) - 0.01
	_comprobar(sobre_malla, "el impacto cae sobre la malla del casco")
	_comprobar(mas_cerca, "nunca por delante de la caja: la malla está dentro")
	n.queue_free()

## Mapas de escaramuza: iguales para los dos bandos, repetibles y con varias rutas.
func _prueba_mapa_escaramuza() -> void:
	print("Mapas de escaramuza")
	var malos: Array[String] = []
	var plantas := {}
	for simetria: MapaAbismo.Simetria in [MapaAbismo.Simetria.GIRO, MapaAbismo.Simetria.ESPEJO]:
		for lado: float in MapaEscaramuza.TAMANOS.values():
			for semilla in range(1, 7):
				var m := MapaEscaramuza.crear(semilla, simetria, lado, semilla - 1)
				var b := m.boceto
				var fallo := "" if m.valido else "no cumple"
				for i in b.abierto.size():
					if b.abierto[i] != b.abierto[b.gemelo(i, simetria == MapaAbismo.Simetria.GIRO)]:
						fallo += " no es simétrico"
						break
				if m.rutas < MapaEscaramuza.RUTAS_MIN or not b.conectados(Vector2(m.salida_propia.x, m.salida_propia.z), Vector2(m.salida_enemiga.x, m.salida_enemiga.z)):
					fallo += " %d rutas" % m.rutas
				if m.fumarolas.any(func(f: Vector3) -> bool: return not b.es_navegable(Vector2(f.x, f.z))):
					fallo += " fumarola en la roca"
				var navegable := b.fraccion_navegable()
				if navegable < 0.4 or navegable > 0.9:
					fallo += " %d %% navegable" % int(navegable * 100)
				if fallo != "":
					malos.append("%d/%d/%d:%s" % [semilla, simetria, int(lado), fallo])
				plantas[b.abierto.hex_encode().hash()] = true
				m.free()
	_comprobar(malos.is_empty(), "36 mapas de los seis tipos, iguales para los dos bandos y con dos rutas o más %s" % [malos])
	_comprobar(plantas.size() == 36, "todos distintos (%d)" % plantas.size())
	var tipos := {}
	for semilla in range(1, 41):
		tipos[MapaEscaramuza.tipo_de(semilla)] = true
	_comprobar(tipos.size() == MapaEscaramuza.Centro.size(), "en 40 números salen todos los tipos (%d)" % tipos.size())
	var a := MapaEscaramuza.crear(5, MapaAbismo.Simetria.GIRO, 3600.0)
	var b := MapaEscaramuza.crear(5, MapaAbismo.Simetria.GIRO, 3600.0)
	_comprobar(a.boceto.abierto == b.boceto.abierto and a.salida_propia == b.salida_propia, "el mismo número da el mismo mapa")
	a.free()
	b.free()


## Escaramuza: se eligen las flotas y el mapa, y la batalla sale como se eligió.
func _prueba_escaramuza() -> void:
	print("Escaramuza")
	AjustesEscaramuza.propias.assign([2, 4])
	AjustesEscaramuza.enemigas.assign([2, 4])
	FlotaJugador.faccion = &"forja"
	AjustesEscaramuza.faccion_enemiga = &"forja"
	AjustesEscaramuza.semilla = 3
	AjustesEscaramuza.lado = 3600.0
	var p: Control = load("res://escenas/escaramuza.tscn").instantiate()
	root.add_child(p)
	await process_frame
	p._cambiar_nave(AjustesEscaramuza.propias, 0, 1)
	_comprobar(AjustesEscaramuza.propias == [2, 4], "con seis escoltas no cabe otra")
	p._cambiar_nave(AjustesEscaramuza.propias, 1, -1)
	p._cambiar_nave(AjustesEscaramuza.propias, 0, 1)
	_comprobar(AjustesEscaramuza.propias == [3, 3], "quitando un Ascua cabe otro Martillo")
	p.enemiga_al_azar()
	var azar := AjustesEscaramuza.total(AjustesEscaramuza.enemigas)
	_comprobar(azar > 0 and azar <= AjustesEscaramuza.MAX_ESCOLTAS, "la flota enemiga al azar respeta el tope (%d)" % azar)
	p.igualar_enemiga()
	_comprobar(AjustesEscaramuza.enemigas == [3, 3], "la enemiga se puede igualar a la tuya")
	var hadal: Button = p.find_children("*", "Button", true, false).filter(func(b): return b.text == FlotaJugador.FACCIONES[&"hadal"].nombre)[0]
	hadal.pressed.emit()
	_comprobar(AjustesEscaramuza.faccion_enemiga == &"hadal" and hadal.button_pressed and FlotaJugador.faccion == &"forja", "la facción enemiga se cambia sin tocar la tuya")
	_comprobar(_textos(p).contains("Tenebrario") and _textos(p).contains("Crisol") and AjustesEscaramuza.enemigas == [3, 3], "y salen los nombres de sus naves, con los mismos tamaños")
	p.elegir_faccion_enemiga(&"forja")
	_comprobar(not _textos(p).contains("Tenebrario"), "y se puede volver a la Forja")
	var antes: int = p.mapa.boceto.abierto.hex_encode().hash()
	p._numero.value = 4
	_comprobar(AjustesEscaramuza.semilla == 4 and p.mapa.boceto.abierto.hex_encode().hash() != antes, "cambiar el número genera otro mapa")
	p.queue_free()
	await process_frame

	AjustesEscaramuza.enemigas.assign([1, 2])
	AjustesBatalla.dificultad = 1
	# Un módulo distinto en cada clase, para reconocer las naves del astillero.
	var inteligentes := {"Crisol": "torreta_triple_inteligente", "Martillo": "torreta_doble_inteligente", "Ascua": "torreta_mediana_inteligente"}
	for d in FlotaJugador.naves():
		for a in d.asignaciones:
			if a.anclaje_id == "anc_torreta_01":
				a.modulo = load("res://datos/armas/forja/%s.tres" % inteligentes[d.casco.nombre])
	var e: Node = load("res://escenas/batalla_escaramuza.tscn").instantiate()
	root.add_child(e)
	var veces := [0]
	e.mapa.relieve.regenerado.connect(func(): veces[0] += 1)
	await process_frame
	e.set_process(false)
	var cuenta := func(naves: Array) -> Array:
		return [e.CRISOL, e.MARTILLO, e.ASCUA].map(func(d) -> int: return naves.filter(func(n): return ArmamentoNave.de(n).diseno.casco == d.casco).size())
	var propias: Array = e.motores.map(func(m): return m.nave)
	_comprobar(cuenta.call(propias) == [1, 3, 3] and cuenta.call(e.enemigos()) == [1, 1, 2], "salen las flotas elegidas %s contra %s" % [cuenta.call(propias), cuenta.call(e.enemigos())])
	var mios: Array = propias.map(func(n): return ArmamentoNave.de(n).diseno)
	_comprobar(mios.map(func(d): return d.nombre) == ["Crisol", "Martillo I", "Martillo II", "Martillo III", "Ascua I", "Ascua II", "Ascua III"], "tus naves salen numeradas por clase %s" % [mios.map(func(d): return d.nombre)])
	var con_inteligente := func(d: DisenoNave) -> bool: return d.asignaciones.any(func(a): return a.modulo is ArmaDef and a.modulo.municion == "Munición inteligente")
	_comprobar(mios.all(con_inteligente) and not e.enemigos().any(func(n): return con_inteligente.call(ArmamentoNave.de(n).diseno)), "todas las tuyas llevan los módulos del astillero y ninguna enemiga")
	FlotaJugador.ruta = FlotaJugador.ruta
	var en_roca: Array = (propias + e.enemigos()).filter(func(n: Node3D) -> bool: return RocaBatalla.es_roca(n.global_position))
	_comprobar(en_roca.is_empty(), "ninguna sale dentro de la roca %s" % [en_roca.map(func(n): return "%s %s" % [n.name, n.global_position])])
	_comprobar(e._nivel == 1, "con la dificultad elegida")
	var r: GeneradorRelieve = e.mapa.relieve.relieve
	var distintos := 0
	for i in r.abierto.size():
		var j := r.gemelo(i, true)
		if r.abierto[i] != r.abierto[j] or r.alturas[i] != r.alturas[j]:
			distintos += 1
	_comprobar(distintos == 0 and e.mapa.relieve.avisos.is_empty(), "el relieve es igual para los dos bandos (%d puntos distintos) %s" % [distintos, e.mapa.relieve.avisos])
	await create_timer(0.6).timeout
	_comprobar(veces[0] == 0, "y no se genera dos veces (%d de más, en %d ms)" % [veces[0], e.mapa.relieve.ultima_duracion_ms],
		"algo cambia el mapa después de generarlo; busca quién llama a regenerar, no lo ignores la segunda vez")
	var crisol := MotorNave.de(e.arca.nave)
	var ruta := RutasMapa.de(e.mapa.relieve).ruta(e.arca.nave.global_position, e.salida(), crisol.holgura())
	_comprobar(not ruta.is_empty(), "el Crisol enemigo tiene camino hasta tu salida")
	# Un mordisco en la roca se cura al repetir.
	var roca := Vector3.INF
	for i in r.abierto.size():
		if r.abierto[i] == 0 and r.dist_a_abierto[i] > 30.0:
			roca = Vector3(r.origen.x + (i % r.puntos.x) * r.resolucion, 0, r.origen.y + (i / r.puntos.x) * r.resolucion)
			break
	e.mapa.relieve.morder(roca, 60.0, 500.0)
	e.mapa.relieve._process(0.0)
	_comprobar(e.mapa.relieve.es_navegable(roca), "un impacto fuerte abre la roca")
	e.repetir_batalla()
	await process_frame
	_comprobar(not e.mapa.relieve.es_navegable(roca) and cuenta.call(e.enemigos()) == [1, 1, 2], "y al repetir vuelve a estar entera, con las mismas flotas")
	e.arca.recibir_dano(10000.0)
	e._revisar_final()
	_comprobar(e.terminada and _textos(e.hud._final).contains("Victoria"), "hundir el Crisol enemigo es victoria")
	e.queue_free()
	await process_frame
	for bandos: Array in [[&"forja", &"hadal"], [&"hadal", &"forja"], [&"hadal", &"hadal"]]:
		await _prueba_escaramuza_facciones(bandos[0], bandos[1])
	FlotaJugador.faccion = &"forja"
	AjustesEscaramuza.faccion_enemiga = &"forja"
	_olvidar_dificultad()


## Una escaramuza entre dos facciones: cada bando con sus naves y su color, y la IA
## mueve y dispara a las suyas.
func _prueba_escaramuza_facciones(propia: StringName, enemiga: StringName) -> void:
	FlotaJugador.faccion = propia
	AjustesEscaramuza.faccion_enemiga = enemiga
	AjustesEscaramuza.propias.assign([1, 2])
	AjustesEscaramuza.enemigas.assign([1, 2])
	var e: Node = load("res://escenas/batalla_escaramuza.tscn").instantiate()
	root.add_child(e)
	await process_frame
	e.set_process(false)
	var cascos := func(naves: Array) -> Array: return naves.map(func(n): return ArmamentoNave.de(n).diseno.casco)
	var de := func(faccion: StringName) -> Array: return FlotaJugador.fabrica(faccion).map(func(d): return d.casco)
	var mias: Array = e.motores.map(func(m): return m.nave)
	var suyas: Array = e.enemigos()
	var bien: bool = cascos.call(mias).all(func(c): return c in de.call(propia)) and cascos.call(suyas).all(func(c): return c in de.call(enemiga))
	var titulo := "%s contra %s: " % [propia, enemiga]
	_comprobar(bien and suyas.size() == 4 and e.arca.diseno.casco == de.call(enemiga)[0], titulo + "cada bando lleva sus naves, con su Arca (%s contra %s)" % [mias.map(func(n): return n.name), suyas.map(func(n): return ArmamentoNave.de(n).diseno.casco.nombre)])
	var mio: Afinacion = ArmamentoNave.de(mias[0]).afinacion
	_comprobar(suyas.all(func(n): return ArmamentoNave.de(n).afinacion != mio), titulo + "y se distinguen por el color de las gemas")
	# Una de las tuyas, a tiro de la armada y sin roca por medio.
	var ia: IaFlota = e.ias[0]
	var cebo: Node3D = mias[-1]
	for i in 16:
		var sitio := ia.centro() + Vector3(-450, 0, 0).rotated(Vector3.UP, TAU * i / 16.0)
		if not RocaBatalla.es_roca(sitio) and RocaBatalla.libre(sitio, ia.centro(), 0.0, 20.0, 10.0):
			cebo.global_position = sitio
			break
	var disparos := 0
	for i in 600:
		await physics_frame
		ArmamentoNave.de(cebo).dano_recibido = 0.0
		disparos = 0
		for n in e.enemigos():
			disparos += ArmamentoNave.de(n).disparos_hechos
		if disparos > 0:
			break
	_comprobar(ia.estado == IaFlota.Estado.ATACA and disparos > 0, titulo + "la IA ataca con su flota (%s, %d disparos)" % [IaFlota.NOMBRES[ia.estado], disparos])
	e.arca.recibir_dano(10000.0)
	e._revisar_final()
	_comprobar(e.terminada and _textos(e.hud._final).contains("%s enemigo destruido" % e.arca.diseno.casco.nombre), titulo + "se gana al hundir su Arca")
	e.queue_free()
	await process_frame


## Editor: se ponen naves en los dos bandos y la batalla sale igual, con el enemigo quieto.
func _prueba_editor() -> void:
	print("Editor de naves")
	var catalogo := AjustesEditor.catalogo()
	for id in FlotaJugador.FACCIONES:
		var f: FaccionDef = FlotaJugador.FACCIONES[id]
		_comprobar(catalogo.get(f.nombre) == f.disenos, "el catálogo sale de los datos: las naves de %s son las de su facción %s" % [f.nombre, catalogo.keys()])
	var p: Node = load("res://escenas/editor.tscn").instantiate()
	var pantalla := _pantalla_de_prueba()
	pantalla.add_child(p)
	await process_frame
	var mal: Array = AjustesEditor.naves.filter(func(n): return not p.puede_ponerse(n.diseno, n.posicion, n))
	_comprobar(AjustesEditor.naves.size() == 6 and mal.is_empty() and not p.empezar.disabled, "abre con una nave de cada clase por bando, todas en sitio libre %s" % [mal.map(func(n): return n.posicion)])
	p.vaciar(1)
	_comprobar(AjustesEditor.de_bando(1).is_empty() and AjustesEditor.de_bando(0).size() == 3 and p.empezar.disabled, "sin enemigas no se puede empezar")
	var sitio := Vector3(-760, 0, 160)
	_comprobar(p.poner(FlotaJugador.ASCUA, 1, sitio, 1.0) and not p.poner(FlotaJugador.ASCUA, 1, sitio, 1.0), "se pone un Ascua enemiga, y otra encima no cabe")
	_comprobar(not p.poner(FlotaJugador.ASCUA, 1, Vector3(99999, 0, 0), 1.0), "ni fuera del mapa")
	_comprobar(p.poner(FlotaJugador.MARTILLO, 1, sitio + Vector3(0, 0, -120), 2.0) and not p.empezar.disabled, "con otra más ya se puede empezar")
	# Con el ratón: poner arrastrando, mover y quitar.
	var agua := func(lugar: Vector3) -> Vector2: return p._camara.unproject_position(lugar + Vector3(0, p.PLANO, 0))
	var libre := sitio + Vector3(-250, 0, 0)
	p.elegir_pincel(FlotaJugador.ASCUA, 0)
	p._pulsar_izquierdo(agua.call(libre))
	p._arrastrar(agua.call(libre + Vector3(0, 0, 150)))
	p._soltar_izquierdo()
	var nueva: AjustesEditor.NaveColocada = AjustesEditor.naves[-1]
	_comprobar(nueva.bando == 0 and nueva.posicion.distance_to(libre) < 2.0 and absf(angle_difference(nueva.rumbo, PI)) < 0.05, "clic y arrastre pone la nave mirando hacia el cursor (%s, rumbo %.2f)" % [nueva.posicion, nueva.rumbo])
	p.elegir_pincel(null, 0)
	p._pulsar_izquierdo(agua.call(libre))
	p._arrastrar(agua.call(libre + Vector3(0, 0, 100)))
	p._soltar_izquierdo()
	_comprobar(nueva.posicion.distance_to(libre + Vector3(0, 0, 100)) < 2.0, "sin nave elegida, el arrastre la mueve (%s)" % nueva.posicion)
	p._der_pantalla = agua.call(nueva.posicion)
	p._soltar_derecho(p._der_pantalla)
	_comprobar(not nueva in AjustesEditor.naves and AjustesEditor.naves.size() == 5, "y el clic derecho la quita")
	# De la lista al mapa, con eventos de verdad: el botón pulsado se queda con el ratón.
	var boton: Button = p._ui.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with(FlotaJugador.ASCUA.casco.nombre))[0]
	var en_boton := boton.get_global_rect().get_center()
	_arrastrar_en(pantalla, en_boton, agua.call(libre))
	var sacada: AjustesEditor.NaveColocada = AjustesEditor.naves[-1]
	_comprobar(AjustesEditor.naves.size() == 6 and sacada.bando == 0 and sacada.diseno == FlotaJugador.ASCUA and sacada.posicion.distance_to(libre) < 2.0 and p._elegida == sacada and p._pincel == null, "arrastrar de la lista al mapa pone la nave donde se suelta y la deja seleccionada (%d naves, %s)" % [AjustesEditor.naves.size(), sacada.posicion])
	p.quitar(sacada)
	_arrastrar_en(pantalla, en_boton, p.empezar.get_global_rect().get_center())
	_comprobar(AjustesEditor.naves.size() == 5 and p._pincel == null, "soltarla sobre un panel no pone nada (%d naves)" % AjustesEditor.naves.size())
	_arrastrar_en(pantalla, en_boton, en_boton + Vector2(20, 0))
	_comprobar(AjustesEditor.naves.size() == 5 and p._pincel == FlotaJugador.ASCUA, "y un clic en el botón, aunque tiemble 20 px, la elige para colocar (%d naves, elegida %s)" % [AjustesEditor.naves.size(), p._pincel])
	pantalla.queue_free()
	await process_frame

	AjustesEditor.dificultad = 0
	var e: Node = load("res://escenas/batalla_editor.tscn").instantiate()
	root.add_child(e)
	await process_frame
	e.set_process(false)
	var en_su_sitio := func(naves: Array, bando: int) -> bool:
		var colocadas := AjustesEditor.de_bando(bando)
		return naves.size() == colocadas.size() and range(naves.size()).all(func(i: int) -> bool:
			return ArmamentoNave.de(naves[i]).diseno.casco == colocadas[i].diseno.casco and MotorNave.distancia_plana(naves[i].global_position, colocadas[i].posicion) < 1.0 and is_equal_approx(naves[i].rotation.y, colocadas[i].rumbo))
	var propias := func() -> Array: return e.motores.map(func(m): return m.nave)
	var rivales := func() -> Array: return e.objetivos().map(func(a): return a.nave)
	_comprobar(en_su_sitio.call(propias.call(), 0) and en_su_sitio.call(rivales.call(), 1) and e._nivel == 0, "la batalla empieza con cada nave donde se puso y la dificultad elegida")
	# Una tuya a tiro dispara: el enemigo ni se mueve ni responde.
	var arm := ArmamentoNave.de(e.motores[1].nave)
	arm.nave.global_position = e.arca.nave.global_position + Vector3(-300, 0, 0)
	arm.objetivo = e.objetivos()[1].nave
	arm.fuego_libre = true
	await _avanzar(8.0)
	var respuestas: int = e.objetivos().reduce(func(t, a): return t + a.disparos_hechos, 0)
	_comprobar(arm.disparos_hechos > 0 and respuestas == 0 and en_su_sitio.call(rivales.call(), 1), "atacado, el enemigo se queda quieto y no dispara (%d disparos tuyos, %d suyos)" % [arm.disparos_hechos, respuestas])
	e.arca.recibir_dano(10000.0)
	e._revisar_final()
	_comprobar(not e.terminada, "hundir la primera no termina la batalla")
	e.objetivos()[1].recibir_dano(10000.0)
	e._revisar_final()
	_comprobar(e.terminada and _textos(e.hud._final).contains("Victoria"), "hundirlas todas es victoria")
	e.repetir_batalla()
	await process_frame
	_comprobar(e.enemigos().size() == 2 and en_su_sitio.call(propias.call(), 0) and en_su_sitio.call(rivales.call(), 1), "y repetir las devuelve todas a su sitio")
	e.queue_free()
	await process_frame


## Las naves de Hadal en los dos bandos: se colocan, la batalla arranca y las tuyas pelean.
func _prueba_editor_hadal() -> void:
	print("Editor con naves de Hadal")
	var hadal: Array = AjustesEditor.catalogo().get("Hadal", [])
	var nombres := hadal.map(func(d): return d.casco.nombre)
	_comprobar(nombres == ["Tenebrario", "Sepulcro", "Vigilia"], "el catálogo las trae, de la más grande a la más chica %s" % [nombres])
	AjustesEditor.naves.clear()
	var p: Node = load("res://escenas/editor.tscn").instantiate()
	var pantalla := _pantalla_de_prueba()
	pantalla.add_child(p)
	await process_frame
	for bando in 2:
		var botones: Array = p._ui.find_children("*", "Button", true, false).filter(func(b): return b.text in nombres)
		_comprobar(botones.size() == 6 - 3 * bando, "botones de Hadal sin usar: %d" % botones.size())
		for i in hadal.size():
			_comprobar(p.poner(hadal[i], bando, AjustesEditor.sitio_inicial(bando, i), AjustesEditor.rumbo_inicial(bando)), "%s se coloca en el bando %d" % [nombres[i], bando])
	pantalla.queue_free()
	await process_frame

	AjustesEditor.dificultad = 0
	var e: Node = load("res://escenas/batalla_editor.tscn").instantiate()
	root.add_child(e)
	await process_frame
	e.set_process(false)
	var propias: Array = e.motores.map(func(m): return ArmamentoNave.de(m.nave))
	var cascos := hadal.map(func(d): return d.casco)
	_comprobar(propias.map(func(a): return a.diseno.casco) == cascos and e.objetivos().map(func(a): return a.diseno.casco) == cascos, "la batalla arranca con las tres en cada bando")
	for i in propias.size():
		propias[i].nave.global_position = e.objetivos()[i].nave.global_position + Vector3(-300, 0, 0)
		propias[i].objetivo = e.objetivos()[i].nave
		propias[i].fuego_libre = true
	await _avanzar(8.0)
	for i in propias.size():
		_comprobar(propias[i].disparos_hechos > 0 and e.objetivos()[i].disparos_hechos == 0, "%s tuya dispara y la enemiga no responde (%d y %d)" % [nombres[i], propias[i].disparos_hechos, e.objetivos()[i].disparos_hechos])
	e.queue_free()
	await process_frame


func _prueba_fondo_abisal() -> void:
	print("Fondo abisal con formaciones")
	var mapa := MapaAbismo.new()
	mapa.tamano = Vector2(3000, 3000)
	mapa.resolucion = 20.0
	mapa.paredes = MapaAbismo.Paredes.NORTE_Y_SUR
	mapa.despliegues = PackedVector2Array([Vector2(-1100, 0), Vector2(1100, 0)])
	var meseta := FormacionMeseta.new()
	meseta.radio = 300.0
	meseta.altura = 200.0
	meseta.alargamiento = 1.0
	meseta.irregularidad = 0.0
	mapa.add_child(meseta)
	root.add_child(mapa)
	_comprobar(mapa.modo == MapaAbismo.Modo.FONDO_ABISAL, "un mapa nuevo es un trozo de fondo abisal")
	_comprobar(not mapa.es_navegable(Vector3.ZERO) and mapa.altura_en(Vector3.ZERO) > 150.0, "la meseta levanta roca alta en su centro (%.0f m)" % mapa.altura_en(Vector3.ZERO))
	_comprobar(mapa.es_navegable(Vector3(600, 0, 0)), "y el fondo de alrededor sigue abierto")
	_comprobar(not mapa.es_navegable(Vector3(0, 0, -1480)) and not mapa.es_navegable(Vector3(0, 0, 1480)), "las paredes de la trinchera cierran el norte y el sur")
	_comprobar(mapa.avisos.is_empty(), "un mapa con despliegues libres y conectados no da avisos %s" % [mapa.avisos])

	mapa.despliegues = PackedVector2Array([Vector2(0, 0), Vector2(1100, 0)])
	mapa.regenerar()
	_comprobar(mapa.avisos.size() == 1, "avisa si un despliegue cae dentro de la roca")

	# Una cresta continua de norte a sur corta el mapa; con pasos, se puede cruzar.
	meseta.free()
	mapa.despliegues = PackedVector2Array([Vector2(-1100, 0), Vector2(1100, 0)])
	var cresta := FormacionCresta.new()
	var c := Curve3D.new()
	c.add_point(Vector3(0, 0, -1500))
	c.add_point(Vector3(0, 0, 1500))
	cresta.curve = c
	cresta.ancho = 200.0
	cresta.pasos = 0.0
	mapa.add_child(cresta)
	mapa.regenerar()
	_comprobar(mapa.avisos.size() == 1 and "llegar" in mapa.avisos[0], "una muralla sin pasos deja a los bandos sin camino")
	cresta.pasos = 0.9
	mapa.regenerar()
	_comprobar(mapa.avisos.is_empty(), "con pasos se puede cruzar la cresta")
	cresta.free()

	mapa.mesetas = 4
	mapa.grupos_agujas = 3
	mapa.crestas = 1
	mapa.esbozar()
	var formaciones := 0
	for h in mapa.get_children():
		if h.is_in_group(&"esbozo"):
			formaciones += 1
	_comprobar(formaciones >= 5, "«Esbozar mapa» propone formaciones (%d)" % formaciones)
	_comprobar(mapa.avisos.is_empty() and mapa.relieve.fraccion_navegable() < 0.97, "y el esbozo es jugable y no está vacío (%d %% navegable)" % int(mapa.relieve.fraccion_navegable() * 100))
	mapa.free()


func _prueba_modelo_martillo() -> void:
	print("Modelo del Martillo")
	var casco: CascoDef = load("res://datos/cascos/forja/martillo.tres")
	var a := casco.anclajes
	_comprobar(_contar(a, Tipos.TipoAnclaje.TORRETA) == 2, "2 torretas dobles")
	var tubos := a.filter(func(x): return x.tipo == Tipos.TipoAnclaje.TUBO_PROA)
	_comprobar(tubos.size() == 4 and tubos.filter(func(x): return x.posicion.x > 0.0).size() == 2, "4 tubos de torpedos, dos por lado")
	_comprobar(_contar(a, Tipos.TipoAnclaje.PURGA) == 2, "una chimenea de purga por torreta")
	_comprobar(_contar(a, Tipos.TipoAnclaje.ANTIPROX) == 4, "4 antiproximidad (2 por lado)")
	var t1 := casco.buscar_anclaje("anc_torreta_01")
	var t2 := casco.buscar_anclaje("anc_torreta_02")
	_comprobar(t1 != null and t2 != null and t1.posicion.z < 0.0 and t2.posicion.z > 0.0, "una torreta a proa y otra a popa")
	var errores := (load("res://datos/cascos/forja/diseno_martillo.tres") as DisenoNave).validar()
	_comprobar(errores.is_empty(), "el diseño por defecto es válido %s" % [errores])
	var nave := casco.modelo.instantiate()
	var largo := 0.0
	for n in CascoDef._todos_los_nodos(nave):
		if n is MeshInstance3D:
			largo = maxf(largo, (n as MeshInstance3D).get_aabb().size.z)
	_comprobar(largo > 55.0 and largo < 70.0, "mide unos 60 m (%.0f)" % largo)
	nave.free()


func _casco_largo(casco: CascoDef) -> float:
	return {"Ascua": 15.0, "Martillo": 60.0, "Crisol": 180.0}.get(casco.nombre, 1.0)


## Las antiproximidad que no siguen el orden de su número: primero estribor, luego babor, de proa a popa.
func _antiprox_desordenadas(anclajes: Array[Anclaje]) -> PackedStringArray:
	var ap := anclajes.filter(func(x): return x.tipo == Tipos.TipoAnclaje.ANTIPROX)
	ap.sort_custom(func(x, y): return x.id < y.id)
	var mal := PackedStringArray()
	for i in ap.size():
		var de_estribor := i < ap.size() / 2
		var sigue: bool = i % (ap.size() / 2) == 0 or ap[i].posicion.z > ap[i - 1].posicion.z
		if (ap[i].posicion.x > 0.0) != de_estribor or not sigue:
			mal.append(ap[i].id)
	return mal


## Por qué están mal repartidas las antiproximidad ("" si están bien): cada una con
## su pareja en el otro costado, y las de un costado sin amontonarse: van juntas en el
## dibujo de la Forja, pero ocupan al menos una décima parte de la nave.
func _antiprox_mal_repartidas(anclajes: Array[Anclaje], largo: float) -> String:
	var ap := anclajes.filter(func(x): return x.tipo == Tipos.TipoAnclaje.ANTIPROX)
	var z := []
	for x in ap:
		var espejo := Vector3(-x.posicion.x, x.posicion.y, x.posicion.z)
		if not ap.any(func(y): return y.posicion.distance_to(espejo) < largo * 0.01):
			return "%s no tiene pareja en el otro costado" % x.id
		z.append(x.posicion.z)
	var tramo: float = z.max() - z.min()
	return "" if tramo >= largo * 0.1 else "solo ocupan %.0f m de %.0f" % [tramo, largo]


func _prueba_zonas_forja() -> void:
	print("Zonas de impacto de la Forja")
	for nombre in ["ascua", "martillo", "crisol"]:
		var casco: CascoDef = load("res://datos/cascos/forja/%s.tres" % nombre)
		var nave := casco.modelo.instantiate()
		var zonas := CascoDef.leer_zonas_de_escena(nave)
		var faltan := Tipos.ZONAS.filter(func(z): return not zonas.has(z))
		_comprobar(faltan.is_empty(), "%s: tiene las 6 zonas (faltan %s)" % [nombre, faltan])
		var areas := 0
		for n in CascoDef._todos_los_nodos(nave):
			if n is Area3D and (n as Area3D).collision_layer == Tipos.CAPA_ZONAS:
				areas += 1
		_comprobar(areas >= Tipos.ZONAS.size(), "%s: cada caja de zona es un Area3D en su capa (%d)" % [nombre, areas])
		nave.free()
		var a := casco.anclajes
		var ap_mal := a.filter(func(x): return x.tipo == Tipos.TipoAnclaje.ANTIPROX and not x.zona in ["babor", "estribor"])
		_comprobar(ap_mal.is_empty(), "%s: las antiproximidad están en babor/estribor" % nombre)
		var bab := a.filter(func(x): return x.tipo == Tipos.TipoAnclaje.ANTIPROX and x.zona == "babor").size()
		var est := a.filter(func(x): return x.tipo == Tipos.TipoAnclaje.ANTIPROX and x.zona == "estribor").size()
		_comprobar(bab == est, "%s: mismas antiproximidad a cada lado (%d/%d)" % [nombre, bab, est])
		# De la punta de la proa a la de la popa, cada tramo del costado lo cubre alguna de su lado.
		var alcance: float = (load("res://datos/armas/forja/antiproximidad.tres") as ArmaDef).alcance_max
		var largo := _casco_largo(casco)
		var peor := 99
		for lado in [["babor", -1.0], ["estribor", 1.0]]:
			for k in 21:
				# Un torpedo que va a ese tramo, a dos tercios del alcance: aún da tiempo a derribarlo.
				var punto := Vector3(lado[1] * alcance * 2.0 / 3.0, 0.0, lerpf(-0.5, 0.5, k / 20.0) * largo)
				var cubren := 0
				for x in a:
					var hacia: Vector3 = punto - x.posicion
					var giro := absf(Vector2(lado[1], 0.0).angle_to(Vector2(hacia.x, hacia.z)))
					if x.tipo == Tipos.TipoAnclaje.ANTIPROX and x.zona == lado[0] and hacia.length() <= alcance and giro <= deg_to_rad(x.arco_grados * 0.5):
						cubren += 1
				peor = mini(peor, cubren)
		_comprobar(peor >= 2, "%s: ningún tramo del costado queda sin al menos 2 antiproximidad (%d)" % [nombre, peor])
		# Estribor y luego babor, de proa a popa: las flotas guardadas recuerdan cada módulo por su número.
		var orden_mal := _antiprox_desordenadas(a)
		_comprobar(orden_mal.is_empty(), "%s: las antiproximidad se numeran por estribor y luego por babor, de proa a popa %s" % [nombre, orden_mal])
		var junta := _antiprox_mal_repartidas(a, largo)
		_comprobar(junta == "", "%s: las antiproximidad van repartidas y en espejo %s" % [nombre, junta])
		# La misma prueba tiene que fallar con todas en la proa o con dos cambiadas de lado.
		var malas: Array[Anclaje] = []
		for x in a:
			var y: Anclaje = x.duplicate()
			if y.tipo == Tipos.TipoAnclaje.ANTIPROX:
				y.posicion.z = -largo * 0.4
			malas.append(y)
		var giradas: Array[Anclaje] = []
		for x in a:
			var y: Anclaje = x.duplicate()
			if y.id == "anc_antiprox_01":
				y.posicion.x *= -1.0
			giradas.append(y)
		_comprobar(_antiprox_mal_repartidas(malas, largo) != "" and _antiprox_mal_repartidas(giradas, largo) != "" and not _antiprox_desordenadas(giradas).is_empty(), "%s: y se nota si se amontonan o cambian de lado" % nombre)
		var nucleo: Array = a.filter(func(x): return x.tipo == Tipos.TipoAnclaje.NUCLEO)
		_comprobar(nucleo.size() == 1 and nucleo[0].zona == "ciudadela", "%s: el núcleo está en la ciudadela" % nombre)
		var motores := a.filter(func(x): return x.tipo == Tipos.TipoAnclaje.MOTOR and x.zona != "popa")
		_comprobar(motores.is_empty(), "%s: los motores están en la popa" % nombre)
		var proa := a.filter(func(x): return x.tipo in [Tipos.TipoAnclaje.TUBO_PROA, Tipos.TipoAnclaje.ALIENTO] and x.zona != "proa")
		_comprobar(proa.is_empty(), "%s: tubos y Aliento están en la proa" % nombre)
		var sensor := casco.buscar_anclaje("anc_sensor_01")
		_comprobar(sensor != null and sensor.zona == "torre", "%s: el sensor está en la torre" % nombre)
	var m: CascoDef = load("res://datos/cascos/forja/martillo.tres")
	_comprobar(m.buscar_anclaje("anc_torreta_01").zona == "proa" and m.buscar_anclaje("anc_torreta_02").zona == "popa", "martillo: una torreta en la zona de proa y otra en la de popa")
	var c: CascoDef = load("res://datos/cascos/forja/crisol.tres")
	_comprobar(c.buscar_anclaje("anc_torreta_01").zona == "proa" and c.buscar_anclaje("anc_torreta_02").zona == "popa", "crisol: torreta triple en la proa y doble pesada en la popa")
	var chim := c.anclajes.filter(func(x): return x.id in ["anc_purga_01", "anc_purga_02"] and x.zona == "torre")
	_comprobar(chim.size() == 2, "crisol: las chimeneas grandes están en la torre")


## El blindaje depende de la zona golpeada y solo existe desde Staff.
func _prueba_blindaje() -> void:
	print("Blindaje por zonas")
	var perfiles := ["couch_general", "comandante", "abisal"].map(func(x): return (load("res://datos/dificultad/%s.tres" % x) as PerfilDificultad).blindaje_por_zonas)
	_comprobar(perfiles == [false, true, true], "activo en Staff y Línea, no en Armchair")
	var antes := ArmamentoNave.blindaje_por_zonas
	ArmamentoNave.blindaje_por_zonas = true
	for nombre in ["ascua", "martillo", "crisol"]:
		var d := DisenoNave.new()
		d.casco = load("res://datos/cascos/forja/%s.tres" % nombre)
		var nave := d.casco.modelo.instantiate() as Node3D
		root.add_child(nave)
		nave.global_transform = Transform3D(Basis(Vector3.UP, 1.1), Vector3(300, 0, -200))
		var arm := ArmamentoNave.montar(nave, d, 0)
		var c := arm.caja
		var m := c.get_center()
		var t := nave.global_transform
		var golpes := {
			"proa": Vector3(m.x, m.y, c.position.z), "popa": Vector3(m.x, m.y, c.end.z),
			"babor": Vector3(c.position.x, m.y, m.z), "estribor": Vector3(c.end.x, m.y, m.z)}
		for z in golpes:
			var sale := arm.zona_golpeada(t * golpes[z])
			_comprobar(sale == z, "%s: un disparo por %s da en %s" % [nombre, z, sale])
		var debajo := t * Vector3(m.x, c.position.y - 10.0, m.z)
		_comprobar(arm.zona_golpeada(debajo, true) == "vientre" and arm.zona_golpeada(debajo) != "vientre", "%s: al vientre solo llegan las explosiones desde abajo" % nombre)
		var de_proa := arm.blindaje_en(t * golpes.proa)
		var de_lado := arm.blindaje_en(t * golpes.babor)
		var de_popa := arm.blindaje_en(t * golpes.popa)
		_comprobar(de_proa > de_lado and de_lado > de_popa and de_popa > 0.0, "%s: aguanta más de proa (%.2f) que de lado (%.2f) y que de popa (%.2f)" % [nombre, de_proa, de_lado, de_popa])
		_comprobar(is_equal_approx(arm.casco_max(), {"ascua": 20.0, "martillo": 400.0 / 3.0, "crisol": 400.0}[nombre]), "%s: casco %.0f" % [nombre, arm.casco_max()])
		arm._herir(nave, 10.0, 0.0, "", t * golpes.proa)
		_comprobar(is_equal_approx(arm.dano_recibido, 10.0 * (1.0 - de_proa)), "%s: el blindaje cuenta desde el primer golpe" % nombre)
		ArmamentoNave.blindaje_por_zonas = false
		_comprobar(arm.blindaje_en(t * golpes.proa) == 0.0, "%s: en Armchair no hay blindaje" % nombre)
		ArmamentoNave.blindaje_por_zonas = true
		var t0 := Time.get_ticks_usec()
		for i in 10000:
			arm.blindaje_en(t * golpes.proa)
		var us := (Time.get_ticks_usec() - t0) / 10000.0
		_comprobar(us < 200.0, "%s: buscar la zona cuesta %.1f microsegundos por impacto" % [nombre, us],
			"ArmamentoNave.zona_golpeada recorre de más; comprobar menos impactos no lo arregla")
		nave.free()
	ArmamentoNave.blindaje_por_zonas = antes


func _prueba_armas_forja() -> void:
	print("Armas de la Forja")
	var dir := "res://datos/armas/forja/"
	var mediana: ArmaDef = load(dir + "torreta_mediana.tres")
	var doble: ArmaDef = load(dir + "torreta_doble.tres")
	var triple: ArmaDef = load(dir + "torreta_triple.tres")
	_comprobar(is_equal_approx(mediana.dano_por_rafaga(), 3.0), "torreta mediana: 3 por ráfaga")
	_comprobar(is_equal_approx(doble.dano_por_rafaga(), 8.0), "torreta doble: 8 por ráfaga")
	_comprobar(is_equal_approx(triple.dano_por_rafaga(), 15.0), "torreta triple: 15 por ráfaga")
	var pesada: ArmaDef = load(dir + "torreta_doble_pesada.tres")
	_comprobar(is_equal_approx(pesada.dano_por_rafaga(), 10.0) and pesada.disparos_por_andanada() == 2, "torreta doble pesada: 10 por ráfaga en 2 disparos")
	var iguales := ["proyectil", "alcance_max", "cadencia", "dispersion_grados", "segundos_entre_disparos", "arco_grados", "luz_fogonazo", "tamano"]
	var distintos := iguales.filter(func(p: String) -> bool: return pesada.get(p) != triple.get(p))
	_comprobar(distintos.is_empty(), "cada disparo de la doble pesada es igual al de la triple %s" % [distintos])
	_comprobar(is_equal_approx(pesada.dano_a_distancia(850.0), triple.dano_a_distancia(850.0)), "y pierde lo mismo con la distancia")
	var popa: Array = FlotaJugador.CRISOL.asignaciones.filter(func(a): return a.anclaje_id == "anc_torreta_02")
	_comprobar(popa.size() == 1 and popa[0].modulo == pesada, "el Crisol la lleva en la popa")
	_comprobar(is_equal_approx(doble.segundos_por_ciclo(), 3.5), "la doble dispara cada 3,5 s")
	_comprobar([mediana.disparos_por_andanada(), doble.disparos_por_andanada(), triple.disparos_por_andanada()] == [1, 2, 3], "una andanada: un disparo por cañón (1 / 2 / 3)")
	_comprobar(doble.segundos_entre_disparos * (doble.canones - 1) < 1.0 and triple.segundos_entre_disparos * (triple.canones - 1) < 1.0, "la andanada escalonada sale en menos de un segundo")
	_comprobar([mediana.alcance_max, doble.alcance_max, triple.alcance_max] == [750.0, 800.0, 850.0], "alcances 750 / 800 / 850 m")
	_comprobar(is_equal_approx(doble.dano_a_distancia(800.0) / doble.dano_a_distancia(0.0), 0.4), "pierden un 60 % en su alcance máximo")
	var tubo: ArmaDef = load(dir + "tubo_torpedos.tres")
	_comprobar(tubo.alcance_max == 500.0 and is_equal_approx(tubo.dano_a_distancia(450.0), 80.0), "torpedo: 500 m y 80 sin caída")
	_comprobar(is_equal_approx(tubo.segundos_por_ciclo(), 20.0), "torpedo: recarga de 20 s")
	var ap: ArmaDef = load(dir + "antiproximidad.tres")
	_comprobar(ap.alcance_max == 112.5 and is_equal_approx(ap.prob_derribo_torpedo, 0.3), "antiproximidad: 112,5 m y 30 % de derribo")
	for m: String in ["antiprox_doble", "red_chispas"]:
		_comprobar((load("res://datos/modulos/forja/%s.tres" % m) as ArmaDef).alcance_max == ap.alcance_max, "%s: el mismo alcance que la de serie" % m)
	var al: AlientoDef = load(dir + "aliento_batis.tres")
	_comprobar(is_equal_approx(al.dano_explosion(0.0, 0.0), 450.0), "Aliento: 450 en el centro")
	_comprobar(al.dano_explosion(0.0, 81.0) == 0.0, "Aliento: nada fuera de 80 m")
	_comprobar(al.dano_explosion(al.alcance_max, 0.0) < 450.0 * 0.5 and al.radio_explosion_a(al.alcance_max) < 80.0, "Aliento: más débil y pequeño de lejos")
	_comprobar(al.segundos_carga == 15.0 and al.segundos_apagon == 5.0 and al.segundos_espera == 60.0, "Aliento: 15 s de carga, 5 de apagón, 60 de espera")
	for n in ["ascua", "martillo", "crisol"]:
		var d: DisenoNave = load("res://datos/cascos/forja/diseno_%s.tres" % n)
		var errores := d.validar()
		var armas := d.asignaciones.filter(func(a): return a.modulo is ArmaDef).size()
		_comprobar(errores.is_empty(), "diseño %s válido con sus armas %s" % [n, errores])
		_comprobar(armas == {"ascua": 7, "martillo": 10, "crisol": 11}[n], "diseño %s monta todas sus armas (%d)" % [n, armas])


## La puntería de la biblia (armas.md#puntería): a su alcance máximo, cada
## torreta acierta lo suyo a su blanco de referencia, visto desde todos los lados.
func _prueba_punteria() -> void:
	print("Puntería a alcance máximo")
	seed(20261223)
	for caso: Array in [
			["torreta_mediana", "ascua", 0.80], ["torreta_doble", "martillo", 0.75], ["torreta_triple", "martillo", 0.75], ["torreta_doble_pesada", "martillo", 0.75],
			["torreta_mediana_inteligente", "ascua", 0.99], ["torreta_doble_inteligente", "martillo", 0.98], ["torreta_triple_inteligente", "martillo", 0.98],
			["torreta_doble_inteligente", "ascua", 0.46]]:
		var arma: ArmaDef = load("res://datos/armas/forja/%s.tres" % caso[0])
		var arm := _montar_nave(load("res://datos/cascos/forja/diseno_%s.tres" % caso[1]), Vector3.ZERO, 1)
		var tiros := 2400
		var dentro := 0
		for i in tiros:
			arm.nave.rotation.y = TAU * i / tiros
			if _acierta(arma, arm, arma.alcance_max):
				dentro += 1
		var p := float(dentro) / tiros
		_comprobar(absf(p - caso[2]) < 0.04, "%s contra un %s a %.0f m: acierta el %.0f %% (se busca %.0f %%)" % [arma.nombre, caso[1], arma.alcance_max, p * 100.0, caso[2] * 100.0])
		arm.nave.free()
	randomize()


## Un disparo de `arma` desde `distancia` metros, como los de verdad: punto del
## casco al azar, desvío, parábola y la caja del blanco.
func _acierta(arma: ArmaDef, arm: ArmamentoNave, distancia: float) -> bool:
	var centro := arm.centro_global()
	var p := centro + Vector3(0, 0, distancia)
	var v := arm._dispersar(arma.direccion_tiro(p, arm.punto_en_casco()), arma.dispersion_grados) * arma.proyectil.velocidad
	var inv := arm.nave.global_transform.affine_inverse()
	var paso := 1.0 / 60.0
	var cerca := arm.caja.size.length()
	while p.z > centro.z - cerca:
		var b := p + v * paso + Vector3.DOWN * (0.5 * arma.gravedad() * paso * paso)
		v.y -= arma.gravedad() * paso
		if p.z < centro.z + cerca and arm.caja.intersects_segment(inv * p, inv * b) != null:
			return true
		p = b
	return false


func _prueba_parabola() -> void:
	print("Disparos en parábola")
	var doble: ArmaDef = load("res://datos/armas/forja/torreta_doble.tres")
	var tubo: ArmaDef = load("res://datos/armas/forja/tubo_torpedos.tres")
	_comprobar(doble.gravedad() > 0.0 and tubo.gravedad() == 0.0, "los pulsos caen; los torpedos van rectos")
	var boca := Vector3(0, 10, 0)
	var dir := doble.direccion_tiro(boca, Vector3(800, 10, 0))
	_comprobar(absf(rad_to_deg(asin(dir.y)) - 12.0) < 0.5, "al alcance máximo en llano sale a 12° (%.1f°)" % rad_to_deg(asin(dir.y)))
	# Simula el vuelo como DisparoArma y mira que pasa por el blanco y luego cae.
	for blanco in [Vector3(300, 0, 200), Vector3(-700, -30, 50), Vector3(0, 10, -800)]:
		var p := boca
		var v := doble.direccion_tiro(boca, blanco) * doble.proyectil.velocidad
		var g := doble.gravedad()
		var cerca := INF
		var dt := 1.0 / 60.0
		for i in 600:
			var q := p + v * dt + Vector3.DOWN * (0.5 * g * dt * dt)
			v.y -= g * dt
			cerca = minf(cerca, Geometry3D.get_closest_point_to_segment(blanco, p, q).distance_to(blanco))
			p = q
		_comprobar(cerca < 1.0 and p.y < blanco.y - 50.0, "pasa por %s (a %.2f m) y sigue cayendo" % [blanco, cerca])


## Contra un blanco que se mueve, el tiro adelantado (con su parábola) le da;
## apuntando a donde está, falla. También los torpedos, que van rectos.
func _prueba_tiro_adelantado() -> void:
	print("Tiro adelantado contra blancos en movimiento")
	var doble: ArmaDef = load("res://datos/armas/forja/torreta_doble.tres")
	var tubo: ArmaDef = load("res://datos/armas/forja/tubo_torpedos.tres")
	var boca := Vector3(0, 10, 0)
	_comprobar(doble.punto_adelantado(boca, Vector3(500, 0, 0), Vector3.ZERO) == Vector3(500, 0, 0), "un blanco quieto no se adelanta")
	for caso in [[doble, Vector3(600, 0, 100), Vector3(0, 0, 25)], [doble, Vector3(-300, -20, 400), Vector3(20, 0, 15)], [tubo, Vector3(400, 10, 0), Vector3(0, 0, 25)]]:
		var arma: ArmaDef = caso[0]
		var inicio: Vector3 = caso[1]
		var vel: Vector3 = caso[2]
		var fallo_sin := _distancia_al_blanco(arma, boca, inicio, inicio, vel)
		var fallo_con := _distancia_al_blanco(arma, boca, arma.punto_adelantado(boca, inicio, vel), inicio, vel)
		_comprobar(fallo_con < 2.0 and fallo_sin > 20.0, "%s a %s: adelantado pasa a %.1f m; sin adelantar, a %.1f m" % [arma.nombre, vel, fallo_con, fallo_sin])


## Lo más cerca que pasa un disparo de `arma` apuntado a `mira` de un blanco
## que sale de `inicio` a `vel`. Vuela como DisparoArma.
func _distancia_al_blanco(arma: ArmaDef, boca: Vector3, mira: Vector3, inicio: Vector3, vel: Vector3) -> float:
	var p := boca
	var v := arma.direccion_tiro(boca, mira) * arma.proyectil.velocidad
	var g := arma.gravedad()
	var dt := 1.0 / 120.0
	var cerca := INF
	for i in 2400:
		var q := p + v * dt + Vector3.DOWN * (0.5 * g * dt * dt)
		v.y -= g * dt
		var blanco := inicio + vel * (i + 1) * dt
		cerca = minf(cerca, q.distance_to(blanco))
		p = q
	return cerca


## La distancia de tiro cuenta desde la boca aunque el disparo se coloque
## después de añadirlo al árbol (como hace ArmamentoNave).
func _prueba_origen_disparo() -> void:
	print("Distancia de tiro desde la boca")
	var d := DisparoArma.new()
	d.arma = load("res://datos/armas/forja/torreta_doble.tres")
	d.direccion = Vector3.RIGHT
	d.solo_visual = true
	root.add_child(d)
	var boca := Vector3(500, 20, -300)
	d.global_position = boca
	await physics_frame
	await physics_frame
	var dist: float = d._distancia() if is_instance_valid(d) else INF
	_comprobar(dist < 20.0, "tras dos fotogramas, a %.1f m de la boca (no del centro del mapa)" % dist)
	if is_instance_valid(d):
		d._terminar()
	# Cada disparo sale de la punta de su cañón, no de la base de la torreta.
	for ruta: String in ["forja/diseno_ascua", "forja/diseno_martillo", "forja/diseno_crisol", "hadal/diseno_vigilia", "hadal/diseno_sepulcro", "hadal/diseno_tenebrario"]:
		var arm := _montar_nave(load("res://datos/cascos/%s.tres" % ruta), Vector3.ZERO, 0)
		for t in arm.torretas:
			var malla := (t.pieza as MeshInstance3D).mesh
			var lejos := 0.0
			for c in t.arma.canones:
				var cerca := INF
				for s in malla.get_surface_count():
					for v: Vector3 in malla.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
						cerca = minf(cerca, v.distance_to(ArmamentoNave.boca_local(t.pieza, c, t.arma.canones)))
				lejos = maxf(lejos, cerca)
			_comprobar(lejos < malla.get_aabb().size.x * 0.12, "%s %s: los %d cañones tiran desde su punta (a %.2f m)" % [ruta, t.id, t.arma.canones, lejos])
		arm.nave.free()


## Las torretas no disparan si una nave propia corta el arco ideal.
func _prueba_aliados_en_trayectoria() -> void:
	print("Aliados en la trayectoria")
	var d: DisenoNave = load("res://datos/cascos/forja/diseno_martillo.tres")
	var doble: ArmaDef = load("res://datos/armas/forja/torreta_doble.tres")
	var naves: Array[Node3D] = []
	for i in 2:
		var n: Node3D = d.casco.modelo.instantiate()
		root.add_child(n)
		naves.append(n)
	var tirador := ArmamentoNave.montar(naves[0], d, 0)
	var otra := ArmamentoNave.montar(naves[1], d, 0)
	var boca := Vector3(0, 10, 0)
	# Cerca: a 600 m el arco ya pasa por encima de un aliado a 120 m.
	var blanco := Vector3(0, 0, -250)
	var casos := [
		[Vector3(0, 0, -120), 0, true, "un aliado cerca, en la línea de tiro, la tapa"],
		[Vector3(250, 0, -120), 0, false, "un aliado apartado no la tapa"],
		[Vector3(0, 0, -120), 1, false, "un enemigo en medio no frena el disparo"],
		[Vector3(0, 0, -700), 0, false, "más allá de 3/4 del alcance ya no se revisa"],
	]
	var ok := []
	for c in casos:
		naves[1].global_position = c[0]
		otra.bando = c[1]
		await physics_frame
		var hay := tirador.aliado_en_trayectoria(doble, boca, Vector3(0, 0, -800) if c[0].z < -650 else blanco) != null
		_comprobar(hay == c[2], c[3])
	ArmamentoNave.fuego_amigo = false
	naves[1].global_position = Vector3(0, 0, -120)
	otra.bando = 0
	await physics_frame
	_comprobar(tirador.aliado_en_trayectoria(doble, boca, blanco) != null, "sin fuego amigo (fácil) se comprueba igual")
	ArmamentoNave.fuego_amigo = true
	for n in naves:
		n.queue_free()


## El rayo del Aliento: pega al llegar, se para en lo primero que toca, pierde
## fuerza con la distancia y, si no topa con nada, se deshace sin estallar.
func _prueba_aliento() -> void:
	print("Aliento de Batis")
	# Aquí se mide el daño: los blancos tienen que aguantarlo.
	ArmamentoNave.naves_hundibles = false
	RocaBatalla.mapa = null
	var d: DisenoNave = load("res://datos/cascos/forja/diseno_crisol.tres")
	# En su propia escena: con ella se van también las ráfagas de partículas.
	var escena := Node3D.new()
	root.add_child(escena)
	var naves: Array[Node3D] = []
	var arms: Array[ArmamentoNave] = []
	for i in 3:
		var n: Node3D = d.casco.modelo.instantiate()
		escena.add_child(n)
		naves.append(n)
		arms.append(ArmamentoNave.montar(n, d, mini(i, 1)))
	var def: AlientoDef = arms[0]._aliento.arma
	_comprobar(def.alcance_max >= 850.0 * 2.5, "llega mucho más lejos que la torreta triple (%.0f m)" % def.alcance_max)
	var dano := []
	for lejos in [500.0, 1500.0]:
		naves[1].global_position = Vector3(0, 0, -lejos)
		naves[2].global_position = Vector3(0, 0, -lejos - 400.0)
		var r := await _disparo_aliento(arms, def)
		_comprobar(r.choco and absf(r.distancia - lejos) < 250.0, "a %.0f m se para en la primera nave (%.0f m)" % [lejos, r.distancia])
		_comprobar(r.segundos <= r.distancia / def.proyectil.velocidad + 0.05, "y el daño entra al llegar (%.2f s)" % r.segundos)
		_comprobar(r.dano[0] > 0.0 and r.dano[1] == 0.0, "a la de detrás no le llega")
		dano.append(r.dano[0])
	_comprobar(dano[1] < dano[0], "de lejos hace menos daño (%.0f y %.0f)" % dano)
	ArmamentoNave.fuego_amigo = false
	arms[1].bando = 0
	var aliada := await _disparo_aliento(arms, def)
	_comprobar(aliada.dano[0] == 0.0 and aliada.dano[1] > 0.0, "sin fuego amigo pasa de largo a la aliada")
	ArmamentoNave.fuego_amigo = true
	arms[1].bando = 1
	naves[1].global_position = Vector3(3000, 0, 0)
	naves[2].global_position = Vector3(0, 0, -def.alcance_max - 400.0)
	var vacio := await _disparo_aliento(arms, def)
	_comprobar(not vacio.choco and vacio.dano == [0.0, 0.0], "si no topa con nada no estalla ni daña")
	_comprobar(RayoAliento.grosor_a(0.0, 100.0) == 1.0 and RayoAliento.grosor_a(100.0, 100.0) == 0.0, "se estrecha hasta quedar en nada")
	ArmamentoNave.naves_hundibles = true
	escena.queue_free()
	await process_frame


## La Apagavelas: atraviesa las naves, las deja sin energía sin dañarlas y para
## torpedos; una nave a oscuras ni dispara ni gobierna, y luego vuelve.
func _prueba_apagavelas() -> void:
	print("Apagavelas de Hadal")
	RocaBatalla.mapa = null
	var o := Vector3(-30000, 0, 0)
	var arca := _montar_nave(load("res://datos/cascos/hadal/diseno_tenebrario.tres"), o, 0)
	var crisol := _montar_nave(load("res://datos/cascos/forja/diseno_crisol.tres"), o + Vector3(0, 0, -500), 1)
	var lejana := _montar_nave(load("res://datos/cascos/forja/diseno_martillo.tres"), o + Vector3(0, 0, -1500), 1)
	var apartada := _montar_nave(load("res://datos/cascos/forja/diseno_martillo.tres"), o + Vector3(400, 0, -500), 1)
	var aliada := _montar_nave(load("res://datos/cascos/hadal/diseno_sepulcro.tres"), o + Vector3(0, 0, -900), 0)
	var todas: Array[ArmamentoNave] = [arca, crisol, lejana, apartada, aliada]
	for a in todas:
		a.set_physics_process(false)
		MotorNave.de(a.nave).set_physics_process(false)
	var def: ApagavelasDef = arca._aliento.arma
	_comprobar(def.radio_a(def.alcance_max) > def.radio_a(0.0), "el pulso se ensancha (de %.0f a %.0f m)" % [def.radio_a(0.0), def.radio_a(def.alcance_max)])
	# El Crisol estaba cargando su Aliento.
	crisol.cargar_aliento(o)
	var tor := Torpedo.new()
	tor.arma = load("res://datos/armas/forja/tubo_torpedos.tres")
	tor.bando = 1
	root.add_child(tor)
	tor.set_physics_process(false)
	tor.global_position = arca._aliento.anc.global_position + Vector3(0, 0, -200)
	ArmamentoNave.fuego_amigo = false
	await _pulso_apagavelas(arca, def)
	_comprobar(crisol.sin_energia() and lejana.sin_energia(), "atraviesa la primera nave y apaga también la de detrás")
	_comprobar(lejana.segundos_sin_energia() < crisol.segundos_sin_energia(), "de lejos el apagón dura menos (%.1f y %.1f s)" % [crisol.segundos_sin_energia(), lejana.segundos_sin_energia()])
	_comprobar(not apartada.sin_energia(), "la que está a un lado no se apaga")
	_comprobar(not aliada.sin_energia(), "sin fuego amigo pasa de largo a la aliada")
	_comprobar(todas.all(func(a): return a.dano_recibido == 0.0), "no hace daño")
	_comprobar(crisol.estado_aliento == ArmamentoNave.EstadoAliento.LISTO and not crisol.cargar_aliento(o), "el Crisol pierde la carga del Aliento y a oscuras no empieza otra")
	_comprobar(not is_instance_valid(tor) or tor.is_queued_for_deletion(), "el torpedo se pierde")
	_comprobar(lejana.lanzar_torpedos() == 0 and not PingSonar.puede(lejana.nave), "a oscuras ni torpedos ni ping")
	apartada.tubos[0].espera = 9.0
	apartada.apagar(1.0)
	apartada._lanzar_torpedo(apartada.tubos[0])
	_comprobar(apartada.tubos[0].espera == 0.0, "el apagón corta la salva y el torpedo sigue en su tubo")
	var m := MotorNave.de(lejana.nave)
	m.velocidad = m.velocidad_max
	m.ir_a(lejana.nave.global_position + Vector3(500, 0, 0))
	var rumbo := lejana.nave.rotation.y
	m.paso(0.5)
	_comprobar(m.velocidad < m.velocidad_max and is_equal_approx(lejana.nave.rotation.y, rumbo), "a oscuras no empuja ni gira (%.1f m/s)" % m.velocidad)
	for i in 60:
		lejana._physics_process(0.1)
	_comprobar(not lejana.sin_energia(), "la energía vuelve")
	m.paso(0.5)
	_comprobar(not is_equal_approx(lejana.nave.rotation.y, rumbo), "y vuelve a gobernar")
	ArmamentoNave.fuego_amigo = true
	await _pulso_apagavelas(arca, def)
	_comprobar(aliada.sin_energia(), "con fuego amigo también apaga a la aliada")
	for a in todas:
		a.nave.free()


## Lanza el pulso y lo lleva a mano hasta que acaba.
func _pulso_apagavelas(arca: ArmamentoNave, def: ApagavelasDef) -> void:
	for i in 2:
		await physics_frame
	arca._disparar_aliento(def)
	_comprobar(arca.estado_aliento == ArmamentoNave.EstadoAliento.ESPERA and not arca.sin_energia(), "quien dispara no se queda a oscuras")
	var pulso: PulsoApagavelas = null
	for h in arca.nave.get_parent().get_children():
		if h is PulsoApagavelas and not h.is_queued_for_deletion():
			pulso = h
	pulso.set_process(false)
	var t := 0.0
	while pulso.fase != PulsoApagavelas.Fase.FIN and t < 10.0:
		pulso._process(0.02)
		t += 0.02
	_comprobar(pulso.fase == PulsoApagavelas.Fase.FIN and is_equal_approx(pulso.frente, def.alcance_max), "el pulso llega a su alcance y se deshace (%.0f m)" % pulso.frente)
	pulso.queue_free()


## Dispara y lleva el rayo a mano hasta que acaba.
func _disparo_aliento(arms: Array[ArmamentoNave], def: AlientoDef) -> Dictionary:
	for i in 2:
		await physics_frame
	for a in arms:
		a.dano_recibido = 0.0
	arms[0]._disparar_aliento(def)
	var rayo: RayoAliento = null
	for h in arms[0].nave.get_parent().get_children():
		if h is RayoAliento and not h.is_queued_for_deletion():
			rayo = h
	rayo.set_process(false)
	var t := 0.0
	var resto := 0.0
	while rayo.fase == RayoAliento.Fase.AVANZA and t < 5.0:
		rayo._process(0.02)
		t += 0.02
	var res := {"choco": rayo.ha_chocado, "distancia": rayo.frente, "segundos": t, "dano": [arms[1].dano_recibido, arms[2].dano_recibido]}
	while rayo.fase != RayoAliento.Fase.FIN and resto < 5.0:
		rayo._process(0.02)
		resto += 0.02
	_comprobar(rayo.fase == RayoAliento.Fase.FIN, "el rayo acaba y se apaga")
	rayo.queue_free()
	return res


func _prueba_arcos_tiro() -> void:
	print("Arcos de tiro")
	var d: DisenoNave = load("res://datos/cascos/forja/diseno_martillo.tres")
	var n: Node3D = d.casco.modelo.instantiate()
	root.add_child(n)
	n.rotation.y = 0.7
	var arm := ArmamentoNave.montar(n, d, 0)
	ArcosTiro.mostrar(arm, false)
	_comprobar(n.get_node_or_null("ArcosTiro") == null, "ocultos no se construyen")
	ArcosTiro.mostrar(arm, true)
	var a := n.get_node_or_null("ArcosTiro") as ArcosTiro
	var malla := a.get_node_or_null("Relleno") as MeshInstance3D if a else null
	var lineas := a.get_node_or_null("Lineas") as MeshInstance3D if a else null
	_comprobar(malla != null and lineas != null, "el Martillo enseña sus arcos (relleno y contorno)")
	ArcosTiro.mostrar(arm, true, false)
	_comprobar(malla != null and lineas != null and a.visible and malla.visible and not lineas.visible, "con varias elegidas, solo el relleno")
	ArcosTiro.mostrar(arm, true)
	_comprobar(lineas != null and lineas.visible, "con una, también el contorno")
	if malla:
		# Las torretas (800 m) mandan: el dibujo llega a su alcance y no más.
		var caja := malla.mesh.get_aabb()
		var largo := maxf(caja.size.x, caja.size.z)
		_comprobar(largo > 800.0 and largo < 1700.0, "los arcos llegan al alcance de las torretas (%.0f m)" % largo)
		_comprobar(absf(caja.size.y) < 20.0, "los arcos van planos")
	ArcosTiro.mostrar(arm, false)
	_comprobar(not ArcosTiro.esta_visible(arm), "se ocultan")
	# Sin torretas no hay nada que enseñar: los torpedos no salen.
	arm.torretas.clear()
	a.free()
	ArcosTiro.mostrar(arm, true)
	a = n.get_node_or_null("ArcosTiro") as ArcosTiro
	_comprobar(not arm.tubos.is_empty() and a != null and a.get_child_count() == 0, "los torpedos no salen en los arcos")
	n.queue_free()
	d = load("res://datos/cascos/forja/diseno_crisol.tres")
	n = d.casco.modelo.instantiate()
	root.add_child(n)
	arm = ArmamentoNave.montar(n, d, 0)
	ArcosTiro.mostrar(arm, true)
	lineas = n.get_node_or_null("ArcosTiro/Lineas") as MeshInstance3D
	_comprobar(lineas != null, "el Crisol enseña su contorno")
	if lineas:
		# Proa y popa cubren todo alrededor: ninguna línea pasa cerca de la nave
		# (serían los lados de un abanico o la flecha del Aliento).
		var cerca := INF
		var lejos := 0.0
		for p: Vector3 in lineas.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			cerca = minf(cerca, Vector2(p.x, p.z).length())
			lejos = maxf(lejos, Vector2(p.x, p.z).length())
		_comprobar(cerca > 700.0 and lejos < 1000.0, "un solo contorno, sin rectas ni flecha del Aliento (%.0f a %.0f m; se esperan 700 a 1000)" % [cerca, lejos])
	n.queue_free()
	# El Ascua, con una torreta de 300°, deja un hueco a popa: el contorno entra
	# hasta la nave por los dos lados.
	d = load("res://datos/cascos/forja/diseno_ascua.tres")
	n = d.casco.modelo.instantiate()
	root.add_child(n)
	arm = ArmamentoNave.montar(n, d, 0)
	ArcosTiro.mostrar(arm, true)
	lineas = n.get_node_or_null("ArcosTiro/Lineas") as MeshInstance3D
	_comprobar(lineas != null, "el Ascua enseña su contorno")
	if lineas:
		var puntos: PackedVector3Array = lineas.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var al_centro := 0
		var a_popa := 0
		for i in range(0, puntos.size(), 2):
			var p := Vector2(puntos[i].x, puntos[i].z)
			var q := Vector2(puntos[i + 1].x, puntos[i + 1].z)
			if (p.length() < 1.0) != (q.length() < 1.0):
				al_centro += 1
			if p.y > 700.0:
				a_popa += 1
		_comprobar(al_centro == 2 and a_popa == 0, "con el hueco de popa abierto (%d lados y %d puntos a popa; se esperan 2 y 0)" % [al_centro, a_popa])
	n.queue_free()


## Parada y disparando, la nave con torretas a proa y a popa se pone en ángulo.
func _prueba_angulo_de_tiro() -> void:
	print("Ángulo de tiro")
	var o := Vector3(-20000, 30, 0)
	var nueva := func(nombre: String, pos: Vector3, bando: int) -> MotorNave:
		var d: DisenoNave = load("res://datos/cascos/forja/diseno_%s.tres" % nombre)
		var n: Node3D = d.casco.modelo.instantiate()
		root.add_child(n)
		n.global_position = pos
		ArmamentoNave.montar(n, d, bando).set_physics_process(false)
		var m := MotorNave.montar(n, d.casco)
		m.set_physics_process(false)
		return m
	var blanco: MotorNave = nueva.call("ascua", o + Vector3(0, 0, -500), 1)
	var girar := func(m: MotorNave, segundos: float) -> void:
		for k in int(segundos * 60.0):
			m.paso(1.0 / 60.0)
	var grados := func(m: MotorNave) -> float: return rad_to_deg(wrapf(m.nave.rotation.y, -PI, PI))
	var todas := func(arm: ArmamentoNave) -> bool:
		return arm.torretas.all(func(t): return arm._en_arco(t.anc, blanco.nave.global_position, t.arco))
	for nombre in ["martillo", "crisol"]:
		var m: MotorNave = nueva.call(nombre, o, 0)
		var arm := ArmamentoNave.de(m.nave)
		m.ir_a(o, 0.0)
		arm.objetivo = blanco.nave
		girar.call(m, 6.0)
		_comprobar(absf(grados.call(m)) < 1.0 and not todas.call(arm), "%s: sin permiso de fuego sigue de proa, con la torreta de popa tapada" % nombre)
		arm.fuego_libre = true
		girar.call(m, 10.0)
		var g: float = grados.call(m)
		_comprobar(todas.call(arm) and absf(g) < 50.0, "%s: al disparar se pone en ángulo y tiran todas (%.0f°)" % [nombre, g])
		_comprobar(m.falta() < MotorNave.LLEGADA, "%s: sin moverse de su sitio" % nombre)
		# El blanco cruza un poco la proa: no cambia de costado.
		blanco.nave.global_position = o + Vector3(signf(g) * 40.0, 0, -500)
		girar.call(m, 10.0)
		_comprobar(signf(grados.call(m)) == signf(g) and todas.call(arm), "%s: no cambia de costado por un cruce pequeño" % nombre)
		blanco.nave.global_position = o + Vector3(0, 0, -500)
		m.ir_a(o, PI * 0.5)
		girar.call(m, 15.0)
		_comprobar(absf(grados.call(m) - 90.0) < 1.0, "%s: si el rumbo pedido ya deja tirar a todas, lo respeta" % nombre)
		m.ir_a(o, 0.0)
		arm.fuego_libre = false
		girar.call(m, 15.0)
		_comprobar(absf(grados.call(m)) < 1.0, "%s: al dejar de disparar vuelve al rumbo pedido" % nombre)
		if nombre == "martillo":
			arm.fuego_libre = true
			arm.proa_para_torpedos = true
			girar.call(m, 5.0)
			_comprobar(absf(arm.angulo_a_objetivo()) < 4.0, "para soltar torpedos se pone de proa")
		m.nave.queue_free()
		await process_frame
	var a: MotorNave = nueva.call("ascua", o, 0)
	var arm_a := ArmamentoNave.de(a.nave)
	a.ir_a(o, 0.0)
	arm_a.objetivo = blanco.nave
	arm_a.fuego_libre = true
	girar.call(a, 5.0)
	_comprobar(not arm_a.se_angula and absf(grados.call(a)) < 1.0, "el Ascua, con una sola torreta, sigue de proa")
	a.nave.queue_free()
	blanco.nave.queue_free()
	await process_frame


func _prueba_formaciones() -> void:
	print("Formaciones")
	for t in FormacionFlota.NOMBRES:
		for n in [1, 5, 20]:
			var p := FormacionFlota.puestos(t, n, 160.0)
			var juntas := false
			for i in p.size():
				for j in range(i + 1, p.size()):
					if p[i].distance_to(p[j]) < 50.0:
						juntas = true
			_comprobar(p.size() == n and p[0] == Vector3.ZERO and not juntas, "%s con %d naves: %d puestos, el 1 en el centro, ninguno encima de otro" % [FormacionFlota.NOMBRES[t], n, p.size()])
	var x := FormacionFlota.puestos(FormacionFlota.Tipo.ESCOLTA, 5, 100.0)
	_comprobar(x[1].x > 0 and x[1].z < 0 and x[2].x < 0 and x[2].z < 0 and x[3].z > 0 and x[4].x < 0 and x[4].z > 0, "Escolta: 2 y 3 delante, 4 y 5 detrás, como en el dibujo")
	var c := FormacionFlota.puestos(FormacionFlota.Tipo.CUNA, 5, 100.0)
	_comprobar(c[1].z > 0 and c[3].z > c[1].z and c[1].x == -c[2].x, "Cuña: el 1 en la punta y las filas abren hacia atrás")
	var col := FormacionFlota.puestos(FormacionFlota.Tipo.COLUMNA, 3, 100.0, PackedVector2Array([Vector2(40, 180), Vector2(18, 60), Vector2(5, 15)]))
	_comprobar(absf(col[1].z) > 90.0 + 30.0 and col[2].z > 90.0 + 7.5, "Columna: deja sitio al largo del Crisol")
	# A la separación mínima, ninguna pareja se estorba y alguna está justo en el límite.
	var medidas := PackedVector2Array([MEDIDAS_NAVES.crisol, MEDIDAS_NAVES.martillo, MEDIDAS_NAVES.martillo])
	for i in 7:
		medidas.append(MEDIDAS_NAVES.ascua)
	for t in FormacionFlota.NOMBRES:
		var s := FormacionFlota.separacion_minima(t, medidas)
		var p := FormacionFlota.puestos(t, medidas.size(), s, medidas)
		var sobra := INF
		for i in p.size():
			for j in i:
				sobra = minf(sobra, FormacionFlota.hueco(p[i] - p[j], medidas[i], medidas[j]) - FormacionFlota.hueco_minimo(medidas[i], medidas[j]))
		_comprobar(absf(sobra - FormacionFlota.HOLGURA_PUESTOS) < 0.5, "%s con un Crisol: a la separación mínima (%.0f m) sobran %.1f m entre las más juntas" % [FormacionFlota.NOMBRES[t], s, sobra])


## Una nave sin modelo, con el casco de la Forja y sus medidas de verdad, parada.
func _nave_de_medidas(nombre: String, pos: Vector3) -> MotorNave:
	var n := Node3D.new()
	root.add_child(n)
	n.global_position = pos
	n.rotation.y = -PI * 0.5
	var m := MotorNave.montar(n, load("res://datos/cascos/forja/%s.tres" % nombre))
	m.ancho = MEDIDAS_NAVES[nombre].x
	m.largo = MEDIDAS_NAVES[nombre].y
	m.radio = m.largo * 0.5
	m.ir_a(pos, n.rotation.y)
	m.set_physics_process(false)
	return m


## El Crisol con naves chicas: la formación se arma a su alrededor y en marcha son
## ellas las que se apartan.
func _prueba_crisol_con_chicas() -> void:
	print("El Crisol y sus naves chicas")
	var azar := RandomNumberGenerator.new()
	for semilla in [2, 4, 6]:
		azar.seed = semilla
		var lista: Array[MotorNave] = []
		for nombre in ["crisol", "martillo", "martillo", "martillo", "ascua", "ascua", "ascua", "ascua", "ascua", "ascua"]:
			lista.append(_nave_de_medidas(nombre, Vector3(azar.randf_range(-250, 250), 0, azar.randf_range(-300, 300))))
		var crisol := lista[0]
		var sitio := crisol.nave.global_position
		var g := GrupoFlota.new()
		root.add_child(g)
		g.set_physics_process(false)
		# Con la separación que deja un arrastre corto.
		g.formar(lista, FormacionFlota.Tipo.ESCOLTA, 50.0)
		for t in FormacionFlota.NOMBRES:
			g.cambiar(t, 50.0)
			var s := _simular_grupo(g, 90.0, func(): return g.desorden() < 15.0 and lista.all(func(m): return absf(m.velocidad) < 0.5))
			_comprobar(s < 90.0, "%s (semilla %d): se forma antes de 90 s (%.0f s)" % [FormacionFlota.NOMBRES[t], semilla, s])
		_comprobar(MotorNave.distancia_plana(sitio, crisol.nave.global_position) < 5.0, "y el Crisol no se ha movido 5 m de su sitio (%.1f m)" % MotorNave.distancia_plana(sitio, crisol.nave.global_position))
		g.mover_a(g.centro + Vector3(-700, 0, 200))
		var tarda := _simular_grupo(g, 250.0, func(): return not g.ocupado() and g.desorden() < 15.0)
		_comprobar(tarda < 200.0, "media vuelta y 730 m en formación antes de 200 s (%.0f s)" % tarda)
		for m in lista:
			m.nave.free()
		g.free()
	# Al otro lado del Crisol (proa a +X): junto a la popa y delante de la proa, donde
	# los dos rodeos se parecen o cambian de golpe.
	for caso: Array in [["la popa", Vector3(-79.6, 0, -61.9), Vector3(-92, 0, 92)], ["la proa", Vector3(140, 0, 0.3), Vector3(-92, 0, 92)]]:
		var quieto := _nave_de_medidas("crisol", Vector3.ZERO)
		var rodea := _nave_de_medidas("martillo", caso[1])
		rodea.ir_a(caso[2], rodea.nave.rotation.y)
		var pasa := 0.0
		while pasa < 60.0 and rodea.falta() > MotorNave.LLEGADA:
			rodea.paso(1.0 / 30.0)
			pasa += 1.0 / 30.0
		_comprobar(pasa < 40.0, "desde %s, un Martillo rodea al Crisol antes de 40 s (%.0f s)" % [caso[0], pasa], "si duda entre los dos lados: MotorNave._contorno")
		quieto.nave.free()
		rodea.nave.free()
	# El Crisol solo, con naves suyas paradas en su camino.
	var solo := _nave_de_medidas("crisol", Vector3.ZERO)
	var paradas: Array[MotorNave] = []
	for i in 5:
		paradas.append(_nave_de_medidas("martillo" if i % 2 else "ascua", Vector3(250 + 90 * i, 0, (i % 3 - 1) * 25)))
	# Una sin órdenes, como las recién puestas en el editor de naves.
	paradas[2].parar()
	var sitios := paradas.map(func(m): return m.nave.global_position)
	solo.ir_a(Vector3(900, 0, 0))
	var t := 0.0
	var hueco := INF
	var desvio := 0.0
	while t < 150.0 and solo.falta() > MotorNave.LLEGADA:
		solo.paso(1.0 / 30.0)
		for m in paradas:
			m.paso(1.0 / 30.0)
			hueco = minf(hueco, solo.holgura_con(m).holgura)
		desvio = maxf(desvio, absf(solo.nave.global_position.z))
		t += 1.0 / 30.0
	_comprobar(t < 105.0 and desvio < 1.0, "el Crisol cruza entre naves suyas en menos de 105 s y sin desviarse 1 m (%.0f s, %.1f m)" % [t, desvio])
	_comprobar(hueco > 0.0, "ellas se apartan antes de que las toque (%.1f m)" % hueco)
	for k in 30 * 30:
		for m in paradas:
			m.paso(1.0 / 30.0)
	var lejos := 0.0
	for i in paradas.size():
		lejos = maxf(lejos, MotorNave.distancia_plana(sitios[i], paradas[i].nave.global_position))
		paradas[i].nave.free()
	_comprobar(lejos < 10.0, "y vuelven a su sitio cuando ha pasado, a menos de 10 m (%.1f m)" % lejos)
	solo.nave.free()


## Una nave larga con la proa contra la pared de una trinchera se despega y llega.
func _prueba_despegue() -> void:
	print("Despegarse de la roca")
	var mapa := _mapa_con_tallas()
	root.add_child(mapa)
	var pared := 0.0
	while mapa.es_navegable(Vector3(0, 0, pared - 1.0)):
		pared -= 1.0
	for grados: float in [-60.0, -30.0, 0.0, 30.0, 60.0]:
		var m := _nave_de_medidas("martillo", Vector3.ZERO)
		m.mapa = mapa
		m.nave.rotation.y = deg_to_rad(grados)
		while m._libre(m.nave.global_position + m.proa() * (m.largo * 0.5 + 1.0)):
			m.nave.global_position += m.proa()
		m.ir_a(Vector3(350, 0, 0), -PI * 0.5)
		var t := 0.0
		while t < 90.0 and m.falta() > MotorNave.LLEGADA:
			m.paso(1.0 / 30.0)
			t += 1.0 / 30.0
		_comprobar(t < 60.0, "Martillo con la proa en la pared (a %.0f m), a %.0f°: sale y recorre 350 m antes de 60 s (%.0f s)" % [-pared, grados, t])
		m.nave.free()
	mapa.free()
	# Trinchera más estrecha que el largo de la nave: para acabar mirando a +X tendría
	# que darse la vuelta, y no cabe.
	mapa = _mapa_con_tallas(60.0)
	root.add_child(mapa)
	var m := _nave_de_medidas("martillo", Vector3(-300, 0, 0))
	m.mapa = mapa
	m.nave.rotation.y = PI * 0.5 - deg_to_rad(20.0)
	m.ir_a(Vector3(350, 0, 0), -PI * 0.5)
	var t := 0.0
	var retrocede := 0.0
	var quieta := 0.0
	var peor_quieta := 0.0
	while t < 150.0 and m.falta() > MotorNave.LLEGADA:
		m.paso(1.0 / 30.0)
		if m._despegue > 0.0:
			retrocede = minf(retrocede, m.velocidad * m._sentido)
		quieta = 0.0 if absf(m.velocidad) > 0.1 else quieta + 1.0 / 30.0
		peor_quieta = maxf(peor_quieta, quieta)
		t += 1.0 / 30.0
	_comprobar(retrocede < -0.1, "donde no cabe el giro se atasca y retrocede (%.1f m/s)" % retrocede)
	_comprobar(t < 120.0 and peor_quieta < 5.0, "y con las dos puntas en la roca sale de popa sin quedarse parada (%.0f s, %.1f s quieta como mucho)" % [t, peor_quieta])
	# Una orden nueva no arrastra el despegue de la anterior.
	m._despegue = MotorNave.DESPEGUE_MAX
	m._sentido_despegue = -1.0
	var g := GrupoFlota.new()
	root.add_child(g)
	g.set_physics_process(false)
	var una: Array[MotorNave] = [m]
	g.formar(una, FormacionFlota.Tipo.ESCOLTA, 160.0)
	g.mover_a(m.nave.global_position + m.proa() * 100.0)
	m._despegue = MotorNave.DESPEGUE_MAX
	g.mover_a(m.nave.global_position - m.proa() * 100.0)
	_comprobar(m._despegue == 0.0, "una orden hacia otro lado cancela el despegue")
	g.free()
	m.nave.free()
	mapa.free()
	mapa = _mapa_con_tallas()
	root.add_child(mapa)
	# Persiguiendo a quien se mueve, la orden se repite: no puede volver a empezar cada vez.
	m = _nave_de_medidas("crisol", Vector3(-300, 0, 0))
	m.mapa = mapa
	m.nave.rotation.y = deg_to_rad(30.0)
	while m._libre(m.nave.global_position + m.proa() * (m.largo * 0.5 + 1.0)):
		m.nave.global_position += m.proa()
	g = GrupoFlota.new()
	root.add_child(g)
	g.set_physics_process(false)
	una = [m]
	g.formar(una, FormacionFlota.Tipo.ESCOLTA, 160.0)
	t = 0.0
	var k := 0
	while t < 100.0 and m.nave.global_position.x < -100.0:
		if k % 90 == 0:
			g.mover_a(Vector3(200.0 + 2.0 * t, 0, 0), -PI * 0.5)
		g.paso(1.0 / 30.0)
		m.paso(1.0 / 30.0)
		k += 1
		t += 1.0 / 30.0
	_comprobar(t < 60.0, "con una orden cada 3 s tras un blanco que se mueve, el Crisol se suelta de la roca y avanza 200 m antes de 60 s (%.0f s)" % t)
	g.free()
	m.nave.free()
	# El rodeo corto de una grande no vale si la roca lo corta más adelante.
	for grados: float in [-90.0, 90.0]:
		var grande := _nave_de_medidas("crisol", Vector3(0, 0, -45))
		m = _nave_de_medidas("martillo", Vector3(-145, 0, -50))
		m.nave.rotation.y = deg_to_rad(grados)
		grande.mapa = mapa
		m.mapa = mapa
		m.ir_a(Vector3(260, 0, -60))
		t = 0.0
		while t < 60.0 and m.falta() > MotorNave.LLEGADA:
			m.paso(1.0 / 30.0)
			t += 1.0 / 30.0
		_comprobar(t < 45.0, "Martillo a %.0f°: rodea al Crisol pegado a la roca por el lado que tiene paso (%.0f s)" % [grados, t])
		grande.nave.free()
		m.nave.free()
	mapa.free()
	_prueba_recodo_de_grupo()
	_prueba_recodo_con_lider()
	_prueba_punta_en_la_roca()
	_prueba_giro_sin_rozarse()
	_prueba_marcha_sin_rozarse()
	_prueba_media_vuelta_repetida()
	_prueba_formacion_sin_lider()
	_prueba_formacion_rehecha()
	_prueba_rezagada_orden_nueva()


## En un recodo cerrado la formación gira con la más grande, sin pararse a que las de
## fuera den la vuelta, y llega formada.
func _prueba_recodo_con_lider() -> void:
	for caso: Array in [["crisol", 120.0, 155.0], ["martillo", 90.0, 70.0]]:
		var g := _grupo_formado([caso[0], "martillo", "ascua", "ascua", "ascua"], FormacionFlota.Tipo.LINEA, Vector3.ZERO, 160.0, 0.0)
		var recodo := g.centro + Vector3(0, 0, -500)
		g.mover_a(recodo + MotorNave.dir_de(deg_to_rad(caso[1])) * 700.0)
		g._ruta_centro = PackedVector3Array([g.centro, recodo, g.destino])
		g._sentidos = PackedFloat32Array([1, 1, 1])
		g._sentido = 1.0
		g.rumbo = 0.0
		var minima := INF
		var lejos := 0.0
		var t := 0.0
		while t < 250.0 and (g.ocupado() or g.desorden() > 20.0):
			_simular_grupo(g, 1.0 / 30.0, func(): return false)
			t += 1.0 / 30.0
			if g._tramo_centro == 2 and MotorNave.distancia_plana(g.centro, g.destino) > 250.0:
				minima = minf(minima, g.velocidad / g._vel_max)
				lejos = maxf(lejos, MotorNave.distancia_plana(g.centro, g.motores[0].nave.global_position))
		_comprobar(minima > 0.25 and is_finite(minima), "%s, recodo de %.0f°: la formación no se para (mínimo, %.0f %% de su marcha)" % [caso[0], caso[1], minima * 100.0], "GrupoFlota.paso")
		_comprobar(lejos < 100.0, "y la líder va con el centro (a %.0f m como mucho)" % lejos)
		_comprobar(t < caso[2], "y llegan formadas antes de %.0f s (%.0f s)" % [caso[2], t])
		_borrar_grupo(g)


## Al girar la formación en el sitio, ningún casco roza a otro ni las naves dudan entre
## ir de proa y de popa.
func _prueba_giro_sin_rozarse() -> void:
	for flota: Array in [FLOTA_CON_CRISOL, FLOTA_LIGERA]:
		for tipo: FormacionFlota.Tipo in FormacionFlota.NOMBRES:
			for grados: float in [90.0, 180.0]:
				var g := _grupo_formado(flota, tipo, Vector3.ZERO, 160.0, 0.0)
				g.mover_a(g.centro, deg_to_rad(grados))
				var r := _medir_roces(g, 90.0)
				_comprobar(r.holgura >= MotorNave.MARGEN_NAVES and r.t < 45.0 and r.inversiones <= flota.size(),
						"%s, %s, giro de %.0f° en el sitio: sin rozarse ni dudar (%.1f m, %.0f s, %.1f inversiones por nave)" % [flota[0], FormacionFlota.NOMBRES[tipo], grados, r.holgura, r.t, r.inversiones / float(flota.size())], "GrupoFlota._encarar")
				_borrar_grupo(g)


## Tampoco al dar la vuelta mientras la formación se mueve.
func _prueba_marcha_sin_rozarse() -> void:
	var t := FormacionFlota.Tipo
	for caso: Array in [
			[FLOTA_CON_CRISOL, t.LINEA, true], [FLOTA_CON_CRISOL, t.CUNA, true], [FLOTA_LIGERA, t.COLUMNA, true],
			[FLOTA_LIGERA, t.CUNA, true], [FLOTA_CON_CRISOL, t.DESPLIEGUE, false], [FLOTA_CON_CRISOL, t.ESCOLTA, false]]:
		var g := _grupo_formado(caso[0], caso[1], Vector3.ZERO, 160.0, 0.0)
		if caso[2]:
			g.mover_a(g.centro + Vector3(0, 0, 900), PI)
		else:
			g.mover_a(g.centro + Vector3(900, 0, 0))
		var r := _medir_roces(g, 200.0)
		_comprobar(r.holgura >= MotorNave.MARGEN_NAVES and r.t < 125.0 and r.inversiones <= g.motores.size() * 2,
				"%s, %s, 900 m %s: sin rozarse ni dudar (%.1f m, %.0f s, %.1f inversiones por nave)" % [caso[0][0], FormacionFlota.NOMBRES[caso[1]], "atrás y media vuelta" if caso[2] else "de lado", r.holgura, r.t, r.inversiones / float(g.motores.size())], "MotorNave._rodear y _apartarse")
		_borrar_grupo(g)


## Repetir la orden de media vuelta no hace saltar los puestos lo que la primera dejó.
func _prueba_media_vuelta_repetida() -> void:
	for flota: Array in [FLOTA_CON_CRISOL, FLOTA_LIGERA]:
		var g := _grupo_formado(flota, FormacionFlota.Tipo.LINEA, Vector3.ZERO, 160.0, 0.0)
		g.mover_a(g.centro, PI)
		var holgura := INF
		var salto := 0.0
		for k in 5:
			holgura = minf(holgura, _medir_roces(g, 1.5).holgura)
			var antes := g.rumbo
			g.mover_a(g.centro, PI)
			salto = maxf(salto, absf(wrapf(g.rumbo - antes, -PI, PI)))
		holgura = minf(holgura, _medir_roces(g, 90.0).holgura)
		_comprobar(rad_to_deg(salto) < 5.0 and holgura >= MotorNave.MARGEN_NAVES,
				"%s, media vuelta pedida seis veces: los puestos no saltan (%.0f°) ni se rozan (%.1f m)" % [flota[0], rad_to_deg(salto), holgura], "GrupoFlota._encarar")
		_borrar_grupo(g)


## En una media vuelta los puestos se reparten otra vez, a la más cercana y sin mirar la
## talla; con un cambio de rumbo menor, no. Y una nave que ya está donde va, no duda.
func _prueba_formacion_rehecha() -> void:
	for flota: Array in [FLOTA_CON_CRISOL, FLOTA_LIGERA]:
		var g := _grupo_formado(flota, FormacionFlota.Tipo.LINEA, Vector3.ZERO, 160.0, 0.0)
		var sitios := g.motores.map(func(m): return m.nave.global_position)
		var naves := g.motores.duplicate()
		g.mover_a(g.centro, PI)
		_medir_roces(g, 60.0)
		var lejos := 0.0
		for i in naves.size():
			lejos = maxf(lejos, MotorNave.distancia_plana(sitios[i], naves[i].nave.global_position))
		_comprobar(lejos < 20.0 and g.motores[0] == naves[0], "%s, Línea: en una media vuelta cada nave gira en su sitio (se mueve %.0f m)" % [flota[0], lejos], "GrupoFlota._rehacer_formacion")
		_borrar_grupo(g)
	var g := _grupo_formado(FLOTA_LIGERA, FormacionFlota.Tipo.ESCOLTA, Vector3.ZERO, 160.0, 0.0)
	var martillo := g.motores[1]
	g.mover_a(g.centro, PI * 0.5)
	_comprobar(g.motores[1] == martillo, "en un cuarto de vuelta los puestos siguen por tamaño")
	_medir_roces(g, 60.0)
	g.mover_a(g.centro, -PI * 0.5)
	_comprobar(g.motores[1] != martillo and g.motores[0].tamano == martillo.tamano, "en media vuelta un Ascua toma el puesto de un Martillo; la líder sigue en el centro")
	g.cambiar(FormacionFlota.Tipo.CUNA, 160.0)
	_comprobar(g.motores[1] == martillo, "y al elegir formación vuelven a repartirse por tamaño")
	var suelta := g.motores[2]
	g.quitar(suelta)
	suelta.nave.free()
	var huecos := g._locales.duplicate()
	g.mover_a(g.centro, PI * 0.5)
	_comprobar(g._locales == huecos, "si falta una nave, la media vuelta no cierra su hueco")
	_borrar_grupo(g)
	# Una nave que ya está casi en su sitio de llegada mientras la formación viene.
	g = _grupo_formado(FLOTA_CON_CRISOL, FormacionFlota.Tipo.CUNA, Vector3.ZERO, 160.0, 0.0)
	g.mover_a(Vector3(0, 0, -400), 0.0)
	var m := g.motores[1]
	m.nave.global_position = g.puestos_finales()[1] + Vector3(-3, 0, -8)
	m.nave.rotation.y = deg_to_rad(100.0)
	var antes := m._sentido
	var cambios := 0
	for paso in 30 * 30:
		_simular_grupo(g, 1.0 / 30.0, func(): return false)
		if m._sentido != antes:
			cambios += 1
			antes = m._sentido
	_comprobar(cambios <= 2, "la que ya está junto a su sitio de llegada no duda (%d cambios de sentido)" % cambios, "GrupoFlota._hacia_el_final")
	_borrar_grupo(g)


## Una rezagada tras la roca, con la formación ya parada, atiende enseguida una orden nueva.
func _prueba_rezagada_orden_nueva() -> void:
	var mapa := MapaAbismo.new()
	mapa.tamano = Vector2(3000, 3000)
	mapa.resolucion = 20.0
	mapa.despliegues = PackedVector2Array()
	var meseta := FormacionMeseta.new()
	meseta.radio = 300.0
	meseta.altura = 200.0
	meseta.alargamiento = 1.0
	meseta.irregularidad = 0.0
	mapa.add_child(meseta)
	root.add_child(mapa)
	var g := _grupo_formado(FLOTA_LIGERA, FormacionFlota.Tipo.ESCOLTA, Vector3(-800, 0, 0), 160.0, 0.0)
	for m in g.motores:
		m.mapa = mapa
	var ultima: MotorNave = g.motores[-1]
	ultima.nave.global_position = Vector3(700, 0, 0)
	for paso in 90:
		_simular_grupo(g, 1.0 / 30.0, func(): return false)
	var iba := MotorNave.distancia_plana(ultima._destino, g.puestos_mundo()[-1])
	_comprobar(g._rezagadas.has(ultima) and not g.moviendo and iba < 30.0, "con la formación parada, la que está tras la roca va por su ruta al puesto")
	g.mover_a(Vector3(-800, 0, 600), 0.0)
	for paso in 6:
		_simular_grupo(g, 1.0 / 30.0, func(): return false)
	var i := g.motores.find(ultima)
	var hasta_el_nuevo := MotorNave.distancia_plana(ultima._destino, g.puestos_mundo()[i])
	_comprobar(g._rezagadas.has(ultima) and hasta_el_nuevo < 30.0 and MotorNave.distancia_plana(g._rezagadas[ultima][1], g._ultimos[i]) < 30.0, "y con una orden nueva cambia de ruta enseguida (a %.0f m del puesto)" % hasta_el_nuevo)
	# Con la formación andando el puesto apenas se ha movido: que lo siga.
	for paso in 30 * 10:
		_simular_grupo(g, 1.0 / 30.0, func(): return false)
	if g._rezagadas.has(ultima):
		_comprobar(MotorNave.distancia_plana(ultima._destino, g._ultimos[g.motores.find(ultima)]) < 80.0, "y 10 s después va al puesto nuevo, no al viejo")
	_borrar_grupo(g)
	mapa.free()


## Sin la líder no queda nadie en el centro: la formación gira al paso de las de fuera.
func _prueba_formacion_sin_lider() -> void:
	for hundida in [false, true]:
		var g := _grupo_formado(FLOTA_CON_CRISOL, FormacionFlota.Tipo.LINEA, Vector3.ZERO, 160.0, 0.0)
		var lider := g.motores[0]
		if hundida:
			lider.nave.free()
			g.paso(1.0 / 30.0)
		else:
			g.quitar(lider)
		g.mover_a(g.centro + Vector3(0, 0, -300))
		g._ruta_centro = PackedVector3Array([g.centro, Vector3(0, 0, -300), Vector3(600, 0, -300)])
		g.destino = Vector3(600, 0, -300)
		g._sentidos = PackedFloat32Array([1, 1, 1])
		var giro := 0.0
		for paso in 30 * 40:
			_simular_grupo(g, 1.0 / 30.0, func(): return false)
			giro = maxf(giro, absf(g._giro_actual))
		_comprobar(g.motores.size() == 5 and giro > 0.0 and giro <= g._giro_max * 1.001,
				"si la líder %s, la formación gira al paso de las de fuera (%.0f°/s)" % ["se hunde" if hundida else "sale del grupo", rad_to_deg(giro)], "GrupoFlota._limites")
		if not hundida:
			lider.nave.free()
		_borrar_grupo(g)


## Mueve el grupo hasta que llega y se forma, o `tope` segundos: {t, holgura (la menor
## entre dos cascos), inversiones (de avance a retroceso o al revés, a más de 1 m/s)}.
func _medir_roces(g: GrupoFlota, tope: float) -> Dictionary:
	var r := {"t": 0.0, "holgura": INF, "inversiones": 0}
	var iban := g.motores.map(func(_m): return 0.0)
	var naves := g.motores.duplicate()
	while r.t < tope and (r.t < 1.0 or g.ocupado() or g.desorden() > 15.0 or absf(wrapf(g.rumbo - g.rumbo_final, -PI, PI)) > 0.01):
		_simular_grupo(g, 1.0 / 30.0, func(): return false)
		r.t += 1.0 / 30.0
		for i in naves.size():
			var v: float = naves[i].velocidad
			if absf(v) > 1.0:
				if v * iban[i] < 0.0:
					r.inversiones += 1
				iban[i] = v
			for j in i:
				r.holgura = minf(r.holgura, naves[i].holgura_con(naves[j]).holgura)
	return r


## Junto a la roca: ni da por bueno un giro en el que la punta la roza, ni duda entre
## las dos salidas.
func _prueba_punta_en_la_roca() -> void:
	var mapa := _mapa_con_tallas(400.0)
	root.add_child(mapa)
	var m := _nave_de_medidas("crisol", Vector3(-300, 0, 0))
	m.mapa = mapa
	var medio := Vector3(0, 0, -m.largo * 0.5)
	while m._libre(m.nave.global_position + medio):
		m.nave.global_position.z -= 0.1
	m.nave.rotation.y = deg_to_rad(45.0)
	_comprobar(not m._cabe_girar(deg_to_rad(-90.0)), "no le cabe un giro en el que la punta roza la roca a medio camino")
	m.nave.global_position.z += 1.0
	_comprobar(m._cabe_girar(deg_to_rad(-90.0)), "y un metro más atrás sí")
	m.nave.global_position.z -= 40.0
	var cambios := 0
	var antes := 0.0
	for k in 20:
		var salida := m._esquivar_roca(Vector3(0, 0, -10).rotated(Vector3.UP, deg_to_rad(12.0 if k % 2 == 0 else -12.0)))
		if signf(salida.x) * antes < 0.0:
			cambios += 1
		antes = signf(salida.x)
	_comprobar(cambios == 0, "de frente a la roca elige un lado y lo mantiene (%d cambios)" % cambios)
	m.nave.free()
	mapa.free()


## Un grupo cuya ruta cambia de proa a popa en un recodo no se pasa de él.
func _prueba_recodo_de_grupo() -> void:
	var lista: Array[MotorNave] = [_nave_de_medidas("crisol", Vector3.ZERO), _nave_de_medidas("martillo", Vector3(-160, 0, 160))]
	var g := GrupoFlota.new()
	root.add_child(g)
	g.set_physics_process(false)
	g.formar(lista, FormacionFlota.Tipo.ESCOLTA, 160.0)
	_simular_grupo(g, 60.0, func(): return g.desorden() < 5.0)
	var recodo := Vector3(400, 0, 0)
	g.mover_a(Vector3(0, 0, 100))
	g._ruta_centro = PackedVector3Array([g.centro, recodo, g.destino])
	g._sentidos = MotorNave.planear_sentidos(g._ruta_centro, g.rumbo, 1.0, g.rumbo_final)
	var cambia := g._sentidos[1] != g._sentidos[2]
	var pasado := 0.0
	var t := 0.0
	while t < 200.0 and g.moviendo:
		g.paso(1.0 / 30.0)
		for m in lista:
			m.paso(1.0 / 30.0)
		pasado = maxf(pasado, lista[0].nave.global_position.x - recodo.x)
		t += 1.0 / 30.0
	_comprobar(cambia and t < 200.0 and pasado < 10.0, "en el recodo el Crisol cambia de sentido y sale de popa sin pasarse 10 m (%.1f m, %.0f s)" % [pasado, t])
	for m in lista:
		m.nave.free()
	g.free()


## Al recibir una orden, las naves toman su puesto mientras van a su sitio final: ninguna
## se aleja de él para formarse antes.
func _prueba_puesto_de_camino() -> void:
	print("Tomar el puesto de camino")
	var flota := ["crisol", "martillo", "martillo", "ascua", "ascua", "ascua"]
	var azar := RandomNumberGenerator.new()
	# Formación, si sale ya formada, avance y rumbo final (NAN = el de la marcha).
	for caso: Array in [
			["formada en Cuña, 900 m de lado", FormacionFlota.Tipo.CUNA, true, Vector3(0, 0, 900), NAN],
			["formada en Línea, 900 m de lado mirando como estaba", FormacionFlota.Tipo.LINEA, true, Vector3(0, 0, 900), -PI * 0.5],
			["dispersa a Cuña, 900 m al frente", FormacionFlota.Tipo.CUNA, false, Vector3(900, 0, 0), NAN],
			["dispersa a Escolta, 900 m atrás", FormacionFlota.Tipo.ESCOLTA, false, Vector3(-900, 0, 0), NAN]]:
		azar.seed = 7
		var lista: Array[MotorNave] = []
		for nombre in flota:
			lista.append(_nave_de_medidas(nombre, Vector3(azar.randf_range(-300, 300), 0, azar.randf_range(-300, 300))))
		var g := GrupoFlota.new()
		root.add_child(g)
		g.set_physics_process(false)
		g.formar(lista, caso[1], 160.0)
		if caso[2]:
			var puestos := g.puestos_mundo()
			for i in g.motores.size():
				g.motores[i].nave.global_position = puestos[i]
		g.mover_a(g.centro + caso[3], caso[4])
		var finales := g.puestos_finales().duplicate()
		var falta := func(i: int) -> float: return MotorNave.distancia_plana(g.motores[i].nave.global_position, finales[i])
		var antes := range(finales.size()).map(falta)
		var alejado := finales.map(func(_p): return 0.0)
		var t := 0.0
		while t < 250.0 and (t < 1.0 or g.ocupado() or g.desorden() > 15.0):
			_simular_grupo(g, 1.0 / 30.0, func(): return false)
			for i in finales.size():
				var ahora: float = falta.call(i)
				alejado[i] += maxf(ahora - antes[i], 0.0)
				antes[i] = ahora
			t += 1.0 / 30.0
		_comprobar(t < 125.0, "%s: llegan formadas antes de 125 s (%.0f s)" % [caso[0], t])
		_comprobar(alejado.max() < 60.0, "%s: ninguna se aleja 60 m de su sitio final (%.0f m)" % [caso[0], alejado.max()], "GrupoFlota._hacia_el_final")
		for m in lista:
			m.nave.free()
		g.free()


const FLOTA_CON_CRISOL := ["crisol", "martillo", "martillo", "ascua", "ascua", "ascua"]
const FLOTA_LIGERA := ["martillo", "martillo", "ascua", "ascua", "ascua"]


## Un grupo ya formado en su sitio, mirando a +X o a `rumbo`.
func _grupo_formado(flota: Array, tipo: FormacionFlota.Tipo, en := Vector3.ZERO, separacion := 160.0, rumbo := -PI * 0.5) -> GrupoFlota:
	var lista: Array[MotorNave] = []
	for nombre in flota:
		lista.append(_nave_de_medidas(nombre, en))
		lista[-1].nave.rotation.y = rumbo
	var g := GrupoFlota.new()
	root.add_child(g)
	g.set_physics_process(false)
	g.formar(lista, tipo, separacion)
	var puestos := g.puestos_mundo()
	for i in puestos.size():
		g.motores[i].nave.global_position = puestos[i]
	return g


func _borrar_grupo(g: GrupoFlota) -> void:
	for m in g.motores:
		m.nave.free()
	g.free()


## Girar en el sitio, órdenes repetidas a mitad de camino (así persigue la IA) y una
## ruta con recodo entre paredes.
func _prueba_ordenes_seguidas_y_recodo() -> void:
	print("Órdenes seguidas y recodos en formación")
	var flota := ["crisol", "martillo", "martillo", "ascua", "ascua", "ascua"]
	for grados: float in [90.0, 180.0]:
		var g := _grupo_formado(flota, FormacionFlota.Tipo.CUNA)
		var sitio := g.motores[0].nave.global_position
		var rumbo := wrapf(g.rumbo + deg_to_rad(grados), -PI, PI)
		g.mover_a(g.centro, rumbo)
		var mirando := func(m: MotorNave) -> bool: return absf(wrapf(m.nave.rotation.y - rumbo, -PI, PI)) < 0.05
		var t := _simular_grupo(g, 90.0, func(): return g.desorden() < 15.0 and g.motores.all(mirando))
		_comprobar(t < 38.0, "girar %.0f° en el sitio: formadas y mirando allí antes de 38 s (%.0f s)" % [grados, t], "los puestos giran poco a poco y las naves los persiguen: GrupoFlota._encarar")
		var movido := MotorNave.distancia_plana(sitio, g.motores[0].nave.global_position)
		_comprobar(movido < 5.0, "y el Crisol no se mueve de su sitio (%.1f m)" % movido)
		_borrar_grupo(g)
	# Un blanco que cruza por delante, con una orden nueva cada 3 s.
	var g := _grupo_formado(flota, FormacionFlota.Tipo.CUNA)
	var inversiones := 0
	for k in 30 * 60:
		if k % 90 == 0:
			var blanco := Vector3(900, 0, -400 + k * 0.5)
			g.mover_a(blanco, MotorNave.rumbo_de(blanco - g.centro))
		var antes := g.motores.map(func(m): return m.velocidad)
		_simular_grupo(g, 1.0 / 30.0, func(): return false)
		for i in g.motores.size():
			inversiones += int(antes[i] * g.motores[i].velocidad < 0.0)
	_comprobar(inversiones == 0, "persiguiendo con una orden cada 3 s, ninguna cambia entre proa y popa (%d veces)" % inversiones)
	# 60 s a 8,5 m/s son unos 500 m.
	_comprobar(g.centro.x > 400.0, "y el grupo no pierde el paso (avanza %.0f m en 60 s)" % g.centro.x)
	var llega := _simular_grupo(g, 120.0, func(): return not g.ocupado() and g.desorden() < 15.0)
	_comprobar(llega < 120.0, "al acabar las órdenes llega en formación (%.0f s)" % llega)
	_borrar_grupo(g)
	# Dos trincheras en ángulo recto, con roca entre la salida y la llegada.
	var mapa := MapaAbismo.new()
	mapa.modo = MapaAbismo.Modo.ROCA_MACIZA
	mapa.despliegues = PackedVector2Array()
	mapa.tamano = Vector2(1600, 1600)
	mapa.resolucion = 10.0
	for puntas: Array in [[Vector3(-700, 0, 0), Vector3(300, 0, 0)], [Vector3(300, 0, 0), Vector3(300, 0, 700)]]:
		var talla := TallaTrinchera.new()
		talla.ancho = 320.0
		talla.irregularidad = 0.0
		talla.curve = Curve3D.new()
		for p: Vector3 in puntas:
			talla.curve.add_point(p)
		mapa.add_child(talla)
	root.add_child(mapa)
	g = _grupo_formado(["martillo", "ascua", "ascua", "ascua"], FormacionFlota.Tipo.ESCOLTA, Vector3(-500, 0, 0), 100.0)
	for m in g.motores:
		m.mapa = mapa
	var fuera := g.mover_a(Vector3(300, 0, 500))
	_comprobar(fuera.is_empty() and g.ruta_pendiente().size() > 2, "entre paredes hay ruta con recodo para todas")
	var en_roca := [0]
	var tarda := _simular_grupo(g, 200.0, func():
		en_roca[0] += int(g.motores.any(func(m): return not mapa.es_navegable(m.nave.global_position)))
		return not g.ocupado() and g.desorden() < 15.0)
	_comprobar(tarda < 90.0, "doblan el recodo y llegan formadas antes de 90 s (%.0f s)" % tarda, "una nave atascada en la pared: GrupoFlota._hacia_el_final")
	_comprobar(en_roca[0] == 0, "sin que ninguna entre en la roca (%d pasos)" % en_roca[0])
	_borrar_grupo(g)
	mapa.free()


## Avanza `g` y sus naves hasta que se cumpla `fin` o pasen `tope` segundos. Devuelve
## los segundos que han pasado.
func _simular_grupo(g: GrupoFlota, tope: float, fin: Callable) -> float:
	var t := 0.0
	while t < tope and (t < 1.0 or not fin.call()):
		g.paso(1.0 / 30.0)
		for m in g.motores:
			m.paso(1.0 / 30.0)
		t += 1.0 / 30.0
	return t


## Naves sin modelo con el casco de la Forja, movidas a mano a 60 pasos por segundo.
## El descarte rápido de naves lejanas no puede saltarse a ninguna que esté
## a menos del margen según la distancia exacta entre cascos.
func _prueba_descarte_de_naves() -> void:
	print("Descarte de naves lejanas al apartarse")
	var azar := RandomNumberGenerator.new()
	azar.seed = 5
	var lista: Array[MotorNave] = []
	for i in 24:
		var n := Node3D.new()
		root.add_child(n)
		n.global_position = Vector3(azar.randf_range(-250, 250), azar.randf_range(0, 20), azar.randf_range(-250, 250))
		n.rotation.y = azar.randf_range(-PI, PI)
		var m := MotorNave.montar(n, load("res://datos/cascos/forja/%s.tres" % ["ascua", "martillo", "crisol"][i % 3]))
		m.set_physics_process(false)
		lista.append(m)
	var saltadas := 0
	var cerca := 0
	var descartadas := 0
	for a in lista:
		for b in lista:
			if a == b:
				continue
			for margen in [0.0, 8.0 + a.ancho]:
				var dentro: bool = a.holgura_con(b).holgura < margen
				cerca += int(dentro)
				descartadas += int(not a._puede_estar_a(b, margen))
				saltadas += int(dentro and not a._puede_estar_a(b, margen))
	_comprobar(saltadas == 0 and cerca > 0, "ninguna nave cercana se descarta (%d cercanas)" % cerca)
	_comprobar(descartadas > 0, "las lejanas sí (%d)" % descartadas)
	for m in lista:
		m.nave.free()


func _prueba_movimiento() -> void:
	print("Movimiento de naves y grupos")
	var cascos := {}
	for nombre in ["ascua", "martillo", "crisol"]:
		cascos[nombre] = load("res://datos/cascos/forja/%s.tres" % nombre)
	var nueva := func(casco: CascoDef, pos: Vector3) -> MotorNave:
		var n := Node3D.new()
		root.add_child(n)
		n.global_position = pos
		n.rotation.y = -PI * 0.5
		var m := MotorNave.montar(n, casco)
		m.set_physics_process(false)
		return m
	# Un Ascua sola: llega, frena y gira al rumbo pedido.
	var a: MotorNave = nueva.call(cascos.ascua, Vector3.ZERO)
	a.ir_a(Vector3(400, 0, 0), 0.0)
	var t := 0.0
	var tope := 0.0
	while t < 40.0 and not (a.falta() < MotorNave.LLEGADA and absf(a.velocidad) < 0.1 and absf(wrapf(a.nave.rotation.y, -PI, PI)) < 0.02):
		a.paso(1.0 / 60.0)
		tope = maxf(tope, a.velocidad)
		t += 1.0 / 60.0
	_comprobar(t < 20.0, "un Ascua recorre 400 m y se queda mirando al norte en %.1f s" % t)
	_comprobar(tope <= 40.01 and tope > 35.0, "sin pasar de su velocidad máxima (%.1f m/s)" % tope)
	# Destino detrás: gira sin dar vueltas alrededor del punto.
	a.ir_a(a.nave.global_position + Vector3(-60, 0, 0))
	t = 0.0
	while t < 30.0 and a.falta() >= MotorNave.LLEGADA:
		a.paso(1.0 / 60.0)
		t += 1.0 / 60.0
	_comprobar(t < 12.0, "un destino a su espalda lo alcanza sin orbitar (%.1f s)" % t)
	# Marcha atrás: tan rápida como avanzar, y sin dar la vuelta.
	var rumbo_antes := a.nave.rotation.y
	var atras_fin := a.nave.global_position - a.proa() * 400.0
	a.ir_a(atras_fin)
	t = 0.0
	tope = 0.0
	while t < 40.0 and not (a.falta() < MotorNave.LLEGADA and absf(a.velocidad) < 0.5):
		a.paso(1.0 / 60.0)
		tope = minf(tope, a.velocidad)
		t += 1.0 / 60.0
	_comprobar(t < 20.0 and tope < -35.0 and tope >= -40.01, "400 m a su espalda los hace de popa y a toda máquina (%.1f s, %.1f m/s)" % [t, tope])
	_comprobar(absf(wrapf(a.nave.rotation.y - rumbo_antes, -PI, PI)) < 0.1, "y acaba mirando hacia donde miraba")
	# Con rumbo pedido al revés, dar la vuelta cuesta lo mismo: va de proa.
	a.ir_a(a.nave.global_position - a.proa() * 400.0, wrapf(a.nave.rotation.y + PI, -PI, PI))
	tope = 0.0
	t = 0.0
	while t < 40.0 and not (a.falta() < MotorNave.LLEGADA and absf(a.velocidad) < 0.1):
		a.paso(1.0 / 60.0)
		tope = maxf(tope, a.velocidad)
		t += 1.0 / 60.0
	_comprobar(t < 20.0 and tope > 35.0, "si además tiene que acabar mirando allí, da la vuelta y va de proa (%.1f m/s)" % tope)
	# Sentido de cada tramo: norte y vuelta casi por el mismo sitio, maniobrando.
	var ida_y_vuelta := PackedVector3Array([Vector3.ZERO, Vector3(0, 0, -300), Vector3(60, 0, 100)])
	var sentidos := MotorNave.planear_sentidos(ida_y_vuelta, 0.0, 1.0)
	_comprobar(sentidos[1] > 0.0 and sentidos[2] < 0.0, "en un recodo cerrado la ruta sigue de popa")
	var en_ele := PackedVector3Array([Vector3.ZERO, Vector3(0, 0, -300), Vector3(300, 0, -300)])
	sentidos = MotorNave.planear_sentidos(en_ele, 0.0, 1.0)
	_comprobar(sentidos[1] > 0.0 and sentidos[2] > 0.0, "en uno de 90° sigue de proa")
	sentidos = MotorNave.planear_sentidos(en_ele, PI, 1.0)
	_comprobar(sentidos[1] < 0.0 and sentidos[2] < 0.0, "y si la ruta sale por la espalda, la hace entera de popa")
	# En sigilo no pasa de la mitad de su velocidad máxima.
	a.marcha = GrupoFlota.SIGILO
	a.ir_a(a.nave.global_position + a.proa() * 600.0)
	tope = 0.0
	for k in 60 * 20:
		a.paso(1.0 / 60.0)
		tope = maxf(tope, a.velocidad)
	_comprobar(tope <= 20.01 and tope > 17.0, "en sigilo el Ascua no pasa de 20 m/s (%.1f m/s)" % tope)
	# Sobremarcha: +30 % sobre toda máquina, 20 s; luego se recalienta y no se
	# puede volver a pedir hasta que se enfría del todo.
	a.marcha = GrupoFlota.TODA
	_comprobar(a.poner_sobremarcha(true), "la sobremarcha se enciende con el motor frío")
	a.ir_a(a.nave.global_position + a.proa() * 2000.0)
	tope = 0.0
	t = 0.0
	while a.sobremarcha and t < 40.0:
		a.paso(1.0 / 60.0)
		tope = maxf(tope, a.velocidad)
		t += 1.0 / 60.0
	_comprobar(tope > 45.0 and tope <= 52.01, "en sobremarcha el Ascua pasa de 40 a 52 m/s (%.1f m/s)" % tope)
	_comprobar(t > 19.0 and t < 22.0 and a.recalentado, "aguanta unos 20 s y se recalienta (%.1f s)" % t)
	_comprobar(not a.poner_sobremarcha(true), "recalentado no admite otra sobremarcha")
	for k in 60 * 21:
		a.paso(1.0 / 60.0)
	_comprobar(not a.recalentado and a.poner_sobremarcha(true), "al enfriarse (20 s) se puede volver a pedir")
	a.poner_sobremarcha(false)
	a.nave.free()
	# Grupo de cinco en Escolta: marcha 900 m sin deshacer la formación.
	var lista: Array[MotorNave] = []
	var dis := [cascos.crisol, cascos.martillo, cascos.ascua, cascos.ascua, cascos.ascua]
	for i in dis.size():
		lista.append(nueva.call(dis[i], Vector3(i * 10.0, 0, i * 7.0)))
	var g := GrupoFlota.new()
	root.add_child(g)
	g.set_physics_process(false)
	g.formar(lista, FormacionFlota.Tipo.ESCOLTA, 160.0)
	_comprobar(g.motores[0].tamano > g.motores[1].tamano and g.motores[1].tamano > g.motores[4].tamano, "los puestos van del más grande al más chico")
	var puestos := g.puestos_mundo()
	for i in g.motores.size():
		g.motores[i].nave.global_position = puestos[i]
	g.mover_a(g.centro + Vector3(900, 0, 0))
	t = 0.0
	var peor := 0.0
	while t < 300.0 and (g.moviendo or g.motores.any(func(m): return absf(m.velocidad) > 0.5)):
		g.paso(1.0 / 60.0)
		for m in g.motores:
			m.paso(1.0 / 60.0)
		if g.velocidad > 1.0:
			peor = maxf(peor, g.desorden())
		t += 1.0 / 60.0
	# La más lenta (Crisol, 10 m/s) marca el paso: 900 m a 8,5 m/s son unos 106 s.
	_comprobar(t > 95.0 and t < 160.0, "la Escolta recorre 900 m a la velocidad del Crisol (%.0f s)" % t)
	_comprobar(peor < 60.0, "y no se deshace en la marcha (peor desorden %.0f m)" % peor)
	_comprobar(g.desorden() < 15.0, "al llegar cada una está en su puesto (%.0f m)" % g.desorden())
	# La marcha del grupo llega a cada nave y a la formación.
	g.poner_marcha(GrupoFlota.SIGILO)
	_comprobar(g.motores.all(func(m): return m.marcha == GrupoFlota.SIGILO) and absf(g._vel_max - 10.0 * GrupoFlota.MARCHA * 0.5) < 0.01, "en sigilo la formación marcha a la mitad (%.2f m/s)" % g._vel_max)
	g.poner_marcha(GrupoFlota.TODA)
	g.poner_sobremarcha(true)
	_comprobar(g.motores.all(func(m): return m.sobremarcha) and absf(g._vel_max - 10.0 * GrupoFlota.MARCHA * MotorNave.SOBREMARCHA) < 0.01, "en sobremarcha la formación va un 30 %% más rápido (%.2f m/s)" % g._vel_max)
	# Y las naves van de verdad más rápido: el Crisol pasa de sus 10 m/s.
	g.mover_a(g.centro + Vector3(600, 0, 0))
	var crisol_tope := 0.0
	for k in 60 * 18:
		g.paso(1.0 / 60.0)
		for m in g.motores:
			m.paso(1.0 / 60.0)
		crisol_tope = maxf(crisol_tope, g.motores[0].velocidad)
	_comprobar(crisol_tope > 10.5, "en sobremarcha el Crisol pasa de 10 m/s en formación (%.1f m/s)" % crisol_tope)
	_comprobar(g.sobremarcha, "18 s de sobremarcha aún no recalientan el motor")
	g.motores[2].calor = MotorNave.CALOR_MAX
	g.motores[2].velocidad = 5.0
	g.motores[2]._calentar(0.1)
	g._vigilar_sobremarcha()
	_comprobar(not g.sobremarcha and g.motores.all(func(m): return not m.sobremarcha) and absf(g._vel_max - 10.0 * GrupoFlota.MARCHA) < 0.01, "si una se recalienta, la sobremarcha se apaga para todo el grupo")
	for m in g.motores:
		m.calor = 0.0
		m.recalentado = false
	# A su espalda: la formación entera retrocede sin girar.
	var rumbo_g := g.rumbo
	g.mover_a(g.centro + Vector3(-500, 0, 0))
	var girado := 0.0
	var de_popa := 0.0
	t = 0.0
	while t < 300.0 and (g.moviendo or g.motores.any(func(m): return absf(m.velocidad) > 0.5)):
		g.paso(1.0 / 60.0)
		for m in g.motores:
			m.paso(1.0 / 60.0)
		girado = maxf(girado, absf(wrapf(g.motores[0].nave.rotation.y - rumbo_g, -PI, PI)))
		de_popa = minf(de_popa, g.motores[0].velocidad)
		t += 1.0 / 60.0
	_comprobar(t < 90.0 and g.desorden() < 15.0 and de_popa < -8.0, "500 m atrás de popa y en formación en %.0f s (Crisol a %.1f m/s)" % [t, de_popa])
	_comprobar(girado < 0.2, "y el Crisol no da la vuelta (gira %.0f° como mucho)" % rad_to_deg(girado))
	# Media vuelta pedida con el rumbo: la formación gira y vuelve sin chocar.
	g.mover_a(g.centro + Vector3(-500, 0, 0), MotorNave.rumbo_de(Vector3.LEFT))
	t = 0.0
	var choque := INF
	while t < 300.0 and (g.moviendo or g.motores.any(func(m): return absf(m.velocidad) > 0.5)):
		g.paso(1.0 / 60.0)
		for m in g.motores:
			m.paso(1.0 / 60.0)
		for i in g.motores.size():
			for j in range(i + 1, g.motores.size()):
				choque = minf(choque, g.motores[i].holgura_con(g.motores[j]).holgura)
		t += 1.0 / 60.0
	_comprobar(t < 300.0 and g.desorden() < 15.0, "media vuelta y 500 m de vuelta en %.0f s, en formación" % t)
	_comprobar(choque > -5.0, "sin meterse una dentro de otra (holgura mínima %.0f m)" % choque)
	# Órdenes en cola: 300 m al este y después 300 m al sur, sin parar entre medias.
	var inicio := g.centro
	g.mover_a(inicio + Vector3(300, 0, 0))
	g.encolar(inicio + Vector3(300, 0, 300))
	_comprobar(g.cola.size() == 1 and absf(wrapf(g.cola[0].rumbo - MotorNave.rumbo_de(Vector3(0, 0, 1)), -PI, PI)) < 0.01, "la segunda orden espera en la cola mirando hacia su marcha")
	var trazo: PackedVector3Array = g.trazos()[0]
	_comprobar(trazo.size() >= 3 and trazo[trazo.size() - 1].distance_to(g.cola[0].puestos[0]) < 0.1, "el camino dibujado de cada nave sigue hasta su puesto de la orden en cola (%d puntos)" % trazo.size())
	t = 0.0
	while t < 300.0 and (not g.cola.is_empty() or g.ocupado() or g.motores.any(func(m): return absf(m.velocidad) > 0.5)):
		g.paso(1.0 / 60.0)
		g.atender_cola(1.0 / 60.0)
		for m in g.motores:
			m.paso(1.0 / 60.0)
		t += 1.0 / 60.0
	var fin := g.centro - (inicio + Vector3(300, 0, 300))
	fin.y = 0.0
	_comprobar(g.cola.is_empty() and fin.length() < 5.0, "hace las dos órdenes seguidas y acaba en la segunda (%.0f s, a %.0f m)" % [t, fin.length()])
	_comprobar(g.desorden() < 15.0, "y llega en formación (%.0f m)" % g.desorden())
	# Sale una nave de la formación parada: las demás no se mueven de su sitio.
	_salida_de_formacion(g, false)
	# Y en marcha, con otra orden en cola: las demás siguen igual hacia su destino.
	_salida_de_formacion(g, true)
	# Dos naves empujadas una dentro de otra se separan.
	var c: MotorNave = g.motores[0]
	var b: MotorNave = g.motores[4]
	b.nave.global_position = c.nave.global_position + c.proa().cross(Vector3.UP) * 2.0
	for k in 120:
		c.paso(1.0 / 60.0)
		b.paso(1.0 / 60.0)
	_comprobar(c.holgura_con(b).holgura > -1.0, "dos cascos encimados se separan (holgura %.1f m)" % c.holgura_con(b).holgura)
	# Un puesto que cae en roca se corre fuera de ella.
	var mapa := MapaAbismo.new()
	mapa.auto_regenerar = false
	mapa.crear_colision = false
	mapa.tamano = Vector2(2000, 2000)
	mapa.resolucion = 20.0
	mapa.paredes = MapaAbismo.Paredes.NORTE_Y_SUR
	root.add_child(mapa)
	mapa.regenerar()
	# Justo dentro de la pared norte, bajando desde el borde.
	var roca := Vector3.INF
	var libre_antes := false
	for z in range(0, -1000, -10):
		var q := Vector3(0, 0, z)
		if mapa.es_navegable(q):
			libre_antes = true
		elif libre_antes:
			roca = q + Vector3(0, 0, -30)
			break
	if roca != Vector3.INF:
		var puestos_roca: Array[Vector3] = [roca]
		var una: Array[MotorNave] = [g.motores[2]]
		GrupoFlota.ajustar_a_roca(puestos_roca, roca, 0.0, una, mapa)
		_comprobar(mapa.es_navegable(puestos_roca[0]) and puestos_roca[0].distance_to(roca) < 500.0, "un puesto en la roca se corre al hueco libre más cercano (%.0f m)" % puestos_roca[0].distance_to(roca))
	else:
		_comprobar(false, "el mapa de prueba tiene roca donde probar")
	var rutas := RutasMapa.de(mapa)
	var ida := rutas.ruta(Vector3(-800, 0, 0), Vector3(800, 0, 0), 20.0)
	_comprobar(ida.size() >= 2 and ida[ida.size() - 1].distance_to(Vector3(800, 0, 0)) < 1.0, "hay ruta de un lado al otro del mapa (%d puntos, %.0f m)" % [ida.size(), RutasMapa.largo(ida)])
	var libre := true
	for k in range(1, ida.size()):
		for f in 10:
			if not mapa.es_navegable(ida[k - 1].lerp(ida[k], f / 10.0)):
				libre = false
	_comprobar(libre, "la ruta no pisa roca")
	_comprobar(rutas.ruta(Vector3(-800, 0, 0), Vector3(800, 0, 0), 5000.0).is_empty(), "una nave que no cabe no tiene ruta")
	# Marcha atrás: un destino corto a su espalda lo alcanza retrocediendo.
	var r_nave: MotorNave = g.motores[4]
	r_nave.ir_a(r_nave.nave.global_position - r_nave.proa() * 40.0)
	var atras := false
	for k in 600:
		r_nave.paso(1.0 / 60.0)
		atras = atras or r_nave.velocidad < -0.5
	_comprobar(atras and r_nave.falta() < MotorNave.LLEGADA * 2, "a 40 m a su espalda va en reversa y llega (falta %.1f m)" % r_nave.falta())
	mapa.free()
	for m in g.motores:
		m.nave.free()
	g.free()


## Manda sola la segunda nave del grupo `g` (como hace la escena al dar una orden
## a una sola nave) y comprueba que las demás conservan sitio, puesto y órdenes.
func _salida_de_formacion(g: GrupoFlota, en_marcha: bool) -> void:
	var caso := "en marcha" if en_marcha else "parada"
	var todas: Array[MotorNave] = g.motores.duplicate()
	if en_marcha:
		g.mover_a(g.centro + Vector3(300, 0, 0))
		g.encolar(g.centro + Vector3(300, 0, 300))
		for k in 60 * 5:
			g.paso(1.0 / 60.0)
			for m in todas:
				m.paso(1.0 / 60.0)
	var suelta := g.motores[1]
	# En el orden de ahora: la orden puede haber cambiado de puesto a naves iguales.
	var quedan: Array[MotorNave] = g.motores.duplicate()
	quedan.erase(suelta)
	var finales := g.puestos_finales().duplicate()
	finales.remove_at(1)
	var en_cola: Array = g.cola[0].puestos.duplicate() if en_marcha else []
	if en_marcha:
		en_cola.remove_at(1)
	var antes := quedan.map(func(m): return m.nave.global_position)
	g.quitar(suelta)
	var sola := GrupoFlota.new()
	root.add_child(sola)
	sola.set_physics_process(false)
	var una: Array[MotorNave] = [suelta]
	sola.formar(una, g.tipo, g.separacion)
	# Hacia fuera de la formación, para que no roce a las demás al salir.
	var fuera := suelta.nave.global_position - g.centro
	fuera.y = 0.0
	sola.mover_a(suelta.nave.global_position + fuera.normalized() * 400.0)
	_comprobar(g.motores == quedan and g.puestos_finales() == finales, "%s: al salir una nave, las demás conservan su puesto" % caso)
	if en_marcha:
		_comprobar(g.moviendo and g.cola.size() == 1 and g.cola[0].puestos == en_cola, "%s: y siguen con su orden y su cola" % caso)
	var movida := 0.0
	var t := 0.0
	while t < 300.0 and (t < 15.0 or not g.cola.is_empty() or g.ocupado() or todas.any(func(m): return absf(m.velocidad) > 0.5)):
		g.paso(1.0 / 60.0)
		g.atender_cola(1.0 / 60.0)
		sola.paso(1.0 / 60.0)
		for m in todas:
			m.paso(1.0 / 60.0)
		if not en_marcha:
			for i in quedan.size():
				movida = maxf(movida, quedan[i].nave.global_position.distance_to(antes[i]))
		t += 1.0 / 60.0
	if en_marcha:
		_comprobar(t < 300.0 and g.desorden() < 15.0, "%s: llegan a su sitio en formación (%.0f m)" % [caso, g.desorden()])
	else:
		_comprobar(movida < 5.0, "%s: ninguna se mueve mientras la otra se va (%.1f m)" % [caso, movida])
	_comprobar(suelta.falta() < MotorNave.LLEGADA * 3.0, "%s: la nave suelta llega a su destino" % caso)
	# Elegir otra vez la formación cierra el hueco; aquí vuelve la que salió.
	sola.free()
	g.formar(todas, g.tipo, g.separacion)
	t = 0.0
	while t < 120.0 and (t < 2.0 or g.desorden() > 10.0 or todas.any(func(m): return absf(m.velocidad) > 0.5)):
		g.paso(1.0 / 60.0)
		for m in todas:
			m.paso(1.0 / 60.0)
		t += 1.0 / 60.0
	_comprobar(g.motores.size() == todas.size() and g.desorden() < 15.0, "%s: al volver a formar, cada una ocupa su puesto" % caso)


## La IA estándar: oye con las reglas del jugador y pasa por sus cuatro estados.
func _prueba_ia_flota() -> void:
	print("IA estándar")
	RocaBatalla.mapa = null
	var ascua: DisenoNave = load("res://datos/cascos/forja/diseno_ascua.tres")
	var nueva := func(pos: Vector3, bando: int) -> MotorNave:
		var n: Node3D = ascua.casco.modelo.instantiate()
		root.add_child(n)
		n.global_position = pos
		ArmamentoNave.montar(n, ascua, bando).set_physics_process(false)
		var m := MotorNave.montar(n, ascua.casco)
		m.set_physics_process(false)
		return m
	# Lejos de lo que dejan las otras pruebas.
	var o := Vector3(20000, 30, 0)
	var lista: Array[MotorNave] = [nueva.call(o, 1), nueva.call(o + Vector3(80, 0, 0), 1)]
	var mia: MotorNave = nueva.call(o + Vector3(1200, 0, 0), 0)
	await process_frame
	var oidos := OidosBando.new()
	oidos.perfil = load("res://datos/dificultad/abisal.tres")
	oidos.set_physics_process(false)
	root.add_child(oidos)
	var g := GrupoFlota.new()
	g.set_physics_process(false)
	root.add_child(g)
	g.formar(lista, FormacionFlota.Tipo.LINEA, 100.0)
	var ia := IaFlota.new()
	ia.grupo = g
	ia.oidos = oidos
	ia.puntos = [o] as Array[Vector3]
	ia.set_physics_process(false)
	root.add_child(ia)
	# Avanza la simulación; `mover`: metros por segundo de la nave propia en Z.
	var simular := func(segundos: float, mover: float) -> void:
		for k in int(segundos * 30.0):
			mia.nave.global_position.z += mover / 30.0
			mia.velocidad = mover
			oidos.paso(1.0 / 30.0)
			ia.paso(1.0 / 30.0)
			g.paso(1.0 / 30.0)
			for m in lista:
				m.paso(1.0 / 30.0)
	var mio := func() -> bool: return oidos.rastros().any(func(r): return r.unidad == mia.nave)
	simular.call(5.0, 0.0)
	_comprobar(not mio.call() and ia.estado == IaFlota.Estado.PUESTO, "a una nave quieta no la oye: sigue en su puesto")
	mia.marcha = GrupoFlota.SIGILO
	simular.call(6.0, 15.0)
	_comprobar(not mio.call(), "en sigilo tampoco la oye moverse")
	mia.marcha = GrupoFlota.TODA
	simular.call(5.0, 30.0)
	_comprobar(mio.call() and ia.estado == IaFlota.Estado.INVESTIGA, "a toda máquina a 1.200 m la oye e investiga")
	var r: OidosBando.Rastro = oidos.rastros().filter(func(x): return x.unidad == mia.nave)[0]
	_comprobar(absf(r.velocidad.z - 30.0) < 3.0, "deduce su velocidad por los ecos (%.0f m/s)" % r.velocidad.z)
	var t := 0.0
	while t < 60.0 and ia.estado != IaFlota.Estado.ATACA:
		simular.call(0.5, 5.0)
		t += 0.5
	_comprobar(ia.estado == IaFlota.Estado.ATACA, "se acerca hasta tenerla a tiro y ataca (%.0f s)" % t)
	_comprobar(lista.any(func(m): return ArmamentoNave.de(m.nave).objetivo == mia.nave and ArmamentoNave.de(m.nave).fuego_libre), "alguna de sus naves le apunta y dispara")
	# Desaparece: la busca un rato y vuelve a su puesto.
	mia.nave.global_position += Vector3(5000, 0, 0)
	mia.marcha = GrupoFlota.SIGILO
	simular.call(12.0, 0.0)
	_comprobar(ia.estado == IaFlota.Estado.BUSCA, "si pierde el rastro, busca")
	_comprobar(lista.all(func(m): return not ArmamentoNave.de(m.nave).fuego_libre), "y deja de disparar")
	simular.call(IaFlota.TIEMPO_BUSQUEDA + 60.0, 0.0)
	_comprobar(ia.estado == IaFlota.Estado.PUESTO and ia.centro().distance_to(o) < 150.0, "si no la encuentra, vuelve a su puesto (a %.0f m)" % ia.centro().distance_to(o))
	# Guarnición: no sale a por lo que pasa lejos.
	ia.radio_defensa = 600.0
	mia.nave.global_position = o + Vector3(1200, 0, 0)
	mia.marcha = GrupoFlota.TODA
	simular.call(6.0, 30.0)
	_comprobar(mio.call() and ia.estado == IaFlota.Estado.PUESTO, "una guarnición oye lo que pasa lejos y no sale a por ello")
	for n in [oidos, ia, g, mia.nave, lista[0].nave, lista[1].nave]:
		n.queue_free()
	await process_frame


## Arrastrar con el botón derecho en la escena de verdad, con su cámara y su mapa.
func _prueba_arrastre() -> void:
	print("Frente al arrastrar")
	var escena: Node = load("res://escenas/prueba_movimiento.tscn").instantiate()
	var pantalla := _pantalla_de_prueba()
	pantalla.add_child(escena)
	await process_frame
	escena.set_process(false)
	for nodo in escena.motores + escena.grupos:
		nodo.set_physics_process(false)
	var camara: Camera3D = escena._camara
	var medio: Vector2 = escena.get_viewport().get_visible_rect().size * 0.5
	# Hacia dónde mira en pantalla lo que se pide arrastrando de `a` a `b`.
	var mira := func(a: Vector2, b: Vector2) -> Vector2:
		escena._der_desde = escena._punto_bajo_raton(a)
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
	_comprobar(escena._punto_bajo_raton(arriba) == null and mira.call(medio, arriba).y < -0.9, "con el cursor por encima del horizonte sigue apuntando")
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
	await process_frame


func _prueba_astillero() -> void:
	print("Astillero")
	var cat: CatalogoModulos = load("res://datos/astillero/catalogo_forja.tres")
	_comprobar(cat.modulos.size() >= 20, "el catálogo de la Forja tiene %d módulos" % cat.modulos.size())
	var sin_hueco := cat.modulos.filter(func(m): return m.hueco() < 0)
	_comprobar(sin_hueco.is_empty(), "todos los módulos van en un hueco")
	for n in ["ascua", "martillo", "crisol"]:
		var d: DisenoNave = load("res://datos/cascos/forja/diseno_%s.tres" % n)
		var usada := 0.0
		for a in d.asignaciones:
			usada += a.modulo.energia_en(d.casco.potencia_nucleo)
		_comprobar(usada <= d.casco.potencia_nucleo, "el %s de serie cabe en su núcleo (%d / %d)" % [n, usada, d.casco.potencia_nucleo])
	var triple: ModuloDef = load("res://datos/armas/forja/torreta_triple.tres")
	for id in FlotaJugador.FACCIONES:
		var f: FaccionDef = FlotaJugador.FACCIONES[id]
		var fuera: Array[String] = []
		for x in f.disenos:
			for a in x.asignaciones:
				if a.modulo not in f.catalogo.modulos:
					fuera.append("%s · %s" % [x.nombre, a.modulo.nombre])
		_comprobar(f.disenos.size() == 3 and fuera.is_empty(), "%s: sus tres naves salen con módulos de su catálogo %s" % [f.nombre, fuera])
		_comprobar(f.catalogo.modulos.any(func(m): return m.hueco() == Tipos.Hueco.SENSOR and m.nivel == 1), "%s: tiene un sonar de serie" % f.nombre)
	_comprobar(triple.motivo_bloqueo(Tipos.Tonelaje.MEDIA, 3) != "", "la torreta triple no cabe en una media")
	var transmision: ModuloDef = load("res://datos/modulos/forja/transmision_mejorada.tres")
	_comprobar(transmision.nivel == 2 and transmision.motivo_bloqueo(Tipos.Tonelaje.LIGERA, 1) != "" and transmision.motivo_bloqueo(Tipos.Tonelaje.LIGERA, 2) == "", "la transmisión mejorada pide tecnología II")
	var escena: Node = load("res://escenas/astillero.tscn").instantiate()
	root.add_child(escena)
	await process_frame
	escena._mostrar_nave(1)
	var d: DisenoNave = escena._diseno()
	var antes: float = escena._energia_usada(d)
	var minas: ModuloDef = load("res://datos/modulos/forja/minas.tres")
	for h in escena._huecos:
		if h.tipo == Tipos.Hueco.UTIL_TRASERA:
			escena._montar(h, minas)
			break
	_comprobar(is_equal_approx(escena._energia_usada(d), antes + 15.0), "montar minas en el Martillo gasta 15 de energía")
	_comprobar(escena._huecos.size() == 9, "el Martillo tiene 9 recuadros (%d)" % escena._huecos.size())
	escena._de_fabrica()
	_comprobar(d.asignaciones.all(func(a): return a.modulo != minas), "de fábrica le quita las minas")
	_comprobar(minas.motivo_bloqueo(Tipos.Tonelaje.INSIGNIA, 3) != "", "las minas no se pueden elegir: aún no funcionan en batalla")
	# Todas las fichas, con cada nivel de tecnología. Sin ventana no salen los
	# cierres por recolocación sin fin: los caza herramientas/clics_astillero.gd.
	var abiertas := 0
	var cortadas: Array[String] = []
	_comprobar(escena.botones_nave.size() == 3, "abajo salen solo las tres clases")
	for i in escena._flota.size():
		escena._mostrar_nave(i)
		for h in escena._huecos:
			if h.tipo == Tipos.Hueco.TORRETA:
				var municiones: Array = escena._opciones(h).map(func(m: ModuloDef) -> String: return escena._nombre(m))
				_comprobar(municiones == ["Munición normal", "Munición inteligente"], "%s · %s elige munición: %s" % [escena._diseno().nombre, h.titulo, municiones])
		for nivel in [1, 2, 3]:
			escena._fijar_tecnologia(nivel)
			for h in escena._huecos:
				await escena._abrir_ficha(h)
				await process_frame
				await process_frame
				abiertas += 1
				for o: Control in escena._ficha_lista.get_children():
					if o is Button and o.size.y < (o.get_child(0) as Control).get_combined_minimum_size().y - 0.5:
						cortadas.append("%s · %s" % [escena._diseno().nombre, h.titulo])
				escena._cerrar_ficha()
	_comprobar(abiertas > 0 and cortadas.is_empty(), "las %d fichas se abren y sus textos caben enteros %s" % [abiertas, cortadas])
	escena._mostrar_nave(1)
	escena.botones_faccion[&"hadal"].pressed.emit()
	await process_frame
	_comprobar(FlotaJugador.faccion == &"hadal" and escena._diseno().casco.nombre == "Sepulcro", "el botón de Hadal cambia la facción y enseña la misma clase (%s)" % escena._diseno().casco.nombre)
	_comprobar(escena.botones_faccion[&"hadal"].button_pressed and not escena.botones_faccion[&"forja"].button_pressed, "solo el botón de la facción elegida queda marcado")
	_comprobar(escena._clases.get_child_count() == 3 and escena.botones_nave[1].button_pressed, "abajo salen sus tres clases, con la suya marcada")
	for i in escena._flota.size():
		escena._mostrar_nave(i)
		var torretas: Array = escena._huecos.filter(func(h): return h.tipo == Tipos.Hueco.TORRETA)
		_comprobar(torretas.all(func(h): return escena._opciones(h).map(func(m): return escena._nombre(m)) == ["Flak"]), "%s lleva flak y no láser" % escena._diseno().nombre)
		_comprobar(escena._energia_usada(escena._diseno()) <= escena._diseno().casco.potencia_nucleo, "%s de serie cabe en su núcleo" % escena._diseno().nombre)
	escena.botones_faccion[&"forja"].pressed.emit()
	_comprobar(FlotaJugador.faccion == &"forja" and escena._diseno().casco.nombre == "Ascua", "y se puede volver a la Forja")
	escena.queue_free()


func _borrar_flota_de_prueba() -> void:
	if FileAccess.file_exists("user://prueba_flota.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://prueba_flota.json"))
	_olvidar_dificultad()


## Como la primera vez que se abre el juego: sin rango elegido.
func _olvidar_dificultad() -> void:
	if FileAccess.file_exists(AjustesBatalla.ruta):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AjustesBatalla.ruta))
	AjustesBatalla.ruta = AjustesBatalla.ruta


## Un Martillo con esos módulos (anclaje -> archivo) además de los de serie.
func _martillo_con(modulos: Dictionary) -> DisenoNave:
	var d: DisenoNave = (load("res://datos/cascos/forja/diseno_martillo.tres") as DisenoNave).copiar()
	for id in modulos:
		d.asignaciones = d.asignaciones.filter(func(a: AsignacionModulo) -> bool: return a.anclaje_id != id)
		var a := AsignacionModulo.new()
		a.anclaje_id = id
		a.modulo = load("res://datos/modulos/forja/%s.tres" % modulos[id])
		d.asignaciones.append(a)
	return d


func _montar_nave(d: DisenoNave, pos: Vector3, bando: int) -> ArmamentoNave:
	var n := d.casco.modelo.instantiate() as Node3D
	root.add_child(n)
	n.global_position = pos
	var arm := ArmamentoNave.montar(n, d, bando)
	MotorNave.montar(n, d.casco)
	return arm


## Lo que cambia cada módulo en la nave que pelea.
func _prueba_modulos_en_batalla() -> void:
	print("Módulos en batalla")
	var base := _montar_nave(_martillo_con({}), Vector3(4000, 0, 0), 0)
	var mb := MotorNave.de(base.nave)
	_comprobar(is_equal_approx(mb.velocidad_max, 25.0) and is_equal_approx(base.casco_max(), 400.0 / 3.0), "el Martillo de serie no cambia")
	var rapido := _montar_nave(_martillo_con({"anc_motor_01": "transmision_mejorada", "ut_01": "refuerzo_motor", "ut_02": "refuerzo_casco"}), Vector3(4300, 0, 0), 0)
	var mr := MotorNave.de(rapido.nave)
	_comprobar(is_equal_approx(mr.velocidad_max, 32.5) and is_equal_approx(mr.aceleracion, mb.aceleracion * 1.3), "transmisión mejorada y refuerzo: +30 %% de velocidad y aceleración (%.1f m/s)" % mr.velocidad_max)
	_comprobar(is_equal_approx(rapido.casco_max(), base.casco_max() * 1.15), "el refuerzo da +15 %% de casco (%.0f)" % rapido.casco_max())
	var lejos: Array[Vector3] = [Vector3(5800, 0, 0)]
	var donde := Vector3(4000, 0, 0)
	var normal := SistemaVision.distancia_escucha(lejos, donde, 1500.0)
	_comprobar(normal > 1500.0, "a 1.800 m no se oye un motor de serie")
	var fino := _montar_nave(_martillo_con({"anc_sensor_01": "sonar_oido_fino", "anc_motor_01": "motor_ligero"}), Vector3(4600, 0, 0), 0)
	_comprobar(SistemaVision.distancia_escucha(lejos, donde, 1500.0, PackedFloat32Array([SistemaVision.oido_de(fino.nave)])) <= 1500.0, "y con el oído fino se oye el de serie")
	var ping := _montar_nave(_martillo_con({"anc_sensor_01": "sonar_reforzado"}), Vector3(4900, 0, 0), 0)
	_comprobar(is_equal_approx(PingSonar.alcance_de(ping.nave), 1300.0) and is_equal_approx(PingSonar.alcance_de(base.nave), 1000.0), "el sonar reforzado hace ping a 1.300 m")
	var armado := _montar_nave(_martillo_con({"anc_antiprox_01": "red_chispas"}), Vector3(5200, 0, 0), 0)
	for n: String in ["mediana", "doble", "doble_pesada", "triple"]:
		var normal_: ArmaDef = load("res://datos/armas/forja/torreta_%s.tres" % n)
		var inteligente: ArmaDef = load("res://datos/armas/forja/torreta_%s_inteligente.tres" % n)
		_comprobar(is_equal_approx(inteligente.dispersion_grados, normal_.dispersion_grados * 0.5) and is_equal_approx(inteligente.cadencia, normal_.cadencia * 0.85)
			and inteligente.proyectil == normal_.proyectil and inteligente.alcance_max == normal_.alcance_max and inteligente.canones == normal_.canones, "%s: la inteligente tiene la mitad de dispersión, dispara un 15 %% más despacio y el cañón es el mismo" % n)
	_comprobar(armado.antiprox.size() == 4 and is_equal_approx(armado.antiprox.map(func(a): return a.arma.prob_derribo_torpedo).max(), 0.65), "la red de chispas ocupa un hueco de defensa")
	var concentrado: AlientoDef = load("res://datos/modulos/forja/aliento_concentrado.tres")
	_comprobar(concentrado.segundos_carga == 10.0 and concentrado.alcance_max == 1600.0, "el Aliento concentrado carga en 10 s y llega a 1.600 m")
	for arm in [base, rapido, fino, ping, armado]:
		arm.nave.free()


## El flak de Hadal: pega un 40 % más que el láser de su tamaño (la doble, un 25 %), alcanza a la nave de al lado
## y las deja blancas de escarcha un rato.
func _prueba_flak() -> void:
	print("Flak de Hadal")
	for par: Array in [["flak_mediano", "torreta_mediana", 1.4], ["flak_doble", "torreta_doble", 1.25], ["flak_doble_pesado", "torreta_doble_pesada", 1.4]]:
		var f: ArmaDef = load("res://datos/armas/hadal/%s.tres" % par[0])
		var l: ArmaDef = load("res://datos/armas/forja/%s.tres" % par[1])
		_comprobar(is_equal_approx(f.proyectil.dano, l.proyectil.dano * par[2]) and is_equal_approx(f.dano_a_distancia(f.alcance_max), l.dano_a_distancia(l.alcance_max) * par[2]), "%s: cada golpe directo pega un %d %% más que el del láser, de cerca y de lejos (%.2f y %.2f)" % [par[0], roundi((par[2] - 1.0) * 100.0), f.proyectil.dano, l.proyectil.dano])
		_comprobar(f.proyectil.largo_trazo == l.proyectil.largo_trazo and f.proyectil.grosor == l.proyectil.grosor and f.proyectil.burbujas_por_metro == l.proyectil.burbujas_por_metro, "%s: en vuelo se ve como el láser (trazo de %.0f m)" % [par[0], f.proyectil.largo_trazo])
		_comprobar(is_equal_approx(f.radio_explosion_a(f.alcance_max), f.proyectil.radio_explosion * 0.5), "%s: de lejos estalla en la mitad de radio (%.0f m de %.0f)" % [par[0], f.radio_explosion_a(f.alcance_max), f.proyectil.radio_explosion])
		_comprobar(f.dano_explosion(0.0, f.proyectil.radio_explosion + 1.0) == 0.0, "%s: nada fuera del radio" % par[0])
	var arma: ArmaDef = load("res://datos/armas/hadal/flak_doble.tres")
	var tirador := _montar_nave(load("res://datos/cascos/hadal/diseno_sepulcro.tres"), Vector3(7000, 0, 0), 0)
	var blanco := _montar_nave(_martillo_con({}), Vector3(7400, 0, 0), 1)
	var vecina := _montar_nave(_martillo_con({}), Vector3(7400 + blanco.caja.size.x + 5.0, 0, 0), 1)
	RejillaEspacial.refrescar_ya()
	# Las escenas de batalla probadas antes dejan puesto el blindaje de su dificultad.
	var con_zonas := ArmamentoNave.blindaje_por_zonas
	ArmamentoNave.blindaje_por_zonas = false
	var c := blanco.caja
	var costado := blanco.nave.global_transform * Vector3(c.end.x, c.get_center().y, c.get_center().z)
	tirador._al_impactar(blanco.nave, costado, 0.0, arma)
	_comprobar(is_equal_approx(blanco.dano_recibido, arma.proyectil.dano), "el golpe directo cuenta una vez (%.1f)" % blanco.dano_recibido)
	_comprobar(vecina.dano_recibido > 0.0 and vecina.dano_recibido < arma.proyectil.dano, "a la de al lado le llega una parte (%.1f)" % vecina.dano_recibido)
	_comprobar(is_equal_approx(blanco.escarcha, arma.escarcha) and vecina.escarcha > 0.0 and vecina.escarcha < blanco.escarcha, "escarcha en las dos, menos en la de al lado (%.3f y %.3f)" % [blanco.escarcha, vecina.escarcha])
	blanco._deshelar(1.0 / ArmamentoNave.DESHIELO)
	_comprobar(blanco.escarcha == 0.0 and blanco._escarcha_pintada == 0.0, "y se quita sola (queda %.2f)" % blanco.escarcha)
	blanco.dano_recibido = 0.0
	var d := tirador._disparo(arma, tirador.nave.global_position, Vector3.RIGHT, false)
	d.contra_roca.emit(costado + Vector3(2.0, 0, 0), 0.0)
	_comprobar(blanco.dano_recibido > 0.0, "si estalla en la roca de al lado también le llega (%.1f)" % blanco.dano_recibido)
	d.free()
	_prueba_espoleta(arma, tirador, blanco)
	var receta := GeneradorExplosiones.receta_arma(arma, ExplosionDef.Detonacion.FLAK)
	var mundo := Node3D.new()
	root.add_child(mundo)
	GeneradorExplosiones.detonar(mundo, Vector3.ZERO, receta)
	var implosiones := mundo.get_children().filter(func(n: Node) -> bool: return n is ImplosionHelada)
	var piezas := mundo.get_children().filter(func(n: Node) -> bool: return not n is Sonidos).size()
	_comprobar(implosiones.size() == 1 and piezas == 2, "una implosión por disparo, sin bola de fuego (%d piezas)" % piezas)
	for im: ImplosionHelada in implosiones:
		_comprobar(is_equal_approx(im._cuadro.scale.x * 0.5, arma.radio_explosion_a(0.0)), "se dibuja del tamaño del área que daña (%.1f m de %.1f)" % [im._cuadro.scale.x * 0.5, arma.radio_explosion_a(0.0)])
		_comprobar(is_equal_approx(im._luz.omni_range, arma.proyectil.radio_luz_impacto), "y su luz llega tan lejos como dice el proyectil (%.0f m)" % im._luz.omni_range)
		im._process(im._vida * ImplosionHelada.REVENTON * 0.9)
		var tragando := im._luz.light_energy
		_comprobar(not im._reventada, "primero traga, sin reventar")
		im._process(im._vida * 0.1)
		_comprobar(im._reventada and im._luz.light_energy > tragando, "y al final revienta con más luz (%.1f, antes %.1f)" % [im._luz.light_energy, tragando])
		im._process(im._vida)
		_comprobar(im.is_queued_for_deletion(), "y se va")
	mundo.free()
	ArmamentoNave.blindaje_por_zonas = con_zonas
	for arm in [tirador, blanco, vecina]:
		arm.nave.free()


## La espoleta del flak: estalla en el agua por delante del casco, también cuando el tiro
## pasa de largo, y toda la nave tira para que estalle a la vez.
func _prueba_espoleta(arma: ArmaDef, tirador: ArmamentoNave, blanco: ArmamentoNave) -> void:
	var boca := blanco.centro_global() + Vector3(-400, 0, 0)
	var meta := blanco.delante_del_casco(blanco.centro_global(), boca, 5.0)
	# A 7 km del origen las posiciones se redondean a medio milímetro.
	_comprobar(absf(blanco.centro_global().x - meta.x - blanco.caja.size.x * 0.5 - 5.0) < 0.002, "apunta por delante del casco (a %.1f m de su centro)" % (blanco.centro_global().x - meta.x))
	for caso: Array in [["al blanco", Vector3.ZERO], ["8 m por encima del casco", Vector3.UP * (blanco.caja.size.y * 0.5 + 8.0)]]:
		blanco.dano_recibido = 0.0
		var punto: Vector3 = meta + caso[1]
		var d := tirador._disparo(arma, boca, arma.direccion_tiro(boca, punto), false)
		d.set_physics_process(false)
		d.espoleta = arma.segundos_de_vuelo(boca, punto)
		var donde := []
		d.a_tiempo.connect(func(p: Vector3, _d: float) -> void: donde.append(p))
		for i in 200:
			if donde.is_empty() and not d._acabado:
				d._physics_process(1.0 / 60.0)
		_comprobar(donde.size() == 1 and donde[0].distance_to(punto) < 1.0, "tiro %s: estalla donde toca (%s de %s)" % [caso[0], donde, punto])
		_comprobar(blanco.dano_recibido > 0.0 and blanco.dano_recibido < arma.proyectil.dano, "y daña sin tocar (%.1f de %.1f)" % [blanco.dano_recibido, arma.proyectil.dano])
	# Dos torretas a distinta distancia del blanco, cada una con su retraso. La segunda
	# salva, con una de ellas desfasada, también sale junta.
	var antes := {}
	for d in tirador._mundo().get_children():
		antes[d] = true
	tirador.objetivo = blanco.nave
	tirador.fuego_libre = true
	for salva: String in ["primera salva", "con una torreta desfasada 1,5 s"]:
		if salva != "primera salva":
			tirador.torretas[1].espera += 1.5
		var estallan := []
		for i in 900:
			tirador._physics_process(1.0 / 60.0)
			for d in tirador._mundo().get_children():
				if d is DisparoArma and not antes.has(d):
					antes[d] = true
					d.set_physics_process(false)
					estallan.append(i / 60.0 + d.espoleta)
			if estallan.size() >= 4:
				break
		var abanico: float = estallan.max() - estallan.min() if estallan.size() == 4 else INF
		_comprobar(abanico < 0.1, "%s: los cuatro cañones estallan a la vez (%d disparos, en %.2f s)" % [salva, estallan.size(), abanico])
	tirador.objetivo = null
	for d in antes:
		if is_instance_valid(d) and d is DisparoArma:
			d.free()


func _prueba_torpedos_de_modulo() -> void:
	print("Torpedos guiados y perforantes")
	# Perforante: el blindaje de la zona no cuenta.
	var arm := _montar_nave(_martillo_con({}), Vector3(6000, 0, 0), 1)
	var con_blindaje := ArmamentoNave.blindaje_por_zonas
	ArmamentoNave.blindaje_por_zonas = true
	var proa := arm.nave.global_transform * Vector3(arm.caja.get_center().x, arm.caja.get_center().y, arm.caja.position.z)
	arm._herir(arm.nave, 40.0, 0.0, "", proa)
	var normal := arm.dano_recibido
	arm.dano_recibido = 0.0
	arm._herir(arm.nave, 40.0, 0.0, "", proa, false, true)
	_comprobar(normal < 40.0 and is_equal_approx(arm.dano_recibido, 40.0), "el que atraviesa el blindaje pega entero: 40 en vez de %.0f" % normal)
	ArmamentoNave.blindaje_por_zonas = con_blindaje
	_comprobar(is_equal_approx(HudBatalla.vida(arm), 1.0 - 40.0 / arm.casco_max()), "y la barra del casco baja (%.2f)" % HudBatalla.vida(arm))
	arm.dano_recibido = 0.0
	_comprobar(HudBatalla.vida(arm) == 1.0, "reparar la deja entera")
	# Guiado: sale 25 grados desviado de un blanco a 350 m.
	for caso: Array in [["torpedo_guiado", true, true], ["torpedo_guiado", false, false], ["torpedo_perforante", true, false]]:
		var m := MotorNave.de(arm.nave)
		m.marcha = GrupoFlota.TODA
		m.velocidad = 10.0 if caso[1] else 0.0
		m.set_physics_process(false)
		RejillaEspacial.refrescar_ya()
		var t := Torpedo.new()
		t.arma = load("res://datos/modulos/forja/%s.tres" % caso[0])
		t.direccion = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(25.0))
		root.add_child(t)
		t.set_physics_process(false)
		t.global_position = arm.centro_global() + Vector3(0, 0, 350)
		var golpes := []
		t.impacto.connect(func(n, _p, _d): golpes.append(n))
		var pasos := 0
		while not t._acabado and pasos < 1200:
			t._physics_process(1.0 / 60.0)
			pasos += 1
		_comprobar((golpes == [arm.nave]) == caso[2], "%s contra un blanco que %s: %s" % [caso[0], "suena" if caso[1] else "calla", "acierta" if caso[2] else "pasa de largo"])
	arm.nave.free()


## Lo que se monta en el astillero se guarda y llega a las dos batallas.
func _prueba_flota_jugador() -> void:
	print("Del astillero a las batallas")
	_comprobar(FlotaJugador.naves().map(func(x): return x.nombre) == ["Crisol", "Martillo", "Ascua"], "hay un diseño por clase")
	var astillero: Node = load("res://escenas/astillero.tscn").instantiate()
	root.add_child(astillero)
	await process_frame
	astillero._mostrar_nave(1)
	astillero._fijar_tecnologia(2)
	var transmision: ModuloDef = load("res://datos/modulos/forja/transmision_mejorada.tres")
	for h in astillero._huecos:
		if h.tipo == Tipos.Hueco.MOTOR:
			astillero._elegir(h, transmision)
		elif h.tipo == Tipos.Hueco.DEFENSA:
			astillero._elegir(h, null)
	await process_frame
	_comprobar(astillero._sub_nave.text.contains("30 m/s"), "la ficha enseña la velocidad nueva")
	astillero.queue_free()
	await process_frame
	# Como al cerrar el juego y volver a abrirlo.
	FlotaJugador.ruta = FlotaJugador.ruta
	var d := FlotaJugador.naves()[1]
	_comprobar(d.asignaciones.any(func(a): return a.modulo == transmision) and not d.asignaciones.any(func(a): return a.anclaje_id.begins_with("anc_antiprox")), "al volver a abrir sigue con la transmisión mejorada y sin defensas")
	_comprobar(not FlotaJugador.naves()[2].asignaciones.any(func(a): return a.modulo == transmision), "y la Ascua, de fábrica")
	for escena in ["prueba_ui_batalla", "batalla_defensa"]:
		var e: Node = load("res://escenas/%s.tscn" % escena).instantiate()
		root.add_child(e)
		await process_frame
		e.set_process(false)
		var tuyos: Array = e.motores.filter(func(m: MotorNave) -> bool: return ArmamentoNave.de(m.nave).diseno.casco.nombre == "Martillo")
		_comprobar(tuyos.size() == 3 and tuyos.all(func(m: MotorNave) -> bool: return is_equal_approx(m.velocidad_max, 30.0) and ArmamentoNave.de(m.nave).antiprox.is_empty()), "%s: tus tres Martillos van a 30 m/s y sin antiproximidad" % escena)
		_comprobar(e.enemigas.filter(func(m: MotorNave) -> bool: return ArmamentoNave.de(m.nave).diseno.casco.nombre == "Martillo").all(func(m: MotorNave) -> bool: return is_equal_approx(m.velocidad_max, 25.0)), "%s: los Martillos enemigos siguen de fábrica" % escena)
		e.queue_free()
		await process_frame
	# Una flota guardada cuando había varias naves por clase, y con un cañón que ya no
	# se puede elegir.
	var vieja := FileAccess.open(FlotaJugador.ruta, FileAccess.WRITE)
	var martillo := FlotaJugador.MARTILLO.casco.resource_path
	vieja.store_string(JSON.stringify([
		{"casco": martillo, "modulos": {"anc_motor_01": transmision.resource_path, "anc_torreta_01": "res://datos/modulos/forja/torreta_lanza.tres", "anc_torreta_02": "res://datos/armas/forja/torreta_mediana.tres"}},
		{"casco": martillo, "modulos": {}},
	]))
	vieja.close()
	FlotaJugador.ruta = FlotaJugador.ruta
	var leidos := {}
	for a in FlotaJugador.naves()[1].asignaciones:
		leidos[a.anclaje_id] = a.modulo.nombre
	_comprobar(leidos == {"anc_motor_01": transmision.nombre, "anc_torreta_01": "Torreta doble de ráfagas", "anc_torreta_02": "Torreta doble de ráfagas"}, "de una flota guardada antes vale la primera de cada clase, con sus cañones de serie %s" % leidos)
	_comprobar(FlotaJugador.faccion == &"forja", "una flota de antes de haber facciones es de la Forja")
	# Cada facción conserva sus módulos, y la elegida sigue al volver a abrir.
	FlotaJugador.faccion = &"hadal"
	var sepulcro := FlotaJugador.naves()[1]
	for a in sepulcro.asignaciones:
		if a.anclaje_id == "anc_motor_01":
			a.modulo = transmision
	FlotaJugador.guardar()
	FlotaJugador.ruta = FlotaJugador.ruta
	_comprobar(FlotaJugador.faccion == &"hadal" and FlotaJugador.naves().map(func(x): return x.nombre) == ["Tenebrario", "Sepulcro", "Vigilia"], "al volver a abrir sigue Hadal, con sus tres clases")
	var los_dos: Array[DisenoNave] = [FlotaJugador.MARTILLO, FlotaJugador.fabrica(&"hadal")[1]]
	_comprobar(FlotaJugador.equipar(los_dos).all(func(x): return x.asignaciones.any(func(a): return a.modulo == transmision)), "los módulos se encuentran sea cual sea la facción elegida")
	FlotaJugador.faccion = &"no_existe"
	_comprobar(FlotaJugador.faccion == &"hadal", "una facción que no existe no se guarda")
	# Un archivo estropeado no rompe nada.
	var f := FileAccess.open(FlotaJugador.ruta, FileAccess.WRITE)
	f.store_string("[{\"casco\": \"res://datos/cascos/forja/crisol.tres\", \"modulos\": {\"anc_torreta_01\": \"res://no_existe.tres\"}}, 3]")
	f.close()
	FlotaJugador.ruta = FlotaJugador.ruta
	_comprobar(FlotaJugador.naves().size() == 3 and FlotaJugador.naves()[0].asignaciones.size() == 1 and FlotaJugador.naves()[0].asignaciones[0].modulo.nombre == "Torreta triple de ráfagas", "un módulo guardado que ya no existe vuelve al de serie")
	# Guardada cuando el Martillo tenía dos tubos: los nuevos llevan lo de su lado.
	var guiado := "res://datos/modulos/forja/torpedo_guiado.tres"
	vieja = FileAccess.open(FlotaJugador.ruta, FileAccess.WRITE)
	vieja.store_string(JSON.stringify([{"casco": martillo, "modulos": {"anc_tubo_01": guiado, "anc_tubo_02": "res://datos/armas/forja/tubo_torpedos.tres"}}]))
	vieja.close()
	FlotaJugador.ruta = FlotaJugador.ruta
	leidos = {}
	for a in FlotaJugador.naves()[1].asignaciones:
		leidos[a.anclaje_id] = a.modulo.resource_path
	_comprobar(leidos.size() == 4 and leidos.get("anc_tubo_03") == guiado and leidos.get("anc_tubo_04") == leidos["anc_tubo_02"], "un Martillo guardado con 2 tubos sale con 4 %s" % [leidos])
	# Guardada cuando el Crisol tenía 10 antiproximidad: cada una conserva lo de su sitio.
	var chispas := "res://datos/modulos/forja/red_chispas.tres"
	var doble := "res://datos/modulos/forja/antiprox_doble.tres"
	vieja = FileAccess.open(FlotaJugador.ruta, FileAccess.WRITE)
	vieja.store_string(JSON.stringify({"faccion": "forja", "naves": [{"casco": FlotaJugador.CRISOL.casco.resource_path, "modulos": {"anc_antiprox_02": doble, "anc_antiprox_03": doble, "anc_antiprox_05": chispas, "anc_antiprox_10": doble}}]}))
	vieja.close()
	var esperado := {"anc_antiprox_01": doble, "anc_antiprox_02": doble, "anc_antiprox_04": chispas, "anc_antiprox_08": doble}
	for vez: String in ["al leerla", "y después de guardarla otra vez"]:
		FlotaJugador.ruta = FlotaJugador.ruta
		leidos = {}
		for a in FlotaJugador.naves()[0].asignaciones:
			leidos[a.anclaje_id] = a.modulo.resource_path
		_comprobar(leidos == esperado, "un Crisol guardado con 10 antiproximidad no las mezcla, %s %s" % [vez, leidos])
		FlotaJugador.guardar()
	# En el Martillo, los números de antes (6) y los de ahora se pisan; aquí, en el formato más antiguo.
	vieja = FileAccess.open(FlotaJugador.ruta, FileAccess.WRITE)
	vieja.store_string(JSON.stringify([{"casco": martillo, "modulos": {"anc_antiprox_02": doble, "anc_antiprox_03": chispas, "anc_antiprox_04": doble, "anc_antiprox_05": chispas}}]))
	vieja.close()
	FlotaJugador.ruta = FlotaJugador.ruta
	leidos = {}
	for a in FlotaJugador.naves()[1].asignaciones:
		leidos[a.anclaje_id] = a.modulo.resource_path
	_comprobar(leidos == {"anc_antiprox_01": doble, "anc_antiprox_02": chispas, "anc_antiprox_03": chispas}, "un Martillo guardado con 6 antiproximidad no las mezcla %s" % [leidos])
	_borrar_flota_de_prueba()
	FlotaJugador.ruta = FlotaJugador.ruta
