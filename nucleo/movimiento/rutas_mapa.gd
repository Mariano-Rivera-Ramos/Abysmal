## Rutas por el mapa según el tamaño de la nave.
##
## Muestrea el mapa en una rejilla, calcula a qué distancia está la roca en
## cada celda y busca camino con A* solo por donde cabe la nave: un Ascua pasa
## por pasos que un Crisol no puede usar. Funciona igual con el relieve propio
## y con Terrain3D, porque solo pregunta a `MapaAbismo.es_navegable()`.
##
## Uso:
##   var rutas := RutasMapa.de(mapa)
##   var ruta := rutas.ruta(desde, hasta, holgura)   # vacía si no hay camino
class_name RutasMapa
extends RefCounted

const META := &"abysmal_rutas"
## Lado de celda (m).
const CELDA := 20.0
## Las holguras se redondean hacia arriba a múltiplos de esto, para compartir
## la rejilla de A* entre naves parecidas.
const PASO_HOLGURA := 10.0

var mapa: MapaAbismo
var origen := Vector2.ZERO
var celdas := Vector2i.ZERO
## Metros hasta la roca más cercana desde el centro de cada celda.
var dist_roca := PackedFloat32Array()
var _astar := {}


## Las rutas de un mapa (se calculan una vez y se rehacen si el mapa se regenera).
static func de(mapa_: MapaAbismo) -> RutasMapa:
	if mapa_.has_meta(META):
		return mapa_.get_meta(META)
	var r := RutasMapa.new()
	r.mapa = mapa_
	r.preparar()
	mapa_.set_meta(META, r)
	# Si el mapa se regenera, se rehace todo al momento, con las mismas
	# rejillas de A* que ya hubiera (para que la siguiente orden no dé un tirón).
	mapa_.regenerado.connect(r._rehacer)
	# Una brecha en la roca abre caminos nuevos.
	mapa_.brecha_abierta.connect(func(_z): r._rehacer())
	return r


func _rehacer() -> void:
	var holguras := _astar.keys()
	preparar()
	preparar_holguras(holguras)


func preparar() -> void:
	var t := mapa.tamano
	celdas = Vector2i(ceili(t.x / CELDA), ceili(t.y / CELDA))
	var base := mapa.global_position
	origen = Vector2(base.x - t.x * 0.5, base.z - t.y * 0.5) + Vector2(CELDA, CELDA) * 0.5
	var n := celdas.x * celdas.y
	dist_roca.resize(n)
	var inf := 1e9
	for y in celdas.y:
		for x in celdas.x:
			var p := _mundo(Vector2i(x, y))
			dist_roca[y * celdas.x + x] = inf if mapa.es_navegable(p) else 0.0
	_chaflan()
	_astar.clear()


## Transformada de chaflán de dos pasadas (8 vecinos): distancia a la roca.
func _chaflan() -> void:
	var w := celdas.x
	var h := celdas.y
	var a := CELDA
	var b := CELDA * 1.41421356
	for y in h:
		for x in w:
			var i := y * w + x
			var d := dist_roca[i]
			if d == 0.0:
				continue
			if x > 0: d = minf(d, dist_roca[i - 1] + a)
			if y > 0:
				d = minf(d, dist_roca[i - w] + a)
				if x > 0: d = minf(d, dist_roca[i - w - 1] + b)
				if x < w - 1: d = minf(d, dist_roca[i - w + 1] + b)
			dist_roca[i] = d
	for y in range(h - 1, -1, -1):
		for x in range(w - 1, -1, -1):
			var i := y * w + x
			var d := dist_roca[i]
			if d == 0.0:
				continue
			if x < w - 1: d = minf(d, dist_roca[i + 1] + a)
			if y < h - 1:
				d = minf(d, dist_roca[i + w] + a)
				if x < w - 1: d = minf(d, dist_roca[i + w + 1] + b)
				if x > 0: d = minf(d, dist_roca[i + w - 1] + b)
			dist_roca[i] = d
	# Fuera del mapa también es roca: el borde cuenta.
	for y in h:
		for x in w:
			var borde := (minf(minf(x, w - 1 - x), minf(y, h - 1 - y)) + 0.5) * CELDA
			var i := y * w + x
			dist_roca[i] = minf(dist_roca[i], borde)


func celda_de(p: Vector3) -> Vector2i:
	var c := (Vector2(p.x, p.z) - origen) / CELDA
	return Vector2i(clampi(roundi(c.x), 0, celdas.x - 1), clampi(roundi(c.y), 0, celdas.y - 1))


