## Compara tres reglas del sonar pasivo ante la roca en los mapas de escaramuza:
## la atraviesa, la amortigua a la mitad (la del juego) o la corta. Uso:
##   godot --headless --path . -s res://herramientas/medir_escucha.gd
## Las tres salen de la función del juego (SistemaVision.distancia_escucha)
## cambiando RocaBatalla.atenuacion_sonar.
extends SceneTree

const ALCANCE := 1500.0
const TIRO := 850.0
const REGLAS := {"atraviesa": 1.0, "mitad": 0.5, "corta": 0.0001}
const SEMILLAS := [1, 2, 3, 4]
const LADO := 4600.0
## Metros entre puntos de la rejilla con la que se mide el agua cubierta.
const PASO_AREA := 100.0
const OYENTES := 40
## Metros de camino entre dos barridos: 2 s a unos 15 m/s.
const PASO_CAMINO := 30.0

var _azar := RandomNumberGenerator.new()


func _initialize() -> void:
	await process_frame
	_azar.seed = 1
	print("tipo;semilla;tapado_0_750;tapado_750_1500;area_atraviesa;area_mitad;area_corta;aviso_atraviesa;aviso_mitad;aviso_corta")
	for tipo in MapaEscaramuza.Centro.size():
		for semilla in SEMILLAS:
			var m := MapaEscaramuza.crear(semilla, MapaAbismo.Simetria.GIRO, LADO, tipo)
			root.add_child(m)
			await process_frame
			RocaBatalla.mapa = m.relieve
			_medir(m, semilla)
			if semilla == SEMILLAS[0]:
				_coste(m)
			m.free()
	print("FIN")
	quit()


func _medir(m: MapaEscaramuza, semilla: int) -> void:
	var agua := _agua(m)
	var tapados := [0, 0]
	var pares := [0, 0]
	var oidos := {}
	for r in REGLAS:
		oidos[r] = 0
	for i in OYENTES:
		var a: Vector3 = agua[_azar.randi() % agua.size()]
		for b in agua:
			var d := a.distance_to(b)
			if d > ALCANCE or d < 1.0:
				continue
			var banda := 0 if d <= ALCANCE * 0.5 else 1
			pares[banda] += 1
			if not RocaBatalla.libre(a, b, 0.0, 0.0, RocaBatalla.paso * 2.0):
				tapados[banda] += 1
			for r in REGLAS:
				RocaBatalla.atenuacion_sonar = REGLAS[r]
				var uno: Array[Vector3] = [a]
				if SistemaVision.distancia_escucha(uno, b, ALCANCE) <= ALCANCE:
					oidos[r] += 1
	var total: int = pares[0] + pares[1]
	var fila := [m.nombre(), semilla, _pc(tapados[0], pares[0]), _pc(tapados[1], pares[1])]
	for r in REGLAS:
		fila.append(_pc(oidos[r], total))
	var camino := _camino(m)
	for r in REGLAS:
		RocaBatalla.atenuacion_sonar = REGLAS[r]
		fila.append(_aviso(camino, m.salida_propia))
	RocaBatalla.atenuacion_sonar = 0.5
	print(";".join(fila.map(func(x): return str(x))))


func _pc(n: int, de: int) -> int:
	return roundi(100.0 * n / maxi(de, 1))


## Puntos de agua a los que se llega navegando desde la salida.
func _agua(m: MapaEscaramuza) -> Array[Vector3]:
	var g := m.boceto
	var region := g.region_conectada(Vector2(m.salida_propia.x, m.salida_propia.z))
	var lista: Array[Vector3] = []
	var n := int(LADO / PASO_AREA)
	for i in n:
		for j in n:
			var p := Vector2(i + 0.5, j + 0.5) * PASO_AREA - Vector2.ONE * LADO * 0.5
			var c := g.punto_de(p)
			if region[g.indice(c.x, c.y)] == 1 and RocaBatalla.mapa.es_navegable(Vector3(p.x, 0, p.y)):
				lista.append(Vector3(p.x, 0, p.y))
	return lista


## El camino más corto de la salida enemiga a la propia, con hueco para un Martillo.
func _camino(m: MapaEscaramuza) -> PackedVector2Array:
	var g := m.boceto
	var a := AStarGrid2D.new()
	a.region = Rect2i(Vector2i.ZERO, g.puntos)
	a.cell_size = Vector2.ONE * g.resolucion
	a.offset = g.origen
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.update()
	for y in g.puntos.y:
		for x in g.puntos.x:
			if g.dist_a_roca[g.indice(x, y)] < 50.0:
				a.set_point_solid(Vector2i(x, y))
	return a.get_point_path(g.punto_de(Vector2(m.salida_enemiga.x, m.salida_enemiga.z)), g.punto_de(Vector2(m.salida_propia.x, m.salida_propia.z)))


## Metros de camino que recorre un enemigo a toda máquina desde que lo oye una
## nave quieta en la salida hasta que lo tiene a tiro sin roca por medio.
## -1: llega a tiro sin que se le haya oído antes.
func _aviso(camino: PackedVector2Array, puesto: Vector3) -> int:
	var uno: Array[Vector3] = [puesto]
	var oido := -1.0
	var recorrido := 0.0
	for i in range(1, camino.size()):
		var tramo := camino[i - 1].distance_to(camino[i])
		var antes := recorrido
		recorrido += tramo
		if int(antes / PASO_CAMINO) == int(recorrido / PASO_CAMINO):
			continue
		var p := Vector3(camino[i].x, 0, camino[i].y)
		if oido < 0.0 and SistemaVision.distancia_escucha(uno, p, ALCANCE) <= ALCANCE:
			oido = recorrido
		if p.distance_to(puesto) <= TIRO and RocaBatalla.libre(puesto, p):
			return -1 if oido < 0.0 else roundi(recorrido - oido)
	return -2


## Milisegundos de un barrido de 7 naves contra 7, de media y el peor de 300.
func _coste(m: MapaEscaramuza) -> void:
	var agua := _agua(m)
	for r in REGLAS:
		RocaBatalla.atenuacion_sonar = REGLAS[r]
		_azar.seed = 7
		var suma := 0
		var peor := 0
		for k in 300:
			var centro: Vector3 = agua[_azar.randi() % agua.size()]
			var otro: Vector3 = centro
			while otro.distance_to(centro) < 500.0 or otro.distance_to(centro) > ALCANCE:
				otro = agua[_azar.randi() % agua.size()]
			var propias: Array[Vector3] = []
			var enemigas: Array[Vector3] = []
			for n in 7:
				propias.append(centro + Vector3(_azar.randf_range(-150, 150), 0, _azar.randf_range(-150, 150)))
				enemigas.append(otro + Vector3(_azar.randf_range(-150, 150), 0, _azar.randf_range(-150, 150)))
			var t := Time.get_ticks_usec()
			for e in enemigas:
				SistemaVision.distancia_escucha(propias, e, ALCANCE)
			t = Time.get_ticks_usec() - t
			suma += t
			peor = maxi(peor, t)
		print("COSTE;%s;%s;media_ms;%.3f;peor_ms;%.3f" % [m.nombre(), r, suma / 300.0 / 1000.0, peor / 1000.0])
	RocaBatalla.atenuacion_sonar = 0.5
	_azar.seed = 1
