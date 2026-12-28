## Batallas enteras: IA, escaramuza, defensa, editor y final.
extends "res://pruebas/base_pruebas.gd"


func todas() -> void:
	_prueba_guiones_de_captura()
	await _prueba_reglas_partida()
	await _prueba_ia_flota()
	await _prueba_final_batalla()
	await _prueba_reaccion_enemiga()
	await _prueba_batalla_defensa()
	await _prueba_escaramuza()
	await _prueba_editor()
	await _prueba_editor_hadal()


## Los guiones de `escenas/capturas/` solo se abren al sacar capturas: que al menos compilen.
func _prueba_guiones_de_captura() -> void:
	print("Guiones de captura")
	var hay := 0
	for f in DirAccess.get_files_at("res://escenas/capturas"):
		if f.ends_with(".gd"):
			hay += 1
			var guion := load("res://escenas/capturas/" + f) as GDScript
			_comprobar(guion != null and guion.can_instantiate(), "%s se abre" % f)
	_comprobar(hay > 0, "hay guiones de captura (%d)" % hay)


## Cada batalla pone las reglas de su dificultad y no se las deja a la siguiente.
func _prueba_reglas_partida() -> void:
	print("Reglas de la partida")
	var fuego := AjustesBatalla.PERFILES.map(func(p: PerfilDificultad) -> bool: return p.fuego_amigo)
	_comprobar(fuego == [false, true, true], "fuego amigo desde Staff, no en Armchair (%s)" % str(fuego))
	var escena := load("res://escenas/prueba_ataque_arca.tscn") as PackedScene
	var una := escena.instantiate()
	arbol.root.add_child(una)
	for i in fuego.size():
		una.poner_nivel(i)
		_comprobar(ReglasPartida.actual.fuego_amigo == fuego[i], "la batalla en %s lo pone así" % AjustesBatalla.PERFILES[i].nombre)
	ReglasPartida.actual.naves_hundibles = false
	una.poner_nivel(0)
	_comprobar(not ReglasPartida.actual.naves_hundibles, "cambiar de dificultad no toca las demás reglas")
	var otra := escena.instantiate()
	arbol.root.add_child(otra)
	_comprobar(ReglasPartida.actual.naves_hundibles, "la batalla siguiente estrena reglas")
	var suyas := ReglasPartida.actual
	una.queue_free()
	await arbol.process_frame
	_comprobar(ReglasPartida.actual == suyas, "y que se vaya la anterior no se las quita")
	otra.queue_free()
	await arbol.process_frame
	_comprobar(ReglasPartida.actual != suyas and ReglasPartida.actual.naves_hundibles and ReglasPartida.actual.fuego_amigo, "sin batalla vuelven las de serie")


