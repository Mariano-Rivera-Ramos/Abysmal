## Astillero, módulos y la flota guardada.
extends "res://pruebas/base_pruebas.gd"


func todas() -> void:
	await _prueba_astillero()
	_prueba_modulos_en_batalla()
	await _prueba_flota_jugador()


func _prueba_astillero() -> void:
	print("Astillero")
	var cat: CatalogoModulos = load("res://datos/astillero/catalogo_forja.tres")
	_comprobar(cat.modulos.size() >= 20, "el catálogo de la Forja tiene %d módulos" % cat.modulos.size())
	var sin_hueco := cat.modulos.filter(func(m): return m.hueco() < 0)
	_comprobar(sin_hueco.is_empty(), "todos los módulos van en un hueco")
	for n in ["ascua", "martillo", "crisol"]:
		var d: DisenoNave = load("res://datos/cascos/forja/diseno_%s.tres" % n)
		var usada := d.energia_usada()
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
	arbol.root.add_child(escena)
	await arbol.process_frame
	escena._mostrar_nave(1)
	var d: DisenoNave = escena._diseno()
	var antes: float = d.energia_usada()
	var minas: ModuloDef = load("res://datos/modulos/forja/minas.tres")
	for h in escena._huecos:
		if h.tipo == Tipos.Hueco.UTIL_TRASERA:
			d.montar(h.ids[0], minas, FlotaJugador.GEMA)
			break
	_comprobar(is_equal_approx(d.energia_usada(), antes + 15.0), "montar minas en el Martillo gasta 15 de energía")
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
				var municiones: Array = h.opciones(escena._diseno().casco, escena._catalogo()).map(func(m: ModuloDef) -> String: return m.nombre_en_ficha())
				_comprobar(municiones == ["Munición normal", "Munición inteligente"], "%s · %s elige munición: %s" % [escena._diseno().nombre, h.titulo, municiones])
		for nivel in [1, 2, 3]:
			escena._fijar_tecnologia(nivel)
			for h in escena._huecos:
				await escena._abrir_ficha(h)
				await arbol.process_frame
				await arbol.process_frame
				abiertas += 1
				for o: Control in escena._ficha.lista.get_children():
					if o is Button and o.size.y < (o.get_child(0) as Control).get_combined_minimum_size().y - 0.5:
						cortadas.append("%s · %s" % [escena._diseno().nombre, h.titulo])
				escena._ficha.cerrar()
	_comprobar(abiertas > 0 and cortadas.is_empty(), "las %d fichas se abren y sus textos caben enteros %s" % [abiertas, cortadas])
	escena._mostrar_nave(1)
	escena.botones_faccion[&"hadal"].pressed.emit()
	await arbol.process_frame
	_comprobar(FlotaJugador.faccion == &"hadal" and escena._diseno().casco.nombre == "Sepulcro", "el botón de Hadal cambia la facción y enseña la misma clase (%s)" % escena._diseno().casco.nombre)
	_comprobar(escena.botones_faccion[&"hadal"].button_pressed and not escena.botones_faccion[&"forja"].button_pressed, "solo el botón de la facción elegida queda marcado")
	_comprobar(escena._clases.get_child_count() == 3 and escena.botones_nave[1].button_pressed, "abajo salen sus tres clases, con la suya marcada")
	for i in escena._flota.size():
		escena._mostrar_nave(i)
		var torretas: Array = escena._huecos.filter(func(h): return h.tipo == Tipos.Hueco.TORRETA)
		_comprobar(torretas.all(func(h): return h.opciones(escena._diseno().casco, escena._catalogo()).map(func(m): return m.nombre_en_ficha()) == ["Flak"]), "%s lleva flak y no láser" % escena._diseno().nombre)
		_comprobar(escena._diseno().energia_usada() <= escena._diseno().casco.potencia_nucleo, "%s de serie cabe en su núcleo" % escena._diseno().nombre)
	escena.botones_faccion[&"forja"].pressed.emit()
	_comprobar(FlotaJugador.faccion == &"forja" and escena._diseno().casco.nombre == "Ascua", "y se puede volver a la Forja")
	escena.queue_free()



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
	var normal := Percepcion.distancia_escucha(lejos, donde, 1500.0)
	_comprobar(normal > 1500.0, "a 1.800 m no se oye un motor de serie")
	var fino := _montar_nave(_martillo_con({"anc_sensor_01": "sonar_oido_fino", "anc_motor_01": "motor_ligero"}), Vector3(4600, 0, 0), 0)
	_comprobar(Percepcion.distancia_escucha(lejos, donde, 1500.0, PackedFloat32Array([Percepcion.oido_de(fino.nave)])) <= 1500.0, "y con el oído fino se oye el de serie")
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


