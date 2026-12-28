## Lógica pura del relieve de un mapa de batalla (sin nodos, se puede probar sin
## editor). El tablero es plano: la batalla ocurre a altura 0 y las naves no
## cambian de profundidad (biblia/juego/batallas.md). El relieve es roca que se
## talla: las trincheras, chasmos y llanuras abren espacio navegable y lo demás
## queda como paredes verticales con repisas que suben hacia la oscuridad.
class_name GeneradorRelieve
extends RefCounted

## Número de puntos de la rejilla en X y Z.
var puntos: Vector2i
## Metros entre puntos.
var resolucion: float = 10.0
## Posición (X, Z) del punto (0, 0), relativa al mapa.
var origen: Vector2

## 1 donde se puede navegar, 0 donde hay roca.
var abierto: PackedByteArray
## 0 a 1: vetas de cobre y bronce (paredes de los chasmos).
var veta: PackedFloat32Array
## Metros desde un punto de roca hasta el agua navegable más cercana.
var dist_a_abierto: PackedFloat32Array
## Metros desde un punto navegable hasta la roca más cercana.
var dist_a_roca: PackedFloat32Array
## Altura final de cada punto.
var alturas: PackedFloat32Array
## Altura máxima de la roca en cada punto (la pone cada formación). 0 = usar altura_max.
var altura_objetivo: PackedFloat32Array
## Metros de roca en los que la formación llega a su altura máxima. 0 = usar fondo_repisas.
var fondo_objetivo: PackedFloat32Array

## Altura de la primera repisa, justo en el borde.
var altura_borde: float = 90.0
## Altura máxima, lejos del borde.
var altura_max: float = 220.0
## Metros que tarda la pared en subir del suelo a la primera repisa.
## Con 1 o 2 veces la resolución la pared es casi vertical.
var ancho_acantilado: float = 15.0
## Metros hacia dentro de la roca en los que se reparten las repisas.
var fondo_repisas: float = 300.0
## Número de repisas (terrazas) entre el borde y la altura máxima.
var repisas: int = 3
## Metros que el ruido mueve el borde (paredes irregulares).
var rugosidad_borde: float = 18.0
## Metros de ruido en la cara de la roca.
var rugosidad_roca: float = 14.0

## Metros de relieve del fondo navegable. Pequeño: el tablero es plano.
var relieve_suelo: float = 1.5
## Altura del talud de derrubios al pie de las paredes.
var altura_talud: float = 6.0
## Ancho del talud.
var ancho_talud: float = 25.0

var semilla: int = 0

var _ruido_borde: FastNoiseLite
var _ruido_roca: FastNoiseLite
var _ruido_suelo: FastNoiseLite


## Prepara una rejilla de roca maciza que cubre `tamano` metros centrada en 0.
## Con `abierto_inicial` el mapa empieza como fondo navegable y las formaciones
## ponen la roca encima (mapas de fondo abisal).
func preparar(tamano: Vector2, resolucion_m: float, abierto_inicial: bool = false) -> void:
	resolucion = maxf(resolucion_m, 0.5)
	puntos = Vector2i(int(ceil(tamano.x / resolucion)) + 1, int(ceil(tamano.y / resolucion)) + 1)
	origen = -Vector2(puntos.x - 1, puntos.y - 1) * resolucion * 0.5
	var n := puntos.x * puntos.y
	abierto = PackedByteArray()
	abierto.resize(n)
	veta = PackedFloat32Array()
	veta.resize(n)
	alturas = PackedFloat32Array()
	alturas.resize(n)
	altura_objetivo = PackedFloat32Array()
	altura_objetivo.resize(n)
	fondo_objetivo = PackedFloat32Array()
	fondo_objetivo.resize(n)
	if abierto_inicial:
		abierto.fill(1)
	dist_a_abierto = PackedFloat32Array()
	dist_a_roca = PackedFloat32Array()


