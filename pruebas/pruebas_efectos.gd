## Efectos de las armas, explosiones, sonidos y luces.
extends "res://pruebas/base_pruebas.gd"


func todas() -> void:
	_prueba_efectos_armas()
	_prueba_generador_explosiones()
	await _prueba_sonidos()
	await _prueba_gestor_luces()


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
	arbol.root.add_child(raiz)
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
	arbol.root.add_child(cam)
	cam.global_position = Vector3(0, 0, 300)
	cam.make_current()
	var luces: Array[OmniLight3D] = []
	for i in 60:
		var l := OmniLight3D.new()
		l.omni_range = 300.0
		l.light_energy = 5.0 + i
		l.omni_attenuation = 1.0
		SistemaVision.luz_reveladora(l)
		arbol.root.add_child(l)
		luces.append(l)
	for i in 4:
		await arbol.process_frame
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
	await arbol.process_frame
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
	arbol.root.add_child(campo)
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
	# En su propio mundo: los emisores se comparten con cualquier estallido que quede vivo de otra prueba.
	var raiz := SubViewport.new()
	raiz.own_world_3d = true
	arbol.root.add_child(raiz)
	for i in 30:
		EfectosArmas.impacto(raiz, Vector3.ZERO, 8.0, Color.RED, 60.0, 0.9, Vector3.RIGHT)
		EfectosArmas.explosion(raiz, Vector3.ZERO, 20.0, Color.RED, 60.0, 0.9)
	await arbol.process_frame
	await arbol.process_frame
	var materiales := {}
	for m: MeshInstance3D in raiz.find_children("*", "MeshInstance3D", true, false):
		if m.get_parent() is ExplosionSubmarina or m.get_parent() is ImpactoCasco:
			materiales[m.material_override] = true
	_comprobar(materiales.size() <= 3, "los estallidos del mismo color comparten material (%d)" % materiales.size())
	var estallido := raiz.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is ExplosionSubmarina)[0] as ExplosionSubmarina
	estallido._process(1.0)
	await arbol.process_frame
	_comprobar(estallido.find_children("*", "OmniLight3D", true, false).is_empty() and not estallido.is_queued_for_deletion(),
		"la luz y el foco se van al apagarse, antes que la bola")
	var emisores := raiz.find_children("*", "GPUParticles3D", true, false)
	_comprobar(emisores.size() == 2, "60 estallidos comparten dos emisores (%d)" % emisores.size())
	var b: RafagasParticulas = RafagasParticulas._emisores[[raiz.find_world_3d().scenario, true]]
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
	arbol.root.add_child(escena)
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
	await arbol.physics_frame
	await arbol.process_frame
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
		arbol.root.add_child(mundo)
		var nave := Node3D.new()
		mundo.add_child(nave)
		SistemaVision.registrar(nave, bando)
		PingSonar.lanzar(nave)
		var voces := mundo.get_node_or_null("Sonidos")
		_comprobar((voces != null) == (bando == EfectosArmas.bando_jugador), "ping del bando %d: %s" % [bando, "suena" if voces else "callado"])
		mundo.free()
	await arbol.process_frame


func _prueba_generador_explosiones() -> void:
	print("Generador de explosiones")
	var raiz := Node3D.new()
	arbol.root.add_child(raiz)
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
