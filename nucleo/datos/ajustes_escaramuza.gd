## Lo elegido para la escaramuza: las dos flotas, el mapa y la dificultad. Lo
## escribe la pantalla de escaramuza y lo lee la batalla. Dura mientras el juego
## está abierto: al volver a la pantalla sigue lo último que se eligió.
class_name AjustesEscaramuza
extends RefCounted

## Cada flota lleva un Crisol y, como mucho, estas otras naves.
const MAX_ESCOLTAS := 6
const CRISOL := preload("res://datos/cascos/forja/diseno_crisol.tres")
## Naves que se pueden elegir de escolta, de la más grande a la más chica.
const ESCOLTAS: Array[DisenoNave] = [
	preload("res://datos/cascos/forja/diseno_martillo.tres"),
	preload("res://datos/cascos/forja/diseno_ascua.tres"),
]
const SEMILLA_MAX := 9999

## Cuántas naves de cada una de ESCOLTAS.
static var propias: Array[int] = [2, 4]
static var enemigas: Array[int] = [2, 4]
static var semilla := 1
static var simetria := MapaAbismo.Simetria.GIRO
static var lado: float = MapaEscaramuza.TAMANOS["Mediano"]
## Índice de PERFILES: 0 Couch General, 1 Comandante, 2 Abisal.
static var dificultad := 1


static func total(cuenta: Array[int]) -> int:
	var n := 0
	for c in cuenta:
		n += c
	return n


## Suma o quita naves de un tipo sin pasar del tope. Devuelve si cambió algo.
static func cambiar(cuenta: Array[int], i: int, cuantas: int) -> bool:
	if cuenta[i] + cuantas < 0 or total(cuenta) + cuantas > MAX_ESCOLTAS:
		return false
	cuenta[i] += cuantas
	return true


## Las escoltas de una flota, en orden de tamaño. El Crisol va aparte.
static func escoltas(cuenta: Array[int]) -> Array[DisenoNave]:
	var lista: Array[DisenoNave] = []
	for i in ESCOLTAS.size():
		for k in cuenta[i]:
			lista.append(ESCOLTAS[i])
	return lista


static func crear_mapa() -> MapaEscaramuza:
	return MapaEscaramuza.crear(semilla, simetria, lado)
