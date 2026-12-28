## Modelos 3D de las naves: medidas, anclajes, gemas y zonas.
extends "res://pruebas/base_pruebas.gd"


func todas() -> void:
	_prueba_procesador_modelo()
	_prueba_prefijos_forja()
	_prueba_modelo_ascua()
	_prueba_modelo_martillo()
	_prueba_modelo_crisol()
	_prueba_puntos_gema()
	_prueba_modelos_hadal()
	_prueba_zonas_forja()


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