## La batalla termina cuando un bando se queda sin naves, y se puede repetir.
func _prueba_final_batalla() -> void:
	print("Final de la batalla")
	var e: Node = load("res://escenas/prueba_ui_batalla.tscn").instantiate()
	arbol.root.add_child(e)
	await arbol.process_frame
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
	# Lo que la batalla deja por el camino: roca mordida, efectos en el agua y una recarga a medias.
	var relieve: MapaAbismo = e.relieve()
	var g := relieve.relieve
	var roca := Vector3.INF
	for i in g.abierto.size():
		if g.abierto[i] == 0 and g.dist_a_abierto[i] > 30.0:
			roca = Vector3(g.origen.x + (i % g.puntos.x) * g.resolucion, 0, g.origen.y + (i / g.puntos.x) * g.resolucion)
			break
	relieve.morder(relieve.global_position + roca, 60.0, 500.0)
	relieve._process(0.0)
	var mordida := relieve.es_navegable(relieve.global_position + roca)
	EfectosArmas.explosion(e.partida, e.salida(), 20.0, Color.WHITE, 10.0, 60.0)
	SistemaVision.destello_revelador(e.arca.nave.global_position, 100.0, 60.0)
	e.vision._calcular(1.0)
	var alumbrado: bool = e.vision.visibilidad_en(e.pos_arca()) > 0.5
	Sonidos.tocar(e.arca.nave, e.pos_arca(), Sonidos.TORPEDO)
	await arbol.process_frame
	var restos := []
	restos.append_array(e.find_children("Sonidos", "", true, false))
	var suena := not restos.is_empty()
	restos.append_array(e.find_children("Rafagas*", "GPUParticles3D", true, false))
	var crisol_viejo: ArmamentoNave = e.arca
	e.repetir_batalla()
	_comprobar(suena and restos.all(func(n: Variant) -> bool: return not is_instance_valid(n)), "repetir corta las burbujas y los sonidos de antes")
	e.vision._calcular(0.1)
	_comprobar(alumbrado and e.vision.visibilidad_en(e.pos_arca()) < 0.1 and not e.vision.explorado_en(e.pos_arca()), "y lo que se veía no queda alumbrado ni explorado")
	_comprobar(e.partida.get_children().all(func(n: Node) -> bool: return not (n is ExplosionSubmarina or n is Torpedo or n is DisparoArma)), "repetir no deja nada de antes en el agua")
	_comprobar(mordida and not relieve.es_navegable(relieve.global_position + roca), "la roca vuelve a estar entera")
	_comprobar(not is_instance_valid(crisol_viejo) and e.arca.dano_recibido == 0.0 and e.arca.nave.name == "Arca enemiga", "y el Crisol enemigo es otro, sin nada de lo que llevaba")
	await arbol.process_frame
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
	await arbol.process_frame


## El volumen se cambia en la pausa, se oye ya y queda guardado sin tocar la dificultad.
func _prueba_volumen(hud: Node) -> void:
	var dificultad := AjustesBatalla._dificultad
	hud.pausar()
	var control: HSlider = hud._pausa.find_child("Volumen", true, false)
	_comprobar(control != null and control.value == 100.0, "la pausa tiene el volumen, al 100 % de serie")
	control.value = 50.0
	_comprobar(is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.25) and not AudioServer.is_bus_mute(0), "a la mitad baja 12 dB (sale %.1f dB)" % AudioServer.get_bus_volume_db(0))
	hud.reanudar()
	await arbol.process_frame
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


## Disparar a una enemiga despierta a todo su grupo, y solo a él.
func _prueba_reaccion_enemiga() -> void:
	print("Reacción del enemigo")
	var e: Node = load("res://escenas/prueba_ui_batalla.tscn").instantiate()
	arbol.root.add_child(e)
	await arbol.process_frame
	e.set_process(false)
	var avanzada: IaFlota = e.ias[0]
	var escolta: IaFlota = e.ias[1]
	_comprobar(not avanzada.activa and not escolta.activa, "al empezar esperan los dos grupos")
	ArmamentoNave.de(e.motores[0].nave).dispara.emit(e.enemigas[2].nave)
	_comprobar(avanzada.activa and not escolta.activa, "un disparo a un Ascua, aunque falle, despierta solo a la avanzada")
	e.arca.recibir_dano(1.0)
	_comprobar(escolta.activa and e.arca in escolta.armas_fijas, "herir al Crisol despierta a su escolta y al propio Crisol")
	e.reiniciar_con_dificultad(0)
	await arbol.process_frame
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
	await arbol.process_frame