## Abre un círculo navegable de `radio` metros en `centro` (X, Z).
## `franja_veta` marca vetas en la roca de alrededor, hasta esa distancia extra.
func estampar_disco(centro: Vector2, radio: float, franja_veta: float = 0.0) -> void:
	var r_total := radio + franja_veta
	var c := (centro - origen) / resolucion
	var rc := r_total / resolucion
	var x0 := maxi(0, int(floor(c.x - rc)))
	var x1 := mini(puntos.x - 1, int(ceil(c.x + rc)))
	var y0 := maxi(0, int(floor(c.y - rc)))
	var y1 := mini(puntos.y - 1, int(ceil(c.y + rc)))
	var r2 := radio * radio
	for y in range(y0, y1 + 1):
		var dy := (origen.y + y * resolucion) - centro.y
		for x in range(x0, x1 + 1):
			var dx := (origen.x + x * resolucion) - centro.x
			var d2 := dx * dx + dy * dy
			var i := y * puntos.x + x
			if d2 <= r2:
				abierto[i] = 1
			elif franja_veta > 0.0:
				var d := sqrt(d2) - radio
				if d < franja_veta:
					veta[i] = maxf(veta[i], 1.0 - d / franja_veta)


## Abre un tramo de trinchera entre dos discos (de radio r0 a r1).
func estampar_tramo(a: Vector2, b: Vector2, r0: float, r1: float, franja_veta: float = 0.0) -> void:
	var n := _discos_del_tramo(a, b, minf(r0, r1))
	for k in n + 1:
		var t := float(k) / n
		estampar_disco(a.lerp(b, t), lerpf(r0, r1, t), franja_veta)


## Abre una forma alrededor de `centro` cuyo radio cambia con el ángulo.
## `radios` reparte los radios por igual en la vuelta completa (empezando en +X).
func estampar_radial(centro: Vector2, radios: PackedFloat32Array) -> void:
	for i in _puntos_en_contorno(centro, radios):
		abierto[i] = 1


## Levanta roca en una forma alrededor de `centro` cuyo radio cambia con el
## ángulo (`radios` reparte la vuelta completa). `altura` es la de la cima y
## `fondo` los metros desde el borde en los que llega a ella.
func estampar_roca_radial(centro: Vector2, radios: PackedFloat32Array, altura: float, fondo: float) -> void:
	for i in _puntos_en_contorno(centro, radios):
		_poner_roca(i, altura, fondo)


## Levanta roca en un disco.
func estampar_roca_disco(centro: Vector2, radio: float, altura: float, fondo: float) -> void:
	var c := (centro - origen) / resolucion
	var rc := radio / resolucion
	var r2 := radio * radio
	for y in range(maxi(0, int(floor(c.y - rc))), mini(puntos.y - 1, int(ceil(c.y + rc))) + 1):
		var dy := (origen.y + y * resolucion) - centro.y
		for x in range(maxi(0, int(floor(c.x - rc))), mini(puntos.x - 1, int(ceil(c.x + rc))) + 1):
			var dx := (origen.x + x * resolucion) - centro.x
			if dx * dx + dy * dy <= r2:
				_poner_roca(y * puntos.x + x, altura, fondo)


## Levanta una cresta de roca entre dos puntos.
func estampar_roca_tramo(a: Vector2, b: Vector2, r0: float, r1: float, h0: float, h1: float, fondo: float) -> void:
	var n := _discos_del_tramo(a, b, minf(r0, r1))
	for k in n + 1:
		var t := float(k) / n
		estampar_roca_disco(a.lerp(b, t), lerpf(r0, r1, t), lerpf(h0, h1, t), fondo)


## Cuántos discos hacen falta para que un tramo de a a b quede sin huecos.
func _discos_del_tramo(a: Vector2, b: Vector2, radio_menor: float) -> int:
	var paso := maxf(resolucion * 0.75, radio_menor * 0.35)
	return maxi(1, int(ceil(a.distance_to(b) / paso)))


