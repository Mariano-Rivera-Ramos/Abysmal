## Rejilla de vecinos compartida por todo lo que se mueve en una batalla.
## El mapa se parte en celdas cuadradas (en XZ); cada cosa se apunta en las
## celdas que pisa, y las consultas solo miran esas celdas en lugar de recorrer
## todas las naves, torpedos o criaturas de la escena. Así comprobar impactos,
## buscar blancos, oír ruido o encontrar presas cuesta lo mismo con 20 que con
## 2.000 cosas repartidas por el mapa.
##
##   RejillaEspacial.entrar(nave, RejillaEspacial.Capa.NAVE, 90.0)
##   for n in RejillaEspacial.cerca(punto, 150.0, RejillaEspacial.Capa.TORPEDO): ...
##   for n in RejillaEspacial.en_segmento(a, b, 0.0, RejillaEspacial.Capa.NAVE): ...
##
## Lo que sale del árbol de escena sale solo de la rejilla. Las posiciones se
## leen una vez por fotograma de física, la primera vez que alguien consulta.
class_name RejillaEspacial
extends RefCounted

## Qué es cada cosa. Se combinan como máscara: Capa.NAVE | Capa.TORPEDO.
enum Capa {
	NAVE = 1,
	TORPEDO = 2,
	MINA = 4,
	DRON = 8,
	CRIATURA = 16,
	ENJAMBRE = 32,
	TITAN = 64,
	TODAS = 0x7FFFFFFF,
}

## Lado de cada celda en metros. Conviene que sea parecido al alcance de las
## consultas más frecuentes (impactos, antiproximidad): ni mucho más pequeño
## ni mucho más grande.
static var tamano_celda := 100.0

## Vector2i -> Array[Node3D]
static var _celdas := {}
## nodo -> {capa: int, radio: float, desde: Vector2i, hasta: Vector2i}
static var _entradas := {}
static var _fotograma := -1
## capa -> cuántas cosas de esa capa hay en escena.
static var _por_capa := {}


## Apunta `n` en la rejilla. `radio` es su tamaño en XZ: lo grande (un Crisol,
## un titán) ocupa varias celdas y se le encuentra desde todas.
static func entrar(n: Node3D, capa: int, radio: float = 0.0) -> void:
	if _entradas.has(n):
		salir(n)
	var e := {"capa": capa, "radio": radio, "desde": Vector2i.ZERO, "hasta": Vector2i(-1, -1), "dentro": false}
	_entradas[n] = e
	if n.is_inside_tree():
		_al_entrar(n)
	# Sale de las celdas al salir del árbol y vuelve al entrar: cambiarla de
	# padre no la deja fuera. Al liberarla, se borra.
	n.tree_exiting.connect(_al_salir.bind(n))
	n.tree_entered.connect(_al_entrar.bind(n))
	n.tree_exited.connect(_si_se_libera.bind(n))


## Saca `n` de la rejilla del todo.
static func salir(n: Node3D) -> void:
	if not _entradas.has(n):
		return
	_al_salir(n)
	_entradas.erase(n)
	if is_instance_valid(n):
		for s in [[n.tree_exiting, _al_salir], [n.tree_entered, _al_entrar], [n.tree_exited, _si_se_libera]]:
			for c in s[0].get_connections():
				if c.callable.get_method() == s[1].get_method():
					s[0].disconnect(c.callable)


static func _al_entrar(n: Node3D) -> void:
	var e: Dictionary = _entradas.get(n, {})
	if e.is_empty() or e.dentro:
		return
	e.dentro = true
	_por_capa[e.capa] = _por_capa.get(e.capa, 0) + 1
	_colocar(n, e)


static func _al_salir(n: Node3D) -> void:
	var e: Dictionary = _entradas.get(n, {})
	if e.is_empty() or not e.dentro:
		return
	e.dentro = false
	_por_capa[e.capa] = _por_capa.get(e.capa, 1) - 1
	_quitar(n, e)


static func _si_se_libera(n: Node3D) -> void:
	if is_instance_valid(n) and n.is_queued_for_deletion():
		salir(n)


static func contiene(n: Node3D) -> bool:
	return _entradas.has(n)


## Cuántas cosas hay en escena, de `capas` (todas si no se dice).
static func cantidad(capas: int = Capa.TODAS) -> int:
	var total := 0
	for capa in _por_capa:
		if capa & capas:
			total += _por_capa[capa]
	return total