## Defensa: la armada entera, con su Crisol, llega hasta tu flota y ataca.
func _prueba_batalla_defensa() -> void:
	print("Batalla de defensa")
	var e: Node = load("res://escenas/batalla_defensa.tscn").instantiate()
	arbol.root.add_child(e)
	await arbol.process_frame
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
	var cerca := func() -> bool: return MotorNave.distancia_plana(e.arca.nave.global_position, e.centro_flota()) < 700.0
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
	await arbol.process_frame
	_comprobar(cuenta.call(e.enemigos()) == [1, 2, 4] and MotorNave.distancia_plana(e.arca.nave.global_position, e.SALIDA_ARMADA) < 300.0, "repetir devuelve la armada a su salida")
	e.arca.recibir_dano(10000.0)
	e._revisar_final()
	_comprobar(e.terminada and _textos(e.hud._final).contains("Victoria"), "hundir su Crisol es victoria")
	e.repetir_batalla()
	await arbol.process_frame
	_comprobar(cuenta.call(e.enemigos()) == [1, 2, 4] and MotorNave.de(e.arca.nave) in e.ias[0].grupo.motores, "y al repetir vuelve otro Crisol en la armada")
	e.queue_free()
	await arbol.process_frame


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
	arbol.root.add_child(p)
	await arbol.process_frame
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
	await arbol.process_frame

	AjustesEscaramuza.enemigas.assign([1, 2])
	AjustesBatalla.dificultad = 1
	# Un módulo distinto en cada clase, para reconocer las naves del astillero.
	var inteligentes := {"Crisol": "torreta_triple_inteligente", "Martillo": "torreta_doble_inteligente", "Ascua": "torreta_mediana_inteligente"}
	for d in FlotaJugador.naves():
		for a in d.asignaciones:
			if a.anclaje_id == "anc_torreta_01":
				a.modulo = load("res://datos/armas/forja/%s.tres" % inteligentes[d.casco.nombre])
	var e: Node = load("res://escenas/batalla_escaramuza.tscn").instantiate()
	arbol.root.add_child(e)
	var veces := [0]
	e.mapa.relieve.regenerado.connect(func(): veces[0] += 1)
	await arbol.process_frame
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
	_comprobar(e.nivel == 1, "con la dificultad elegida")
	var r: GeneradorRelieve = e.mapa.relieve.relieve
	var distintos := 0
	for i in r.abierto.size():
		var j := r.gemelo(i, true)
		if r.abierto[i] != r.abierto[j] or r.alturas[i] != r.alturas[j]:
			distintos += 1
	_comprobar(distintos == 0 and e.mapa.relieve.avisos.is_empty(), "el relieve es igual para los dos bandos (%d puntos distintos) %s" % [distintos, e.mapa.relieve.avisos])
	await arbol.create_timer(0.6).timeout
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
	await arbol.process_frame
	_comprobar(not e.mapa.relieve.es_navegable(roca) and cuenta.call(e.enemigos()) == [1, 1, 2], "y al repetir vuelve a estar entera, con las mismas flotas")
	e.arca.recibir_dano(10000.0)
	e._revisar_final()
	_comprobar(e.terminada and _textos(e.hud._final).contains("Victoria"), "hundir el Crisol enemigo es victoria")
	e.queue_free()
	await arbol.process_frame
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
	arbol.root.add_child(e)
	await arbol.process_frame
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
		await arbol.physics_frame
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
	await arbol.process_frame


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
	await arbol.process_frame
	var mal: Array = AjustesEditor.naves.filter(func(n): return not p.puede_ponerse(n.diseno, n.posicion, n))
	_comprobar(AjustesEditor.naves.size() == 6 and mal.is_empty() and not p.empezar.disabled, "abre con una nave de cada clase por bando, todas en sitio libre %s" % [mal.map(func(n): return n.posicion)])
	p.vaciar(1)
	_comprobar(AjustesEditor.de_bando(1).is_empty() and AjustesEditor.de_bando(0).size() == 3 and p.empezar.disabled, "sin enemigas no se puede empezar")
	var sitio := Vector3(-760, 0, 160)
	_comprobar(p.poner(FlotaJugador.ASCUA, 1, sitio, 1.0) and not p.poner(FlotaJugador.ASCUA, 1, sitio, 1.0), "se pone un Ascua enemiga, y otra encima no cabe")
	_comprobar(not p.poner(FlotaJugador.ASCUA, 1, Vector3(99999, 0, 0), 1.0), "ni fuera del mapa")
	_comprobar(p.poner(FlotaJugador.MARTILLO, 1, sitio + Vector3(0, 0, -120), 2.0) and not p.empezar.disabled, "con otra más ya se puede empezar")
	# Con el ratón: poner arrastrando, mover y quitar.
	var agua := func(lugar: Vector3) -> Vector2: return p.camara.unproject_position(lugar + Vector3(0, p.PLANO, 0))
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
	await arbol.process_frame

	AjustesEditor.dificultad = 0
	var e: Node = load("res://escenas/batalla_editor.tscn").instantiate()
	arbol.root.add_child(e)
	await arbol.process_frame
	e.set_process(false)
	var en_su_sitio := func(naves: Array, bando: int) -> bool:
		var colocadas := AjustesEditor.de_bando(bando)
		return naves.size() == colocadas.size() and range(naves.size()).all(func(i: int) -> bool:
			return ArmamentoNave.de(naves[i]).diseno.casco == colocadas[i].diseno.casco and MotorNave.distancia_plana(naves[i].global_position, colocadas[i].posicion) < 1.0 and is_equal_approx(naves[i].rotation.y, colocadas[i].rumbo))
	var propias := func() -> Array: return e.motores.map(func(m): return m.nave)
	var rivales := func() -> Array: return e.objetivos().map(func(a): return a.nave)
	_comprobar(en_su_sitio.call(propias.call(), 0) and en_su_sitio.call(rivales.call(), 1) and e.nivel == 0, "la batalla empieza con cada nave donde se puso y la dificultad elegida")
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
	await arbol.process_frame
	_comprobar(e.enemigos().size() == 2 and en_su_sitio.call(propias.call(), 0) and en_su_sitio.call(rivales.call(), 1), "y repetir las devuelve todas a su sitio")
	e.queue_free()
	await arbol.process_frame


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
	await arbol.process_frame
	for bando in 2:
		var botones: Array = p._ui.find_children("*", "Button", true, false).filter(func(b): return b.text in nombres)
		_comprobar(botones.size() == 6 - 3 * bando, "botones de Hadal sin usar: %d" % botones.size())
		for i in hadal.size():
			_comprobar(p.poner(hadal[i], bando, AjustesEditor.sitio_inicial(bando, i), AjustesEditor.rumbo_inicial(bando)), "%s se coloca en el bando %d" % [nombres[i], bando])
	pantalla.queue_free()
	await arbol.process_frame

	AjustesEditor.dificultad = 0
	var e: Node = load("res://escenas/batalla_editor.tscn").instantiate()
	arbol.root.add_child(e)
	await arbol.process_frame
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
	await arbol.process_frame


