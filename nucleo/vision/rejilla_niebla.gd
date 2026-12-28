## La rejilla de la niebla del jugador: qué celdas del mapa se ven ahora, cuáles se han
## explorado y qué tapan la roca y los cascos. La llena SistemaVision en cada cálculo:
##
##   rejilla.empezar()
##   rejilla.sellar_disco(centro, radio, 1.0)        # visión en círculo, o una luz
##   rejilla.estampar(rejilla.huella_linea(...), rejilla.sombra_cascos(...))   # línea de visión
##   rejilla.mezclar(sube, baja, recordar)           # aparece rápido y se desvanece despacio
class_name RejillaNiebla
extends RefCounted

## Sectores (de 1,5 grados) en los que se reparte la sombra de los cascos.
const SECTORES := 240
## Metros que una pared debe sobresalir por encima de la nave para tapar.
const MARGEN_RELIEVE := 15.0
## Huellas de línea de visión que se recalculan por cálculo como mucho; las
## demás naves usan la anterior un momento. Reparte el coste y evita tirones.
const MAX_RECALCULOS := 2

## Rectángulo del mundo (XZ) que cubre. Fuera de él, todo es oscuro.
var zona: Rect2
var tamano_celda := 25.0
var ancho := 0
var alto := 0
var mapa: MapaAbismo
var textura: ImageTexture

var _objetivo := PackedFloat32Array()
## Celdas con algo que hacer este cálculo: las selladas ahora y las que aún se ven.
var _tocadas := PackedInt32Array()
var _activas := PackedInt32Array()
var _marca := PackedByteArray()
## nave -> [clave, celdas, valores, sectores, distancias]: huella de línea de visión ya calculada.
var _huellas := {}
var _recalculos := 0
var _visible := PackedFloat32Array()
var _explorado := PackedByteArray()
var _alturas := PackedFloat32Array()
var _datos := PackedByteArray()
var _img: Image


func _init(rect: Rect2, celda_m: float, relieve: MapaAbismo = null) -> void:
	zona = rect
	tamano_celda = celda_m
	mapa = relieve
	ancho = maxi(int(ceil(zona.size.x / tamano_celda)), 1)
	alto = maxi(int(ceil(zona.size.y / tamano_celda)), 1)
	var n := ancho * alto
	_objetivo.resize(n)
	_objetivo.fill(0.0)
	_marca.resize(n)
	_marca.fill(0)
	_visible.resize(n)
	_visible.fill(0.0)
	_explorado.resize(n)
	_explorado.fill(0)
	_datos.resize(n * 2)
	_datos.fill(0)
	_img = Image.create_from_data(ancho, alto, false, Image.FORMAT_RG8, _datos)
	textura = ImageTexture.create_from_image(_img)
	leer_alturas()


## 0..1: cuánto se ve ahora ese punto.
func visible_en(p: Vector3) -> float:
	var i := celda(p)
	return _visible[i] if i >= 0 else 0.0


func explorado_en(p: Vector3) -> bool:
	var i := celda(p)
	return i >= 0 and _explorado[i] > 127


func celda(p: Vector3) -> int:
	var x := int((p.x - zona.position.x) / tamano_celda)
	var y := int((p.z - zona.position.y) / tamano_celda)
	if x < 0 or y < 0 or x >= ancho or y >= alto:
		return -1
	return y * ancho + x


## Sin relieve leído no hay línea de visión que calcular.
func tiene_alturas() -> bool:
	return not _alturas.is_empty()


func olvidar_explorado() -> void:
	_explorado.fill(0)
	for i in _explorado.size():
		_datos[i * 2 + 1] = 0


## Lo que se ve ahora se apaga de golpe: si no, se desvanece y vuelve a contar como explorado.
func apagar() -> void:
	_huellas.clear()
	for i in _activas:
		_visible[i] = 0.0
		_datos[i * 2] = 0
	_activas.clear()


## Un cálculo nuevo: vuelve a haber huellas por recalcular.
func empezar() -> void:
	_recalculos = 0


