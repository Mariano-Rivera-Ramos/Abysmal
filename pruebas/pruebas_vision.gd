## Niebla de guerra, ping y rejilla espacial.
extends "res://pruebas/base_pruebas.gd"


func todas() -> void:
	_prueba_perfiles()
	await _prueba_niebla()
	await _prueba_ping()
	await _prueba_rejilla()


## Un barrido del sonar ya, sin esperar a que le toque.
func _barrer(v: SistemaVision) -> void:
	v._t_barrido = Percepcion.PERIODO_BARRIDO
	v._sonar(0.0)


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
	arbol.root.add_child(raiz)
	await arbol.process_frame
	var propia := Node3D.new()
	arbol.root.add_child(propia)
	propia.global_position = Vector3(-1300, 30, -650)
	SistemaVision.registrar(propia, 0)
	var enemiga := Node3D.new()
	arbol.root.add_child(enemiga)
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
	arbol.root.add_child(v)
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
	arbol.root.add_child(muro)
	muro.global_position = Vector3(-1300, 30, -500)
	muro.rotation.y = PI * 0.5
	var arm_muro := ArmamentoNave.montar(muro, ascua, 1)
	arm_muro.set_physics_process(false)
	v._calcular(1.0)
	_comprobar(v.visibilidad_en(detras) < 0.1, "Staff: detrás de una nave enemiga no se ve")
	_comprobar(v._muestra(muro) > 0.9, "pero la nave que tapa sí se ve")
	_comprobar(v.visibilidad_en(Vector3(-1450, 0, -500)) > 0.9, "y a su lado también")
	_comprobar(Percepcion.casco_tapa(arm_muro, propia.global_position, detras), "la IA usa la misma regla: el casco corta la línea")
	_comprobar(not Percepcion.casco_tapa(arm_muro, propia.global_position, Vector3(-1500, 0, -500)), "y no corta la que pasa de largo")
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
	arbol.root.add_child(luz)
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
	_barrer(v)
	_comprobar(v.contactos.is_empty(), "sonar: una nave quieta y callada no se oye")
	# La cresta oeste queda en medio: a 900 m la roca amortigua el ruido.
	ReglasPartida.actual.roca_amortigua_sonar = true
	enemiga.global_position += Vector3(0, 0, 30)
	_barrer(v)
	_comprobar(v.contactos.is_empty(), "sonar: tras la cresta, a 900 m, la roca tapa a la que se mueve")
	ReglasPartida.actual.roca_amortigua_sonar = false
	enemiga.global_position += Vector3(0, 0, 30)
	_barrer(v)
	ReglasPartida.actual.roca_amortigua_sonar = true
	_comprobar(v.contactos.size() == 1, "sonar: si la roca no amortigua, a 900 m se la oye a través (%d)" % v.contactos.size())
	v.contactos.clear()
	# Más cerca (650 m) se oye aunque haya roca en medio.
	enemiga.global_position = Vector3(-650, 30, -650)
	v._pos_previa[enemiga] = enemiga.global_position
	for k in 3:
		ReglasPartida.actual.roca_amortigua_sonar = k == 2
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
		v._t_barrido = Percepcion.PERIODO_BARRIDO - 0.01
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
	arbol.root.add_child(tor)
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
	tor.global_position = propia.global_position + Vector3(0, 0, Percepcion.ALCANCE_ESCUCHA + 200.0)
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
	await arbol.process_frame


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
		arbol.root.add_child(n)
		n.global_position = o + Vector3(x, 0, 0)
		ArmamentoNave.montar(n, d, bando).set_physics_process(false)
		return n
	var mia: Node3D = nueva.call(ascua, 0.0, 0)
	var cerca: Node3D = nueva.call(martillo, 1200.0, 1)
	var lejos: Node3D = nueva.call(martillo, 2000.0, 1)
	await arbol.process_frame
	var abisal: PerfilDificultad = load("res://datos/dificultad/abisal.tres")
	var v := SistemaVision.new()
	v.perfil = abisal
	v.zona = Rect2(o.x - 2500, -2500, 5000, 5000)
	v.set_process(false)
	arbol.root.add_child(v)
	var oidos := OidosBando.new()
	oidos.perfil = abisal
	oidos.set_physics_process(false)
	arbol.root.add_child(oidos)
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
	var salio := p.origen
	mia.global_position += Vector3(0, 0, 300)
	correr.call(p)
	_comprobar(v.contactos.is_empty() and oidos.rastros().size() == 1, "a 2.000 m se delata ante quien no ve")
	_comprobar(oidos.rastros().size() == 1 and oidos.rastros()[0].posicion == salio, "y la IA sabe de dónde salió la onda, no dónde está ahora")
	mia.global_position -= Vector3(0, 0, 300)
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
	_prueba_misma_regla(v, oidos, mia, lejos)
	for n in [p, v, oidos, mia, cerca, lejos]:
		n.queue_free()
	await arbol.process_frame
	# Roca por medio, en el mapa: la cresta oeste, como en la prueba de niebla.
	var mapa: MapaAbismo = load("res://escenas/mapas/mapa_prueba.tscn").instantiate().get_node("Relieve")
	var raiz: Node = mapa.get_parent()
	arbol.root.add_child(raiz)
	await arbol.process_frame
	var a := Node3D.new()
	arbol.root.add_child(a)
	a.global_position = Vector3(-1300, 30, -650)
	SistemaVision.registrar(a, 0)
	var b := Node3D.new()
	arbol.root.add_child(b)
	b.global_position = Vector3(-400, 30, -650)
	SistemaVision.registrar(b, 1)
	v = SistemaVision.new()
	v.perfil = abisal
	v.mapa = mapa
	v.set_process(false)
	arbol.root.add_child(v)
	p = PingSonar.lanzar(a)
	correr.call(p)
	_comprobar(not v.identificadas.has(b) and v.contactos.is_empty(), "el ping no atraviesa la cresta")
	_comprobar(p.oido_por.has(1), "pero a 900 m se oye a través de ella")
	for n in [p, v, a, b, raiz]:
		n.queue_free()
	await arbol.process_frame