## La IA estándar: oye con las reglas del jugador y pasa por sus cuatro estados.
func _prueba_ia_flota() -> void:
	print("IA estándar")
	RocaBatalla.mapa = null
	var ascua: DisenoNave = load("res://datos/cascos/forja/diseno_ascua.tres")
	var nueva := func(pos: Vector3, bando: int) -> MotorNave:
		var n: Node3D = ascua.casco.modelo.instantiate()
		arbol.root.add_child(n)
		n.global_position = pos
		ArmamentoNave.montar(n, ascua, bando).set_physics_process(false)
		var m := MotorNave.montar(n, ascua.casco)
		m.set_physics_process(false)
		return m
	# Lejos de lo que dejan las otras pruebas.
	var o := Vector3(20000, 30, 0)
	var lista: Array[MotorNave] = [nueva.call(o, 1), nueva.call(o + Vector3(80, 0, 0), 1)]
	var mia: MotorNave = nueva.call(o + Vector3(1200, 0, 0), 0)
	await arbol.process_frame
	var oidos := OidosBando.new()
	oidos.perfil = load("res://datos/dificultad/abisal.tres")
	oidos.set_physics_process(false)
	arbol.root.add_child(oidos)
	var g := GrupoFlota.new()
	g.set_physics_process(false)
	arbol.root.add_child(g)
	g.formar(lista, FormacionFlota.Tipo.LINEA, 100.0)
	var ia := IaFlota.new()
	ia.grupo = g
	ia.oidos = oidos
	ia.puntos = [o] as Array[Vector3]
	ia.set_physics_process(false)
	arbol.root.add_child(ia)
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
	await arbol.process_frame
