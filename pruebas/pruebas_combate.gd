## Armas, puntería, daño y hundimiento.
extends "res://pruebas/base_pruebas.gd"


func todas() -> void:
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
	_prueba_bengala()
	await _prueba_punto_impacto()
	_prueba_flak()
	_prueba_torpedos_de_modulo()
	await _prueba_hundimiento()


## Sin casco la nave cae al fondo, se queda ahí y deja de contar.
func _prueba_hundimiento() -> void:
	print("Hundimiento")
	var e: Node = load("res://escenas/prueba_ui_batalla.tscn").instantiate()
	arbol.root.add_child(e)
	await arbol.process_frame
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
	await arbol.process_frame
	await arbol.process_frame
	_comprobar(arbol.get_nodes_in_group(Hundimiento.GRUPO).is_empty() and e.motores.size() == cuantas and not e.arca.esta_hundida and is_instance_valid(e.martillo_enemigo), "al reiniciar no quedan pecios y vuelven todas")
	e.queue_free()
	await arbol.process_frame


func _prueba_bengala() -> void:
	print("Bengala y su brasa")
	var raiz := Node3D.new()
	arbol.root.add_child(raiz)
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


func _prueba_punto_impacto() -> void:
	print("Punto de impacto sobre el casco")
	var d: DisenoNave = load("res://datos/cascos/forja/diseno_martillo.tres")
	var n: Node3D = d.casco.modelo.instantiate()
	arbol.root.add_child(n)
	var arm := ArmamentoNave.montar(n, d, 1)
	await arbol.physics_frame
	await arbol.physics_frame
	# Disparo de frente a la proa y de costado, desde lejos.
	var casos := [[Vector3(0, 0, -400), Vector3(0, 0, 400)], [Vector3(400, 0, 0), Vector3(-400, 0, 0)], [Vector3(300, 0, -300), Vector3(-300, 0, 300)]]
	var sobre_malla := true
	var mas_cerca := true
	for c in casos:
		var g := ArmamentoNave.choque_segmento(arbol, c[0], c[1], null, 0)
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


## El blindaje depende de la zona golpeada y solo existe desde Staff.
func _prueba_blindaje() -> void:
	print("Blindaje por zonas")
	var perfiles := ["couch_general", "comandante", "abisal"].map(func(x): return (load("res://datos/dificultad/%s.tres" % x) as PerfilDificultad).blindaje_por_zonas)
	_comprobar(perfiles == [false, true, true], "activo en Staff y Línea, no en Armchair")
	var antes := ReglasPartida.actual.blindaje_por_zonas
	ReglasPartida.actual.blindaje_por_zonas = true
	for nombre in ["ascua", "martillo", "crisol"]:
		var d := DisenoNave.new()
		d.casco = load("res://datos/cascos/forja/%s.tres" % nombre)
		var nave := d.casco.modelo.instantiate() as Node3D
		arbol.root.add_child(nave)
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
		ReglasPartida.actual.blindaje_por_zonas = false
		_comprobar(arm.blindaje_en(t * golpes.proa) == 0.0, "%s: en Armchair no hay blindaje" % nombre)
		ReglasPartida.actual.blindaje_por_zonas = true
		var t0 := Time.get_ticks_usec()
		for i in 10000:
			arm.blindaje_en(t * golpes.proa)
		var us := (Time.get_ticks_usec() - t0) / 10000.0
		_comprobar(us < 200.0, "%s: buscar la zona cuesta %.1f microsegundos por impacto" % [nombre, us],
			"ArmamentoNave.zona_golpeada recorre de más; comprobar menos impactos no lo arregla")
		nave.free()
	ReglasPartida.actual.blindaje_por_zonas = antes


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
	arbol.root.add_child(d)
	var boca := Vector3(500, 20, -300)
	d.global_position = boca
	await arbol.physics_frame
	await arbol.physics_frame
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
		arbol.root.add_child(n)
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
		await arbol.physics_frame
		var hay := tirador.aliado_en_trayectoria(doble, boca, Vector3(0, 0, -800) if c[0].z < -650 else blanco) != null
		_comprobar(hay == c[2], c[3])
	ReglasPartida.actual.fuego_amigo = false
	naves[1].global_position = Vector3(0, 0, -120)
	otra.bando = 0
	await arbol.physics_frame
	_comprobar(tirador.aliado_en_trayectoria(doble, boca, blanco) != null, "sin fuego amigo (fácil) se comprueba igual")
	ReglasPartida.actual.fuego_amigo = true
	for n in naves:
		n.queue_free()