## Todo lo de `capas` cuyo círculo toca el círculo de radio `radio` en `p` (XZ).
static func cerca(p: Vector3, radio: float, capas: int = Capa.TODAS) -> Array[Node3D]:
	_refrescar()
	var res: Array[Node3D] = []
	var vistos := {}
	var c0 := _celda(Vector2(p.x - radio, p.z - radio))
	var c1 := _celda(Vector2(p.x + radio, p.z + radio))
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			var lista: Array = _celdas.get(Vector2i(x, y), [])
			for n in lista:
				if vistos.has(n) or not is_instance_valid(n):
					continue
				vistos[n] = true
				var e: Dictionary = _entradas[n]
				if not (e.capa & capas):
					continue
				var d := Vector2(n.global_position.x - p.x, n.global_position.z - p.z).length()
				if d <= radio + e.radio:
					res.append(n)
	return res


## Lo que hay en las celdas que cruza el segmento a-b (más `margen`): los
## candidatos para un impacto. La prueba fina (contra la caja del casco) la
## hace quien pregunta.
static func en_segmento(a: Vector3, b: Vector3, margen: float = 0.0, capas: int = Capa.TODAS) -> Array[Node3D]:
	_refrescar()
	var res: Array[Node3D] = []
	var vistos := {}
	var c0 := _celda(Vector2(minf(a.x, b.x) - margen, minf(a.z, b.z) - margen))
	var c1 := _celda(Vector2(maxf(a.x, b.x) + margen, maxf(a.z, b.z) + margen))
	var muchas := (c1.x - c0.x + 1) * (c1.y - c0.y + 1) > 64
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			# Un segmento largo en diagonal (el rayo del Aliento) solo mira las
			# celdas que de verdad pasan cerca de la línea.
			if muchas and _distancia_celda_segmento(Vector2i(x, y), a, b) > margen + tamano_celda * 0.75:
				continue
			var lista: Array = _celdas.get(Vector2i(x, y), [])
			for n in lista:
				if vistos.has(n) or not is_instance_valid(n):
					continue
				vistos[n] = true
				if _entradas[n].capa & capas:
					res.append(n)
	return res


## Vacía la rejilla (al cambiar de escena o en las pruebas).
static func vaciar() -> void:
	for n in _entradas.keys():
		if is_instance_valid(n):
			salir(n)
	_celdas.clear()
	_entradas.clear()
	_por_capa.clear()
	_fotograma = -1


## Fuerza a releer las posiciones aunque sea el mismo fotograma (pruebas).
static func refrescar_ya() -> void:
	_fotograma = -1
	_refrescar()


# --- Interno -----------------------------------------------------------------------

static func _refrescar() -> void:
	var f := Engine.get_physics_frames()
	if f == _fotograma:
		return
	_fotograma = f
	for n in _entradas.keys():
		if not is_instance_valid(n):
			_entradas.erase(n)
			continue
		var e: Dictionary = _entradas[n]
		if not e.dentro:
			continue
		var p: Vector3 = n.global_position
		var desde := _celda(Vector2(p.x - e.radio, p.z - e.radio))
		var hasta := _celda(Vector2(p.x + e.radio, p.z + e.radio))
		if desde != e.desde or hasta != e.hasta:
			_quitar(n, e)
			e.desde = desde
			e.hasta = hasta
			_poner(n, e)


static func _colocar(n: Node3D, e: Dictionary) -> void:
	var p := n.global_position
	e.desde = _celda(Vector2(p.x - e.radio, p.z - e.radio))
	e.hasta = _celda(Vector2(p.x + e.radio, p.z + e.radio))
	_poner(n, e)


static func _poner(n: Node3D, e: Dictionary) -> void:
	for y in range(e.desde.y, e.hasta.y + 1):
		for x in range(e.desde.x, e.hasta.x + 1):
			var k := Vector2i(x, y)
			if not _celdas.has(k):
				_celdas[k] = []
			_celdas[k].append(n)


static func _quitar(n: Node3D, e: Dictionary) -> void:
	for y in range(e.desde.y, e.hasta.y + 1):
		for x in range(e.desde.x, e.hasta.x + 1):
			var k := Vector2i(x, y)
			if _celdas.has(k):
				var lista: Array = _celdas[k]
				lista.erase(n)
				if lista.is_empty():
					_celdas.erase(k)


static func _celda(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / tamano_celda), floori(p.y / tamano_celda))


static func _distancia_celda_segmento(c: Vector2i, a: Vector3, b: Vector3) -> float:
	var centro := (Vector2(c) + Vector2(0.5, 0.5)) * tamano_celda
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ab := b2 - a2
	var t := 0.0 if ab.length_squared() < 0.0001 else clampf((centro - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return centro.distance_to(a2 + ab * t)
