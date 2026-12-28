## Atmósferas, relieve y mapas.
extends "res://pruebas/base_pruebas.gd"


func todas() -> void:
	_prueba_atmosferas()
	_prueba_relieve()
	_prueba_mapa_abismo()
	_prueba_roca_batalla()
	_prueba_fondo_abisal()
	_prueba_mapa_escaramuza()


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
	arbol.root.add_child(zona)
	_comprobar(is_equal_approx(zona.peso_en(Vector3(50, 0, 0)), 1.0), "una zona manda del todo dentro de su radio")
	var w := zona.peso_en(Vector3(150, 0, 0))
	_comprobar(w > 0.0 and w < 1.0, "y se difumina en el borde (%.2f)" % w)
	_comprobar(zona.peso_en(Vector3(250, 0, 0)) == 0.0, "y no cuenta fuera")
	zona.perfil = muerta
	var atm := Atmosfera.new()
	atm.perfil_base = llanura
	arbol.root.add_child(atm)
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
	arbol.root.add_child(mapa)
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
	arbol.root.add_child(mapa)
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
	arbol.root.add_child(oyente)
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
	arbol.root.add_child(mapa)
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