## Índices de la rejilla dentro de una forma alrededor de `centro` cuyo radio
## cambia con el ángulo (`radios` reparte la vuelta completa, empezando en +X).
func _puntos_en_contorno(centro: Vector2, radios: PackedFloat32Array) -> PackedInt32Array:
	var dentro := PackedInt32Array()
	if radios.is_empty():
		return dentro
	var r_max := 0.0
	for r in radios:
		r_max = maxf(r_max, r)
	var c := (centro - origen) / resolucion
	var rc := r_max / resolucion
	var n := radios.size()
	for y in range(maxi(0, int(floor(c.y - rc))), mini(puntos.y - 1, int(ceil(c.y + rc))) + 1):
		var dy := (origen.y + y * resolucion) - centro.y
		for x in range(maxi(0, int(floor(c.x - rc))), mini(puntos.x - 1, int(ceil(c.x + rc))) + 1):
			var dx := (origen.x + x * resolucion) - centro.x
			var ang := fposmod(atan2(dy, dx), TAU) / TAU * n
			var k := int(ang)
			var r := lerpf(radios[k % n], radios[(k + 1) % n], ang - k)
			if dx * dx + dy * dy <= r * r:
				dentro.append(y * puntos.x + x)
	return dentro


func _poner_roca(i: int, altura: float, fondo: float) -> void:
	abierto[i] = 0
	if altura > altura_objetivo[i]:
		altura_objetivo[i] = altura
		fondo_objetivo[i] = fondo


## El punto que ocupa el mismo sitio en la otra mitad del mapa: el reflejado en
## el eje norte-sur o, con `giro`, el que resulta de dar media vuelta al mapa.
func gemelo(i: int, giro: bool) -> int:
	if giro:
		return abierto.size() - 1 - i
	var x := i % puntos.x
	return i - x + puntos.x - 1 - x


## Iguala las dos mitades juntando lo que hay en cada una: así no queda costura
## en el medio. Donde una tiene roca y la otra agua gana la roca; con
## `gana_agua`, el agua (para lo que abre paso).
func simetrizar(giro: bool, gana_agua: bool = false) -> void:
	for i in abierto.size():
		var j := gemelo(i, giro)
		if j <= i:
			continue
		var agua := (abierto[i] | abierto[j]) if gana_agua else (abierto[i] & abierto[j])
		abierto[i] = agua
		abierto[j] = agua
		var de := i if altura_objetivo[i] >= altura_objetivo[j] else j
		var a := j if de == i else i
		altura_objetivo[a] = altura_objetivo[de]
		fondo_objetivo[a] = fondo_objetivo[de]
		var v := maxf(veta[i], veta[j])
		veta[i] = v
		veta[j] = v


## Iguala las alturas ya calculadas (el ruido de la roca no es simétrico).
func simetrizar_alturas(giro: bool) -> void:
	for i in alturas.size():
		var j := gemelo(i, giro)
		if j > i:
			var h := maxf(alturas[i], alturas[j])
			alturas[i] = h
			alturas[j] = h


## Puntos navegables conectados con `desde` (relleno por inundación, 4 vecinos).
## Con `holgura`, solo por donde queda al menos esa distancia hasta la roca
## (hay que haber calculado antes las distancias).
func region_conectada(desde: Vector2, holgura: float = 0.0) -> PackedByteArray:
	var marca := PackedByteArray()
	marca.resize(abierto.size())
	if not es_navegable(desde):
		return marca
	var p0 := punto_de(desde)
	if holgura > 0.0 and dist_a_roca[indice(p0.x, p0.y)] < holgura:
		return marca
	var pila := PackedInt32Array([indice(p0.x, p0.y)])
	marca[pila[0]] = 1
	var w := puntos.x
	while not pila.is_empty():
		var i := pila[pila.size() - 1]
		pila.resize(pila.size() - 1)
		var x := i % w
		var vecinos := []
		if x > 0: vecinos.append(i - 1)
		if x < w - 1: vecinos.append(i + 1)
		if i >= w: vecinos.append(i - w)
		if i + w < abierto.size(): vecinos.append(i + w)
		for v in vecinos:
			if abierto[v] == 1 and marca[v] == 0 and (holgura <= 0.0 or dist_a_roca[v] >= holgura):
				marca[v] = 1
				pila.append(v)
	return marca


## ¿Se puede ir navegando de `a` a `b`?
func conectados(a: Vector2, b: Vector2) -> bool:
	if not es_navegable(b):
		return false
	var marca := region_conectada(a)
	var p := punto_de(b)
	return marca[indice(p.x, p.y)] == 1


## Calcula las distancias al borde con una transformada de chaflán (8 vecinos).
func calcular_distancias() -> void:
	dist_a_abierto = _transformada(true)
	dist_a_roca = _transformada(false)