## Lo que se monta en el astillero se guarda y llega a las dos batallas.
func _prueba_flota_jugador() -> void:
	print("Del astillero a las batallas")
	_comprobar(FlotaJugador.naves().map(func(x): return x.nombre) == ["Crisol", "Martillo", "Ascua"], "hay un diseño por clase")
	var astillero: Node = load("res://escenas/astillero.tscn").instantiate()
	arbol.root.add_child(astillero)
	await arbol.process_frame
	astillero._mostrar_nave(1)
	astillero._fijar_tecnologia(2)
	var transmision: ModuloDef = load("res://datos/modulos/forja/transmision_mejorada.tres")
	for h in astillero._huecos:
		if h.tipo == Tipos.Hueco.MOTOR:
			astillero._elegir(h, transmision)
		elif h.tipo == Tipos.Hueco.DEFENSA:
			astillero._elegir(h, null)
	await arbol.process_frame
	_comprobar(astillero._sub_nave.text.contains("30 m/s"), "la ficha enseña la velocidad nueva")
	var sin_defensas := func(x: DisenoNave) -> bool: return not x.asignaciones.any(func(a): return a.anclaje_id.begins_with("anc_antiprox"))
	astillero._mostrar_nave(2)
	astillero._mostrar_nave(1)
	_comprobar(sin_defensas.call(astillero._diseno()), "una defensa que se deja vacía sigue vacía al volver a mirar la nave")
	_comprobar(FlotaJugador.naves().all(func(x): return x.modulo_en("anc_sensor_01") != null), "ninguna nave se queda sin sonar")
	astillero._de_fabrica()
	_comprobar(not sin_defensas.call(astillero._diseno()) and astillero._diseno().modulo_en("anc_sensor_01") != null, "de fábrica le devuelve las defensas y conserva el sonar")
	for h in astillero._huecos:
		if h.tipo == Tipos.Hueco.MOTOR:
			astillero._elegir(h, transmision)
		elif h.tipo == Tipos.Hueco.DEFENSA:
			astillero._elegir(h, null)
	astillero.queue_free()
	await arbol.process_frame
	# Como al cerrar el juego y volver a abrirlo.
	FlotaJugador.ruta = FlotaJugador.ruta
	var d := FlotaJugador.naves()[1]
	_comprobar(d.asignaciones.any(func(a): return a.modulo == transmision) and sin_defensas.call(d), "al volver a abrir sigue con la transmisión mejorada y sin defensas")
	_comprobar(not FlotaJugador.naves()[2].asignaciones.any(func(a): return a.modulo == transmision), "y la Ascua, de fábrica")
	for escena in ["batalla_ataque", "batalla_defensa"]:
		var e: Node = load("res://escenas/%s.tscn" % escena).instantiate()
		arbol.root.add_child(e)
		await arbol.process_frame
		e.set_process(false)
		var tuyos: Array = e.motores.filter(func(m: MotorNave) -> bool: return ArmamentoNave.de(m.nave).diseno.casco.nombre == "Martillo")
		_comprobar(tuyos.size() == 3 and tuyos.all(func(m: MotorNave) -> bool: return is_equal_approx(m.velocidad_max, 30.0) and ArmamentoNave.de(m.nave).antiprox.is_empty()), "%s: tus tres Martillos van a 30 m/s y sin antiproximidad" % escena)
		_comprobar(e.enemigas.filter(func(m: MotorNave) -> bool: return ArmamentoNave.de(m.nave).diseno.casco.nombre == "Martillo").all(func(m: MotorNave) -> bool: return is_equal_approx(m.velocidad_max, 25.0)), "%s: los Martillos enemigos siguen de fábrica" % escena)
		e.queue_free()
		await arbol.process_frame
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
	for id in ["anc_motor_01", "anc_torreta_01", "anc_torreta_02"]:
		leidos[id] = FlotaJugador.naves()[1].modulo_en(id).nombre
	_comprobar(sin_defensas.call(FlotaJugador.naves()[1]) and leidos == {"anc_motor_01": transmision.nombre, "anc_torreta_01": "Torreta doble de ráfagas", "anc_torreta_02": "Torreta doble de ráfagas"}, "de una flota guardada antes vale la primera de cada clase, con sus cañones de serie %s" % leidos)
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
	_comprobar(FlotaJugador.naves().size() == 3 and sin_defensas.call(FlotaJugador.naves()[0]) and FlotaJugador.naves()[0].modulo_en("anc_torreta_01").nombre == "Torreta triple de ráfagas", "un módulo guardado que ya no existe vuelve al de serie")
	# Guardada cuando el Martillo tenía dos tubos: los nuevos llevan lo de su lado.
	var guiado := "res://datos/modulos/forja/torpedo_guiado.tres"
	vieja = FileAccess.open(FlotaJugador.ruta, FileAccess.WRITE)
	vieja.store_string(JSON.stringify([{"casco": martillo, "modulos": {"anc_tubo_01": guiado, "anc_tubo_02": "res://datos/armas/forja/tubo_torpedos.tres"}}]))
	vieja.close()
	FlotaJugador.ruta = FlotaJugador.ruta
	leidos = _guardado(1, "anc_tubo")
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
		leidos = _guardado(0, "anc_antiprox")
		_comprobar(leidos == esperado, "un Crisol guardado con 10 antiproximidad no las mezcla, %s %s" % [vez, leidos])
		FlotaJugador.guardar()
	# En el Martillo, los números de antes (6) y los de ahora se pisan; aquí, en el formato más antiguo.
	vieja = FileAccess.open(FlotaJugador.ruta, FileAccess.WRITE)
	vieja.store_string(JSON.stringify([{"casco": martillo, "modulos": {"anc_antiprox_02": doble, "anc_antiprox_03": chispas, "anc_antiprox_04": doble, "anc_antiprox_05": chispas}}]))
	vieja.close()
	FlotaJugador.ruta = FlotaJugador.ruta
	leidos = _guardado(1, "anc_antiprox")
	_comprobar(leidos == {"anc_antiprox_01": doble, "anc_antiprox_02": chispas, "anc_antiprox_03": chispas}, "un Martillo guardado con 6 antiproximidad no las mezcla %s" % [leidos])
	_borrar_flota_de_prueba()
	FlotaJugador.ruta = FlotaJugador.ruta


## Hueco -> archivo del módulo en la nave `i` del jugador, solo los que empiezan por `prefijo`.
func _guardado(i: int, prefijo: String) -> Dictionary:
	var leidos := {}
	for a in FlotaJugador.naves()[i].asignaciones:
		if a.anclaje_id.begins_with(prefijo):
			leidos[a.anclaje_id] = a.modulo.resource_path
	return leidos