func _mundo(c: Vector2i) -> Vector3:
	var p := origen + Vector2(c) * CELDA
	return Vector3(p.x, 0.0, p.y)


## Metros hasta la roca (0 dentro de la roca).
func holgura_en(p: Vector3) -> float:
	var c := celda_de(p)
	return dist_roca[c.y * celdas.x + c.x]


## Metros alrededor de `p` en los que seguro que no hay roca. `dist_roca` mide por la
## rejilla, hasta un 8 % de más en diagonal y entre centros de celda: aquí se descuenta.
func agua_segura(p: Vector3) -> float:
	return holgura_en(p) / 1.0824 - CELDA * 1.5


## ¿Cabe aquí una nave que necesita `holgura` metros hasta la roca?
func cabe(p: Vector3, holgura: float) -> bool:
	return holgura_en(p) >= _redondear(holgura)


## Camino de `desde` a `hasta` para una nave que necesita `holgura` metros
## libres a cada lado. Puntos en el mundo (con la y de `desde`), ya alisados.
## Vacío si no hay camino.
func ruta(desde: Vector3, hasta: Vector3, holgura: float) -> PackedVector3Array:
	var h := _redondear(holgura)
	var g := _rejilla(h)
	# Si la nave está pegada a la pared o su puesto cae en un hueco estrecho,
	# se busca la celda donde sí cabe más cercana.
	var a: Variant = _celda_valida(celda_de(desde), h, 150.0)
	var b: Variant = _celda_valida(celda_de(hasta), h, 200.0)
	if a == null or b == null:
		return PackedVector3Array()
	var celdas_ruta := g.get_id_path(a, b)
	if celdas_ruta.is_empty():
		return PackedVector3Array()
	var puntos := PackedVector3Array()
	for c in celdas_ruta:
		var p := _mundo(c)
		p.y = desde.y
		puntos.append(p)
	puntos[0] = Vector3(desde.x, desde.y, desde.z)
	var fin := Vector3(hasta.x, desde.y, hasta.z)
	if cabe(hasta, h):
		puntos[puntos.size() - 1] = fin
	return _alisar(puntos, h)


## Prepara de antemano la rejilla de A* de cada holgura (para que la primera
## orden no dé un tirón).
func preparar_holguras(holguras: Array) -> void:
	for h in holguras:
		_rejilla(_redondear(h))


func _redondear(holgura: float) -> float:
	return ceilf(maxf(holgura, 1.0) / PASO_HOLGURA) * PASO_HOLGURA


func _rejilla(h: float) -> AStarGrid2D:
	if _astar.has(h):
		return _astar[h]
	var g := AStarGrid2D.new()
	g.region = Rect2i(Vector2i.ZERO, celdas)
	g.cell_size = Vector2(CELDA, CELDA)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	for y in celdas.y:
		for x in celdas.x:
			if dist_roca[y * celdas.x + x] < h:
				g.set_point_solid(Vector2i(x, y), true)
	_astar[h] = g
	return g


## La celda libre más cercana a `c` (hasta `radio` m), o null.
func _celda_valida(c: Vector2i, h: float, radio: float) -> Variant:
	if dist_roca[c.y * celdas.x + c.x] >= h:
		return c
	var mejor: Variant = null
	var mejor_d := INF
	var r := ceili(radio / CELDA)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var q := c + Vector2i(dx, dy)
			if q.x < 0 or q.y < 0 or q.x >= celdas.x or q.y >= celdas.y:
				continue
			if dist_roca[q.y * celdas.x + q.x] < h:
				continue
			var d := Vector2(dx, dy).length()
			if d < mejor_d and d * CELDA <= radio:
				mejor_d = d
				mejor = q
	return mejor


## Quita los puntos intermedios que se pueden saltar en línea recta.
func _alisar(puntos: PackedVector3Array, h: float) -> PackedVector3Array:
	if puntos.size() <= 2:
		return puntos
	var res := PackedVector3Array([puntos[0]])
	var i := 0
	while i < puntos.size() - 1:
		var j := puntos.size() - 1
		while j > i + 1 and not _recta_libre(puntos[i], puntos[j], h):
			j -= 1
		res.append(puntos[j])
		i = j
	return res


func _recta_libre(a: Vector3, b: Vector3, h: float) -> bool:
	var d := Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
	var t := 0.0
	while t <= d:
		if holgura_en(a.lerp(b, t / maxf(d, 0.01))) < h:
			return false
		t += CELDA * 0.5
	return true


## Largo total de una ruta (m).
static func largo(ruta_: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, ruta_.size()):
		total += ruta_[i - 1].distance_to(ruta_[i])
	return total
