## Marcha de las naves y formaciones de la flota.
extends "res://pruebas/base_pruebas.gd"


func todas() -> void:
	_prueba_formaciones()
	_prueba_crisol_con_chicas()
	_prueba_despegue()
	_prueba_puesto_de_camino()
	_prueba_ordenes_seguidas_y_recodo()
	await _prueba_movimiento()
	_prueba_descarte_de_naves()


## Ancho y largo de los modelos de la Forja (m), para las pruebas sin modelo.
const MEDIDAS_NAVES := {"crisol": Vector2(41, 196), "martillo": Vector2(18.5, 67), "ascua": Vector2(5, 16)}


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
	arbol.root.add_child(n)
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
		arbol.root.add_child(g)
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
		_comprobar(pasa < 40.0, "desde %s, un Martillo rodea al Crisol antes de 40 s (%.0f s)" % [caso[0], pasa], "si duda entre los dos lados: EsquiveNave._contorno")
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
	arbol.root.add_child(mapa)
	var pared := 0.0
	while mapa.es_navegable(Vector3(0, 0, pared - 1.0)):
		pared -= 1.0
	for grados: float in [-60.0, -30.0, 0.0, 30.0, 60.0]:
		var m := _nave_de_medidas("martillo", Vector3.ZERO)
		m.mapa = mapa
		m.nave.rotation.y = deg_to_rad(grados)
		while m.libre(m.nave.global_position + m.proa() * (m.largo * 0.5 + 1.0)):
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
	arbol.root.add_child(mapa)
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
			retrocede = minf(retrocede, m.velocidad * m.sentido)
		quieta = 0.0 if absf(m.velocidad) > 0.1 else quieta + 1.0 / 30.0
		peor_quieta = maxf(peor_quieta, quieta)
		t += 1.0 / 30.0
	_comprobar(retrocede < -0.1, "donde no cabe el giro se atasca y retrocede (%.1f m/s)" % retrocede)
	_comprobar(t < 120.0 and peor_quieta < 5.0, "y con las dos puntas en la roca sale de popa sin quedarse parada (%.0f s, %.1f s quieta como mucho)" % [t, peor_quieta])
	# Una orden nueva no arrastra el despegue de la anterior.
	m._despegue = MotorNave.DESPEGUE_MAX
	m._sentido_despegue = -1.0
	var g := GrupoFlota.new()
	arbol.root.add_child(g)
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
	arbol.root.add_child(mapa)
	# Persiguiendo a quien se mueve, la orden se repite: no puede volver a empezar cada vez.
	m = _nave_de_medidas("crisol", Vector3(-300, 0, 0))
	m.mapa = mapa
	m.nave.rotation.y = deg_to_rad(30.0)
	while m.libre(m.nave.global_position + m.proa() * (m.largo * 0.5 + 1.0)):
		m.nave.global_position += m.proa()
	g = GrupoFlota.new()
	arbol.root.add_child(g)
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
				_comprobar(r.holgura >= EsquiveNave.MARGEN_NAVES and r.t < 45.0 and r.inversiones <= flota.size(),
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
		_comprobar(r.holgura >= EsquiveNave.MARGEN_NAVES and r.t < 125.0 and r.inversiones <= g.motores.size() * 2,
				"%s, %s, 900 m %s: sin rozarse ni dudar (%.1f m, %.0f s, %.1f inversiones por nave)" % [caso[0][0], FormacionFlota.NOMBRES[caso[1]], "atrás y media vuelta" if caso[2] else "de lado", r.holgura, r.t, r.inversiones / float(g.motores.size())], "EsquiveNave.rodear y _apartarse")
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
		_comprobar(rad_to_deg(salto) < 5.0 and holgura >= EsquiveNave.MARGEN_NAVES,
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
	var antes := m.sentido
	var cambios := 0
	for paso in 30 * 30:
		_simular_grupo(g, 1.0 / 30.0, func(): return false)
		if m.sentido != antes:
			cambios += 1
			antes = m.sentido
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
	arbol.root.add_child(mapa)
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
	arbol.root.add_child(mapa)
	var m := _nave_de_medidas("crisol", Vector3(-300, 0, 0))
	m.mapa = mapa
	var medio := Vector3(0, 0, -m.largo * 0.5)
	while m.libre(m.nave.global_position + medio):
		m.nave.global_position.z -= 0.1
	m.nave.rotation.y = deg_to_rad(45.0)
	_comprobar(not m.esquive.cabe_girar(deg_to_rad(-90.0)), "no le cabe un giro en el que la punta roza la roca a medio camino")
	m.nave.global_position.z += 1.0
	_comprobar(m.esquive.cabe_girar(deg_to_rad(-90.0)), "y un metro más atrás sí")
	m.nave.global_position.z -= 40.0
	var cambios := 0
	var antes := 0.0
	for k in 20:
		var salida := m.esquive.esquivar_roca(Vector3(0, 0, -10).rotated(Vector3.UP, deg_to_rad(12.0 if k % 2 == 0 else -12.0)))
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
	arbol.root.add_child(g)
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
		arbol.root.add_child(g)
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
	arbol.root.add_child(g)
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
	arbol.root.add_child(mapa)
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
		arbol.root.add_child(n)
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
				descartadas += int(not a.esquive.puede_estar_a(b, margen))
				saltadas += int(dentro and not a.esquive.puede_estar_a(b, margen))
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
		arbol.root.add_child(n)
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
	arbol.root.add_child(g)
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
	arbol.root.add_child(mapa)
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
		HuecosRoca.ajustar(puestos_roca, roca, 0.0, una, mapa)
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
	arbol.root.add_child(sola)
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