## Calcula la altura de cada punto a partir de las distancias.
func calcular_alturas() -> void:
	if dist_a_abierto.is_empty():
		calcular_distancias()
	_preparar_ruidos()
	for y in puntos.y:
		for x in puntos.x:
			var i := y * puntos.x + x
			var p := origen + Vector2(x, y) * resolucion
			if abierto[i] == 1:
				alturas[i] = _altura_suelo(p, dist_a_roca[i])
			else:
				var h_obj := altura_objetivo[i]
				var fondo := fondo_objetivo[i]
				alturas[i] = _altura_roca(p, dist_a_abierto[i],
					h_obj if h_obj > 0.0 else altura_max, fondo if fondo > 0.0 else fondo_repisas)


func indice(x: int, y: int) -> int:
	return y * puntos.x + x


## Punto de rejilla más cercano a una posición (X, Z) del mapa.
func punto_de(pos: Vector2) -> Vector2i:
	var c := (pos - origen) / resolucion
	return Vector2i(clampi(int(round(c.x)), 0, puntos.x - 1), clampi(int(round(c.y)), 0, puntos.y - 1))


func es_navegable(pos: Vector2) -> bool:
	var c := (pos - origen) / resolucion
	if c.x < 0 or c.y < 0 or c.x > puntos.x - 1 or c.y > puntos.y - 1:
		return false
	var p := punto_de(pos)
	return abierto[indice(p.x, p.y)] == 1


## Parte del camino de `desde` a `hasta` (X, Z del mapa) que hay hasta la primera
## roca, o INF. Si `desde` ya está en la roca, cuenta la siguiente. Salta de golpe
## el agua que `dist_a_roca` da por libre. Se llama miles de veces por segundo:
## recorre la rejilla aquí mismo en vez de llamar a `es_navegable` en cada paso.
func parte_hasta_roca(desde: Vector2, hasta: Vector2, paso_min: float) -> float:
	var largo := desde.distance_to(hasta)
	var c := (desde - origen) / resolucion
	var dir := desde.direction_to(hasta) / resolucion
	var ancho := puntos.x
	var alto := puntos.y
	# El chaflán mide hasta un 8 % de más, y cada punto vale por su celda.
	var margen := resolucion * 1.5
	var fuera := false
	var t := 0.0
	while true:
		var x := roundi(c.x + dir.x * t)
		var y := roundi(c.y + dir.y * t)
		var salto := paso_min
		if x >= 0 and y >= 0 and x < ancho and y < alto and abierto[y * ancho + x] == 1:
			fuera = true
			salto = maxf(paso_min, dist_a_roca[y * ancho + x] * 0.92 - margen)
		elif fuera:
			return t / largo
		if t >= largo:
			break
		t = minf(t + salto, largo)
	return INF


## Altura interpolada en una posición (X, Z) del mapa.
func altura_en(pos: Vector2) -> float:
	var c := (pos - origen) / resolucion
	c.x = clampf(c.x, 0.0, puntos.x - 1.001)
	c.y = clampf(c.y, 0.0, puntos.y - 1.001)
	var x := int(c.x)
	var y := int(c.y)
	var fx := c.x - x
	var fy := c.y - y
	var h00 := alturas[indice(x, y)]
	var h10 := alturas[indice(x + 1, y)]
	var h01 := alturas[indice(x, y + 1)]
	var h11 := alturas[indice(x + 1, y + 1)]
	return lerpf(lerpf(h00, h10, fx), lerpf(h01, h11, fx), fy)


## Fracción de la rejilla que es navegable (para el validador).
func fraccion_navegable() -> float:
	var n := 0
	for v in abierto:
		n += v
	return float(n) / maxi(1, abierto.size())


## Máscara navegable como imagen (blanco = agua navegable), para la IA y la visión.
func imagen_navegable() -> Image:
	var img := Image.create_empty(puntos.x, puntos.y, false, Image.FORMAT_L8)
	for y in puntos.y:
		for x in puntos.x:
			img.set_pixel(x, y, Color.WHITE if abierto[indice(x, y)] == 1 else Color.BLACK)
	return img