## El sonar del jugador y el de la IA captan lo mismo (quietas las dos, a 900 m): a la que
## dispara o carga la superarma, no a la que tiene una explosión al lado.
func _prueba_misma_regla(v: SistemaVision, oidos: OidosBando, mia: Node3D, suya: Node3D) -> void:
	var se_captan := func() -> Array:
		oidos._rastros.clear()
		v.contactos.clear()
		_barrer(v)
		oidos._escuchar()
		return [v.contactos.size(), oidos.rastros().size()]
	v._actualizar_enemigos(0.1)
	se_captan.call()
	for n: Node3D in [mia, suya]:
		SistemaVision.destello_revelador(n.global_position, 60.0, 5.0)
	v._calcular(0.1)
	_comprobar(se_captan.call() == [0, 0], "una explosión al lado de una nave callada no la mete en el sonar de nadie")
	SistemaVision._destellos.clear()
	var armas: Array[ArmamentoNave] = [ArmamentoNave.de(mia), ArmamentoNave.de(suya)]
	for arm in armas:
		arm._lanzar_torpedo(arm.tubos[0])
	for t in arbol.get_nodes_in_group(Torpedo.GRUPO):
		t.free()
	_comprobar(se_captan.call() == [1, 1], "lanzar un torpedo la delata, sea de quien sea")
	for arm in armas:
		arm.segundos_sin_disparar = Percepcion.PERIODO_BARRIDO
	_comprobar(se_captan.call() == [0, 0], "y al barrido siguiente ya no")
	for arm in armas:
		arm.estado_aliento = ArmamentoNave.EstadoAliento.CARGANDO
	_comprobar(se_captan.call() == [1, 1], "cargar la superarma también la delata")


func _prueba_rejilla() -> void:
	print("Rejilla de vecinos")
	RejillaEspacial.vaciar()
	var semilla := RandomNumberGenerator.new()
	semilla.seed = 7
	var cosas: Array[Node3D] = []
	for i in 300:
		var n := Node3D.new()
		arbol.root.add_child(n)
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
	arbol.root.add_child(padre)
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
	await arbol.process_frame
	_comprobar(RejillaEspacial.cantidad() == 0, "y la rejilla queda vacía")