## Marca un círculo como visible, con el borde suave.
func sellar_disco(c: Vector3, r: float, fuerza: float) -> void:
	var cx := (c.x - zona.position.x) / tamano_celda
	var cy := (c.z - zona.position.y) / tamano_celda
	var rc := r / tamano_celda
	var suave := maxf(rc * 0.15, 1.0)
	var y0 := maxi(int(cy - rc), 0)
	var y1 := mini(int(cy + rc) + 1, alto - 1)
	for y in range(y0, y1 + 1):
		var dy := y + 0.5 - cy
		var resto := rc * rc - dy * dy
		if resto <= 0.0:
			continue
		# Solo las celdas de esta fila que caen dentro del círculo.
		var medio := sqrt(resto)
		var fila := y * ancho
		for x in range(maxi(int(cx - medio - 0.5), 0), mini(int(cx + medio - 0.5) + 1, ancho - 1) + 1):
			var i := fila + x
			if _objetivo[i] >= fuerza:
				continue  # ya se ve del todo: con muchos estallidos se pisan casi todos
			var dx := x + 0.5 - cx
			var val := clampf((rc - sqrt(dx * dx + dy * dy)) / suave, 0.0, 1.0) * fuerza
			if val > _objetivo[i]:
				if _objetivo[i] == 0.0:
					_tocadas.append(i)
				_objetivo[i] = val


## Línea de visión: rayos desde la nave que se cortan contra el relieve que
## sobresale por encima de ella. La pared que tapa sí se ve.
## Es lo más caro de la niebla, así que la huella de cada nave se guarda y solo
## se recalcula cuando la nave cambia de celda o de radio.
func huella_linea(u: Node3D, c: Vector3, r: float) -> Array:
	var cx := (c.x - zona.position.x) / tamano_celda
	var cy := (c.z - zona.position.y) / tamano_celda
	var clave := Vector3i(int(cx), int(cy), int(r))
	var guardada: Array = _huellas.get(u, [])
	if not guardada.is_empty() and (guardada[0] == clave or _recalculos >= MAX_RECALCULOS):
		return guardada
	_recalculos += 1
	var celdas := PackedInt32Array()
	var valores := PackedFloat32Array()
	var mejor := {}
	var rc := r / tamano_celda
	var techo := c.y + MARGEN_RELIEVE
	var rayos := maxi(int(TAU * rc), 24)
	var suave := maxf(rc * 0.15, 1.0)
	for k in rayos:
		var a := TAU * k / rayos
		var dx := cos(a)
		var dy := sin(a)
		var s := 0.0
		while s <= rc:
			var x := int(cx + dx * s)
			var y := int(cy + dy * s)
			if x < 0 or y < 0 or x >= ancho or y >= alto:
				break
			var i := y * ancho + x
			var val := clampf((rc - s) / suave, 0.0, 1.0)
			if val > mejor.get(i, 0.0):
				mejor[i] = val
			if _alturas[i] > techo:
				break
			s += 0.75
	for i in mejor:
		celdas.append(i)
		valores.append(mejor[i])
	# Sector y distancia de cada celda, para la sombra de los cascos.
	var sectores := PackedInt32Array()
	var distancias := PackedFloat32Array()
	for i in celdas:
		var d := Vector2(i % ancho + 0.5 - cx, i / ancho + 0.5 - cy)
		sectores.append(posmod(int(floor(d.angle() / TAU * SECTORES)), SECTORES))
		distancias.append(d.length() * tamano_celda)
	var h := [clave, celdas, valores, sectores, distancias]
	_huellas[u] = h
	return h


## Hasta dónde se ve en cada sector alrededor de `c` antes de que un casco
## tape: el fondo del casco, para que la nave que tapa sí se vea. Vacío si no
## tapa ninguno. Los cascos se mueven, así que va aparte de la huella guardada.
func sombra_cascos(c: Vector3, r: float, cascos: Array[ArmamentoNave]) -> PackedFloat32Array:
	var limites := PackedFloat32Array()
	for arm in cascos:
		var medio := arm.centro_global()
		if MotorNave.distancia_plana(c, medio) > r + arm.radio_en_planta():
			continue
		var t := arm.nave.global_transform
		var inv := t.affine_inverse()
		var y := arm.caja.get_center().y
		var o := inv * c
		o.y = y
		if arm.caja.has_point(o):
			continue
		# Ángulos que abarca el casco, medidos desde su centro.
		var eje := Vector2(medio.x - c.x, medio.z - c.z).angle()
		var menor := 0.0
		var mayor := 0.0
		for i in 8:
			var p := t * arm.caja.get_endpoint(i)
			var a := angle_difference(eje, Vector2(p.x - c.x, p.z - c.z).angle())
			menor = minf(menor, a)
			mayor = maxf(mayor, a)
		if limites.is_empty():
			limites.resize(SECTORES)
			limites.fill(INF)
		var lejos := r + arm.radio_en_planta() * 2.0
		for k in range(int(floor((eje + menor) / TAU * SECTORES)), int(floor((eje + mayor) / TAU * SECTORES)) + 1):
			var ang := (k + 0.5) / SECTORES * TAU
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var fin := inv * (c + dir * lejos)
			fin.y = y
			# Desde el otro lado: por dónde sale el rayo del casco.
			var salida: Variant = arm.caja.intersects_segment(fin, o)
			if salida == null:
				continue
			var s := posmod(k, SECTORES)
			limites[s] = minf(limites[s], lejos * o.distance_to(salida) / o.distance_to(fin) + tamano_celda * 0.75)
	return limites