func _altura_roca(p: Vector2, d: float, h_max: float, fondo: float) -> float:
	# El ruido mueve el borde: así la pared no sigue la curva perfecta.
	d += _ruido_borde.get_noise_2dv(p) * rugosidad_borde
	if d <= 0.0:
		return _altura_suelo(p, 0.0)
	var acantilado := smoothstep(0.0, maxf(ancho_acantilado, 0.01), d)
	var t := clampf((d - ancho_acantilado) / maxf(fondo, 1.0), 0.0, 1.0)
	var escalones := _escalonar(t, repisas)
	# La primera repisa guarda la misma proporción que en las paredes de trinchera.
	var h_borde := h_max * clampf(altura_borde / maxf(altura_max, 1.0), 0.05, 1.0)
	var h := lerpf(h_borde, h_max, escalones) * acantilado
	h += _ruido_roca.get_noise_2dv(p) * rugosidad_roca * acantilado * clampf(h_max / 100.0, 0.2, 1.0)
	return maxf(h, altura_talud)


func _altura_suelo(p: Vector2, d_roca: float) -> float:
	var talud := altura_talud * (1.0 - smoothstep(0.0, maxf(ancho_talud, 0.01), d_roca))
	return _ruido_suelo.get_noise_2dv(p) * relieve_suelo + talud


## Convierte una rampa 0-1 en escalones con la arista suave (repisas).
static func _escalonar(t: float, n: int) -> float:
	if n <= 0:
		return t
	var s := t * n
	var base := floorf(s)
	var f := s - base
	return clampf((base + smoothstep(0.75, 1.0, f)) / n, 0.0, 1.0)


func _preparar_ruidos() -> void:
	_ruido_borde = _ruido(semilla, 1.0 / 90.0, 3)
	_ruido_roca = _ruido(semilla + 1, 1.0 / 40.0, 4)
	_ruido_suelo = _ruido(semilla + 2, 1.0 / 120.0, 2)


static func _ruido(s: int, frecuencia: float, octavas: int) -> FastNoiseLite:
	var r := FastNoiseLite.new()
	r.seed = s
	r.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	r.frequency = frecuencia
	r.fractal_octaves = octavas
	return r


## Distancia (m) desde cada punto al punto más cercano del otro tipo.
## `desde_roca` = true mide, en la roca, la distancia al agua navegable.
func _transformada(desde_roca: bool) -> PackedFloat32Array:
	const INF_D := 1e9
	var d := PackedFloat32Array()
	d.resize(puntos.x * puntos.y)
	var objetivo := 1 if desde_roca else 0
	for i in d.size():
		d[i] = 0.0 if abierto[i] == objetivo else INF_D
	return rellenar_distancias(d, puntos, resolucion)


## Transformada de chaflán (8 vecinos) sobre una rejilla de `medida` puntos separados `paso`
## metros: `d` llega con 0 en los puntos de origen y un número enorme en los demás, y vuelve
## con la distancia de cada uno al origen más cercano.
static func rellenar_distancias(d: PackedFloat32Array, medida: Vector2i, paso: float) -> PackedFloat32Array:
	var w := medida.x
	var h := medida.y
	var a := paso
	var b := paso * 1.41421356
	# Pasada hacia delante.
	for y in h:
		for x in w:
			var i := y * w + x
			var v := d[i]
			if v == 0.0:
				continue
			if x > 0:
				v = minf(v, d[i - 1] + a)
			if y > 0:
				v = minf(v, d[i - w] + a)
				if x > 0:
					v = minf(v, d[i - w - 1] + b)
				if x < w - 1:
					v = minf(v, d[i - w + 1] + b)
			d[i] = v
	# Pasada hacia atrás.
	for y in range(h - 1, -1, -1):
		for x in range(w - 1, -1, -1):
			var i := y * w + x
			var v := d[i]
			if v == 0.0:
				continue
			if x < w - 1:
				v = minf(v, d[i + 1] + a)
			if y < h - 1:
				v = minf(v, d[i + w] + a)
				if x < w - 1:
					v = minf(v, d[i + w + 1] + b)
				if x > 0:
					v = minf(v, d[i + w - 1] + b)
			d[i] = v
	return d
