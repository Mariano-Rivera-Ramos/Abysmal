## Formaciones de flota: dónde va cada puesto respecto al centro de la
## formación. Los puestos se numeran del 1 en adelante y se reparten del más
## grande al más chico (el puesto 1 es para la nave de más tonelaje).
##
## Coordenadas locales de la formación: x a estribor (derecha), z hacia popa
## (atrás). La formación mira hacia −z, igual que la proa de las naves.
class_name FormacionFlota
extends RefCounted

enum Tipo { ESCOLTA, CUNA, LINEA, COLUMNA, DESPLIEGUE }

const NOMBRES := {
	Tipo.ESCOLTA: "Escolta (X)",
	Tipo.CUNA: "Cuña",
	Tipo.LINEA: "Línea",
	Tipo.COLUMNA: "Columna",
	Tipo.DESPLIEGUE: "Despliegue (la de la prueba de niebla)",
}

## Metros que sobran entre puestos sobre lo que piden los motores para no empujarse.
const HOLGURA_PUESTOS := 10.0
## En la columna, metros de casco a casco por cada metro de separación.
const HUECO_COLUMNA := 0.4

## La formación de la prueba de niebla, con el Crisol en el centro y la proa
## hacia el enemigo, en múltiplos de la separación (separación 1 = 160 m allí).
const _DESPLIEGUE := [
	Vector2(0, 0), Vector2(-0.81, -0.75), Vector2(0.25, -1.25),
	Vector2(1.0, -1.12), Vector2(0.88, 0.62),
]


## Ancho (x) y largo (y) de cada nave, en el orden de `motores`.
static func medidas_de(motores: Array[MotorNave]) -> PackedVector2Array:
	var lista := PackedVector2Array()
	for m in motores:
		lista.append(Vector2(m.ancho, m.largo))
	return lista


## Puestos de `n` naves. `separacion` es la distancia base entre naves (m) y
## `medidas` las de cada nave por orden de puesto (solo las usa la columna).
static func puestos(tipo: Tipo, n: int, separacion: float, medidas := PackedVector2Array()) -> Array[Vector3]:
	var lista: Array[Vector3] = []
	match tipo:
		Tipo.ESCOLTA:
			lista = _escolta(n, separacion)
		Tipo.CUNA:
			lista = _cuna(n, separacion)
		Tipo.LINEA:
			lista = _linea(n, separacion)
		Tipo.COLUMNA:
			lista = _columna(n, separacion, medidas)
		Tipo.DESPLIEGUE:
			lista = _despliegue(n, separacion)
	return lista


## Ancho de la formación de lado a lado (m), para ajustar la separación al
## ancho que pide el jugador al arrastrar.
static func ancho(tipo: Tipo, n: int, separacion: float) -> float:
	var minx := 0.0
	var maxx := 0.0
	for p in puestos(tipo, n, separacion):
		minx = minf(minx, p.x)
		maxx = maxf(maxx, p.x)
	return maxx - minx


## Metros de agua que piden entre sus cascos dos naves con esas `medidas`: con
## menos, los motores se empujan (EsquiveNave.apartarse) y no se quedan en su puesto.
static func hueco_minimo(a: Vector2, b: Vector2) -> float:
	return EsquiveNave.MARGEN_NAVES + maxf(a.x, b.x)


## Metros de agua entre los cascos de dos naves paralelas; `d` va de una a otra en
## coordenadas de la formación.
static func hueco(d: Vector3, a: Vector2, b: Vector2) -> float:
	return Vector2(d.x, maxf(absf(d.z) - _rectas(a, b), 0.0)).length() - (a.x + b.x) * 0.5


## Lo que suman a lo largo las partes rectas de dos medios cascos (cápsulas).
static func _rectas(a: Vector2, b: Vector2) -> float:
	return (maxf(a.y - a.x, 0.0) + maxf(b.y - b.x, 0.0)) * 0.5


## La separación más corta con la que esas naves caben en sus puestos sin
## estorbarse: el Crisol pide mucha más que un grupo de Ascuas.
static func separacion_minima(tipo: Tipo, medidas: PackedVector2Array) -> float:
	var minima := 0.0
	var unidad := puestos(tipo, medidas.size(), 1.0)
	for i in medidas.size():
		for j in i:
			var hace_falta := hueco_minimo(medidas[i], medidas[j]) + HOLGURA_PUESTOS
			if tipo == Tipo.COLUMNA:
				minima = maxf(minima, hace_falta / HUECO_COLUMNA)
				continue
			# Entre ejes de los dos cascos; los puestos se abren en proporción.
			var ejes := hace_falta + (medidas[i].x + medidas[j].x) * 0.5
			var rectas := _rectas(medidas[i], medidas[j])
			var x := absf(unidad[i].x - unidad[j].x)
			var z := absf(unidad[i].z - unidad[j].z)
			if x > 0.0 and z * ejes / x <= rectas:
				minima = maxf(minima, ejes / x)
			else:
				# (x·s)² + (z·s − rectas)² = ejes²
				var a := x * x + z * z
				var b := z * rectas
				minima = maxf(minima, (b + sqrt(maxf(b * b - a * (rectas * rectas - ejes * ejes), 0.0))) / a)
	return minima