## Marca como visible una huella de línea de visión, menos lo que queda en la sombra de los cascos.
func estampar(h: Array, sombra: PackedFloat32Array) -> void:
	var celdas: PackedInt32Array = h[1]
	var valores: PackedFloat32Array = h[2]
	var sectores: PackedInt32Array = h[3]
	var distancias: PackedFloat32Array = h[4]
	var hay_sombra := not sombra.is_empty()
	for k in celdas.size():
		if hay_sombra and distancias[k] > sombra[sectores[k]]:
			continue
		var i := celdas[k]
		var val := valores[k]
		if val > _objetivo[i]:
			if _objetivo[i] == 0.0:
				_tocadas.append(i)
			_objetivo[i] = val


## Funde lo sellado con lo que se veía y lo pasa a la textura. `sube` y `baja`: cuánto
## puede cambiar una celda esta vez.
func mezclar(sube: float, baja: float, recordar: bool) -> void:
	# Solo se recorren las celdas selladas ahora y las que se veían: el resto
	# del mapa sigue a cero y no cuesta nada.
	var nuevas := PackedInt32Array()
	for lista in [_tocadas, _activas]:
		for i in lista:
			if _marca[i] == 1:
				continue
			_marca[i] = 1
			var o := _objetivo[i]
			var v := _visible[i]
			v = minf(v + sube, o) if o > v else maxf(v - baja, o)
			_visible[i] = v
			if recordar:
				# Se guarda el máximo visto (no sí/no): el borde de lo explorado
				# queda suave, sin escalones de celda.
				_explorado[i] = maxi(_explorado[i], int(v * 255.0))
			_datos[i * 2] = int(v * 255.0)
			_datos[i * 2 + 1] = _explorado[i]
			if v > 0.0:
				nuevas.append(i)
	for i in _tocadas:
		_objetivo[i] = 0.0
		_marca[i] = 0
	for i in _activas:
		_marca[i] = 0
	_activas = nuevas
	_tocadas.clear()
	_img.set_data(ancho, alto, false, Image.FORMAT_RG8, _datos)
	textura.update(_img)


## Alturas del relieve en cada celda; sin relieve, ninguna.
func leer_alturas() -> void:
	_huellas.clear()
	_alturas = PackedFloat32Array()
	if mapa == null:
		return
	if mapa.relieve == null and not mapa._usa_terreno():
		return
	_alturas.resize(ancho * alto)
	for y in alto:
		for x in ancho:
			var p := Vector3(zona.position.x + (x + 0.5) * tamano_celda, 0.0, zona.position.y + (y + 0.5) * tamano_celda)
			var h := mapa.altura_en(p)
			_alturas[y * ancho + x] = h if not is_nan(h) else -INF


## Relee las alturas solo en `z` (rectángulo X, Z del mundo) y rehace las
## huellas de línea de visión.
func releer_zona(z: Rect2) -> void:
	if _alturas.is_empty() or mapa == null:
		return
	var x0 := clampi(int(floor((z.position.x - zona.position.x) / tamano_celda)), 0, ancho - 1)
	var y0 := clampi(int(floor((z.position.y - zona.position.y) / tamano_celda)), 0, alto - 1)
	var x1 := clampi(int(ceil((z.end.x - zona.position.x) / tamano_celda)), 0, ancho - 1)
	var y1 := clampi(int(ceil((z.end.y - zona.position.y) / tamano_celda)), 0, alto - 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := Vector3(zona.position.x + (x + 0.5) * tamano_celda, 0.0, zona.position.y + (y + 0.5) * tamano_celda)
			var h := mapa.altura_en(p)
			_alturas[y * ancho + x] = h if not is_nan(h) else -INF
	_huellas.clear()
