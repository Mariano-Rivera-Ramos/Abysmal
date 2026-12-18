## Pruebas de los datos base. Uso:
## godot --headless --path . -s res://pruebas/ejecutar_pruebas.gd
extends SceneTree

var _fallos := 0
var _total := 0


func _initialize() -> void:
	# Esperar un fotograma: antes, los nodos añadidos a root no están en el árbol.
	await process_frame
	_prueba_diseno_valido()
	_prueba_diseno_invalido()
	_prueba_firma_por_estado()
	_prueba_eco_y_amortiguacion()
	_prueba_caida_con_distancia()
	_prueba_procesador_modelo()
	_prueba_perfiles()
	_prueba_atmosferas()
	_prueba_relieve()
	_prueba_mapa_abismo()
	print("\n%d de %d comprobaciones pasaron." % [_total - _fallos, _total])
	quit(1 if _fallos > 0 else 0)


func _comprobar(condicion: bool, descripcion: String) -> void:
	_total += 1
	if condicion:
		print("  ok   ", descripcion)
	else:
		_fallos += 1
		print("  FALLA ", descripcion)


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
	_comprobar(couch.vision == Tipos.Vision.NIEBLA_CLASICA and not couch.ping_delata, "Couch General: niebla clásica y sin castigo por ping")
	_comprobar(abisal.vision == Tipos.Vision.CASI_NULA and abisal.criaturas_reaccionan_al_ruido, "Abisal: visión casi nula y todos los sistemas activos")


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
	var mapa := MapaAbismo.new()
	mapa.tamano = Vector2(1200, 1200)
	mapa.resolucion = 10.0
	var t := TallaTrinchera.new()
	t.ancho = 200.0
	t.irregularidad = 0.0
	var c := Curve3D.new()
	c.add_point(Vector3(-600, 0, 0))
	c.add_point(Vector3(600, 0, 0))
	t.curve = c
	var cuello := Curve.new()
	cuello.add_point(Vector2(0.0, 1.0))
	cuello.add_point(Vector2(0.5, 0.3))
	cuello.add_point(Vector2(1.0, 1.0))
	t.perfil_ancho = cuello
	mapa.add_child(t)
	var llanura := TallaLlanura.new()
	llanura.radio = 150.0
	llanura.irregularidad = 0.0
	llanura.position = Vector3(0, 0, 400)
	mapa.add_child(llanura)
	root.add_child(mapa)
	_comprobar(mapa.relieve != null and mapa.get_child_count(true) > mapa.get_child_count(), "genera el relieve al entrar en la escena")
	_comprobar(mapa.es_navegable(Vector3(-450, 0, 80)), "se navega por el ancho completo de la trinchera")
	_comprobar(not mapa.es_navegable(Vector3(0, 0, 80)), "el cuello de botella estrecha el paso")
	_comprobar(mapa.es_navegable(Vector3(0, 0, 0)), "pero el centro del cuello sigue abierto")
	_comprobar(mapa.es_navegable(Vector3(0, 0, 400)) and not mapa.es_navegable(Vector3(0, 0, 220)), "la llanura abre su propio hueco")
	mapa.position = Vector3(1000, 0, 0)
	mapa.regenerar()
	_comprobar(mapa.es_navegable(Vector3(1000, 0, 0)), "las consultas siguen al mapa cuando se mueve")
	_comprobar(mapa.ultima_duracion_ms < 5000, "regenerar es rápido (%d ms)" % mapa.ultima_duracion_ms)
	mapa.free()