## Rumbo final (rotation.y) que pide un arrastre en el plano. Varias naves: el
## arrastre es el frente, de babor a estribor, y miran perpendicular a él. El
## lado depende solo del sentido del arrastre, nunca de dónde esté la flota, así
## que se puede pedir cualquier dirección. Una sola: mira hacia donde se arrastra.
static func rumbo_arrastre(arrastre: Vector3, una_sola: bool) -> float:
	return MotorNave.rumbo_de(arrastre if una_sola else Vector3.UP.cross(arrastre))


## La formación que pide un arrastre en el agua desde `desde`: el largo del
## arrastre es su ancho, entre las separaciones `limites` y nunca menos de la que
## piden las naves por sus `medidas`, en orden de puesto. Una sola nave va a `desde` y conserva `separacion`.
## Devuelve centro, rumbo, separacion, ancho y puestos (en el mundo).
static func frente(tipo: Tipo, desde: Vector3, arrastre: Vector3, medidas: PackedVector2Array, separacion: float, limites: Vector2) -> Dictionary:
	var n := medidas.size()
	var una := n == 1
	var rumbo := rumbo_arrastre(arrastre, una)
	var ancho_unidad := ancho(tipo, n, 1.0)
	# Más largo que la formación más abierta no sirve: el centro se iría lejos.
	arrastre = arrastre.limit_length(limites.y * maxf(ancho_unidad, 1.0))
	if ancho_unidad > 0.01:
		separacion = clampf(arrastre.length() / ancho_unidad, limites.x, limites.y)
	separacion = maxf(separacion, separacion_minima(tipo, medidas))
	var centro := desde if una else desde + arrastre * 0.5
	var lista := puestos(tipo, n, separacion, medidas)
	for i in n:
		lista[i] = centro + Basis(Vector3.UP, rumbo) * lista[i]
	return {"centro": centro, "rumbo": rumbo, "separacion": separacion, "ancho": arrastre.length(), "puestos": lista}


## El dibujo de Mariano: 1 en el centro y los demás en las cuatro diagonales,
## 2 delante a estribor, 3 delante a babor, 4 detrás a estribor, 5 detrás a
## babor. Con más naves, otro anillo más afuera en las mismas diagonales.
static func _escolta(n: int, s: float) -> Array[Vector3]:
	var lista: Array[Vector3] = [Vector3.ZERO]
	var diagonales := [Vector3(1, 0, -1), Vector3(-1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]
	var anillo := 1
	while lista.size() < n:
		for dg in diagonales:
			if lista.size() >= n:
				break
			lista.append(dg * s * 0.8 * anillo)
		anillo += 1
	lista.resize(n)
	return lista


## Punta de flecha: 1 en la punta, y cada fila hacia atrás abre a los dos
## lados, primero estribor (2, 4…) y luego babor (3, 5…).
static func _cuna(n: int, s: float) -> Array[Vector3]:
	var lista: Array[Vector3] = [Vector3.ZERO]
	var fila := 1
	while lista.size() < n:
		lista.append(Vector3(s * fila, 0, s * 0.8 * fila))
		if lista.size() < n:
			lista.append(Vector3(-s * fila, 0, s * 0.8 * fila))
		fila += 1
	return lista


## En línea de frente: 1 en el centro, y a los lados alternando.
static func _linea(n: int, s: float) -> Array[Vector3]:
	var lista: Array[Vector3] = [Vector3.ZERO]
	var i := 1
	while lista.size() < n:
		lista.append(Vector3(s * i, 0, 0))
		if lista.size() < n:
			lista.append(Vector3(-s * i, 0, 0))
		i += 1
	return lista


## En fila de a uno: 1 en el centro, y alternando delante y detrás. El hueco
## entre naves tiene en cuenta su largo (un Crisol mide 180 m, un Ascua 15).
static func _columna(n: int, s: float, medidas: PackedVector2Array) -> Array[Vector3]:
	var largo := func(i: int) -> float: return medidas[i].y if i < medidas.size() else s * 0.5
	var entre := s * HUECO_COLUMNA
	var lista: Array[Vector3] = [Vector3.ZERO]
	var delante: float = largo.call(0) * 0.5
	var detras: float = largo.call(0) * 0.5
	var i := 1
	while i < n:
		var l: float = largo.call(i)
		if i % 2 == 1:
			delante += entre + l * 0.5
			lista.append(Vector3(0, 0, -delante))
			delante += l * 0.5
		else:
			detras += entre + l * 0.5
			lista.append(Vector3(0, 0, detras))
			detras += l * 0.5
		i += 1
	return lista


static func _despliegue(n: int, s: float) -> Array[Vector3]:
	var lista: Array[Vector3] = []
	for i in mini(n, _DESPLIEGUE.size()):
		var p: Vector2 = _DESPLIEGUE[i]
		lista.append(Vector3(p.x, 0, p.y) * s)
	# Las que sobran, en una línea detrás.
	var extra := n - lista.size()
	for j in extra:
		var lado := (j % 2) * 2 - 1
		lista.append(Vector3(lado * s * 0.6 * ((j >> 1) + 1), 0, s * 1.2))
	return lista