## El rayo del Aliento: pega al llegar, se para en lo primero que toca, pierde
## fuerza con la distancia y, si no topa con nada, se deshace sin estallar.
func _prueba_aliento() -> void:
	print("Aliento de Batis")
	# Aquí se mide el daño: los blancos tienen que aguantarlo.
	ReglasPartida.actual.naves_hundibles = false
	RocaBatalla.mapa = null
	var d: DisenoNave = load("res://datos/cascos/forja/diseno_crisol.tres")
	# En su propia escena: con ella se van también las ráfagas de partículas.
	var escena := Node3D.new()
	arbol.root.add_child(escena)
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
	ReglasPartida.actual.fuego_amigo = false
	arms[1].bando = 0
	var aliada := await _disparo_aliento(arms, def)
	_comprobar(aliada.dano[0] == 0.0 and aliada.dano[1] > 0.0, "sin fuego amigo pasa de largo a la aliada")
	ReglasPartida.actual.fuego_amigo = true
	arms[1].bando = 1
	naves[1].global_position = Vector3(3000, 0, 0)
	naves[2].global_position = Vector3(0, 0, -def.alcance_max - 400.0)
	var vacio := await _disparo_aliento(arms, def)
	_comprobar(not vacio.choco and vacio.dano == [0.0, 0.0], "si no topa con nada no estalla ni daña")
	_comprobar(RayoAliento.grosor_a(0.0, 100.0) == 1.0 and RayoAliento.grosor_a(100.0, 100.0) == 0.0, "se estrecha hasta quedar en nada")
	ReglasPartida.actual.naves_hundibles = true
	escena.queue_free()
	await arbol.process_frame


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
	arbol.root.add_child(tor)
	tor.set_physics_process(false)
	tor.global_position = arca._aliento.anc.global_position + Vector3(0, 0, -200)
	ReglasPartida.actual.fuego_amigo = false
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
	ReglasPartida.actual.fuego_amigo = true
	await _pulso_apagavelas(arca, def)
	_comprobar(aliada.sin_energia(), "con fuego amigo también apaga a la aliada")
	for a in todas:
		a.nave.free()


## Lanza el pulso y lo lleva a mano hasta que acaba.
func _pulso_apagavelas(arca: ArmamentoNave, def: ApagavelasDef) -> void:
	for i in 2:
		await arbol.physics_frame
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
		await arbol.physics_frame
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
	arbol.root.add_child(n)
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
	arbol.root.add_child(n)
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
	arbol.root.add_child(n)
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
		arbol.root.add_child(n)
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
		await arbol.process_frame
	var a: MotorNave = nueva.call("ascua", o, 0)
	var arm_a := ArmamentoNave.de(a.nave)
	a.ir_a(o, 0.0)
	arm_a.objetivo = blanco.nave
	arm_a.fuego_libre = true
	girar.call(a, 5.0)
	_comprobar(not arm_a.se_angula and absf(grados.call(a)) < 1.0, "el Ascua, con una sola torreta, sigue de proa")
	a.nave.queue_free()
	blanco.nave.queue_free()
	await arbol.process_frame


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
	var con_zonas := ReglasPartida.actual.blindaje_por_zonas
	ReglasPartida.actual.blindaje_por_zonas = false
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
	arbol.root.add_child(mundo)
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
	ReglasPartida.actual.blindaje_por_zonas = con_zonas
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
	var con_blindaje := ReglasPartida.actual.blindaje_por_zonas
	ReglasPartida.actual.blindaje_por_zonas = true
	var proa := arm.nave.global_transform * Vector3(arm.caja.get_center().x, arm.caja.get_center().y, arm.caja.position.z)
	arm._herir(arm.nave, 40.0, 0.0, "", proa)
	var normal := arm.dano_recibido
	arm.dano_recibido = 0.0
	arm._herir(arm.nave, 40.0, 0.0, "", proa, false, true)
	_comprobar(normal < 40.0 and is_equal_approx(arm.dano_recibido, 40.0), "el que atraviesa el blindaje pega entero: 40 en vez de %.0f" % normal)
	ReglasPartida.actual.blindaje_por_zonas = con_blindaje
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
		arbol.root.add_child(t)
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
