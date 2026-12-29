## Dónde caben los puestos de una formación junto a la roca. GrupoFlota corrige con esto los
## puestos que caen dentro de ella.
class_name HuecosRoca


## Los puestos que caen en roca se corren al hueco libre más cercano, del lado
## del centro de la formación y sin pisar otro puesto.
static func ajustar(lista: Array[Vector3], en: Vector3, rumbo_: float, naves: Array[MotorNave], mapa: MapaAbismo) -> void:
	var rutas := RutasMapa.de(mapa)
	var ocupados: Array[int] = []
	var tapados: Array[int] = []
	for i in lista.size():
		if _cabe(rutas, mapa, lista[i], rumbo_, naves[i]):
			ocupados.append(i)
		else:
			tapados.append(i)
	if tapados.is_empty():
		return
	var centro_libre := rutas.holgura_en(en) > 0.0
	for i in tapados:
		var original := lista[i]
		var hacia_centro := en - original
		hacia_centro.y = 0.0
		var hallado: Variant = _buscar_hueco(rutas, mapa, original, hacia_centro, en if centro_libre else Vector3.INF, rumbo_, i, naves, lista, ocupados, 400.0)
		if hallado == null:
			# Sin hueco cerca de su puesto: el punto libre más cercano al centro
			# de la formación (así nunca se queda con un puesto imposible).
			hallado = _buscar_hueco(rutas, mapa, en, Vector3.ZERO, Vector3.INF, rumbo_, i, naves, lista, ocupados, 1000.0)
		if hallado != null:
			lista[i] = hallado
		ocupados.append(i)


## Anillos de 10 en 10 m alrededor de `desde`, primero hacia `preferida`.
## Con `ver_desde` finito, solo puntos que se ven en línea recta desde ahí.
static func _buscar_hueco(rutas: RutasMapa, mapa: MapaAbismo, desde: Vector3, preferida: Vector3, ver_desde: Vector3,
		rumbo_: float, i: int, naves: Array[MotorNave], lista: Array[Vector3], ocupados: Array[int], radio: float) -> Variant:
	# Direcciones del anillo: alrededor de la preferida (0, +1, −1, +2, −2…).
	var base := atan2(preferida.x, preferida.z) if preferida.length() > 1.0 else 0.0
	var angulos: Array[float] = []
	for k in [0, 1, 15, 2, 14, 3, 13, 4, 12, 5, 11, 6, 10, 7, 9, 8]:
		angulos.append(base + TAU * k / 16.0)
	var a_formacion := Basis(Vector3.UP, -rumbo_)
	var medidas := FormacionFlota.medidas_de(naves)
	var r := 10.0
	while r <= radio:
		for ang in angulos:
			var c := desde + Vector3(sin(ang), 0.0, cos(ang)) * r
			c.y = lista[i].y
			if not _cabe(rutas, mapa, c, rumbo_, naves[i]):
				continue
			if ver_desde != Vector3.INF and not _linea_libre(rutas, ver_desde, c):
				continue
			var choca := false
			for j in ocupados:
				if FormacionFlota.hueco(a_formacion * (c - lista[j]), medidas[i], medidas[j]) < FormacionFlota.hueco_minimo(medidas[i], medidas[j]):
					choca = true
					break
			if not choca:
				return c
		r += 10.0
	return null


## ¿Cabe el casco de la nave en ese punto, mirando a `rumbo_`? Primero lo
## barato (la distancia a la roca de la rejilla de rutas) y solo en la duda,
## punto por punto.
static func _cabe(rutas: RutasMapa, mapa: MapaAbismo, p: Vector3, rumbo_: float, m: MotorNave) -> bool:
	var h := rutas.holgura_en(p)
	if h >= m.largo * 0.5 + RutasMapa.CELDA:
		return true
	if h < m.ancho * 0.5:
		return false
	var proa := MotorNave.dir_de(rumbo_)
	var lado := proa.cross(Vector3.UP) * m.ancho * 0.5
	var medio := proa * m.largo * 0.5
	for q in [p, p + medio, p - medio, p + lado, p - lado]:
		if not mapa.es_navegable(q):
			return false
	return true


static func _linea_libre(rutas: RutasMapa, a: Vector3, b: Vector3) -> bool:
	var d := a.distance_to(b)
	var t := 0.0
	while t < d:
		if rutas.holgura_en(a.lerp(b, t / d)) <= 0.0:
			return false
		t += RutasMapa.CELDA
	return true


## ¿Queda en toda la recta de `a` a `b` agua libre hasta `h` metros a cada lado?
static func linea_cabe(rutas: RutasMapa, a: Vector3, b: Vector3, h: float) -> bool:
	var d := MotorNave.distancia_plana(a, b)
	var t := 0.0
	while t < d:
		if rutas.holgura_en(a.lerp(b, t / d)) < h:
			return false
		t += RutasMapa.CELDA
	return rutas.holgura_en(b) >= h or d < 1.0
