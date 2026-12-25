## Lo elegido para la escaramuza: las dos flotas, la facción enemiga, el mapa y la
## dificultad. Tu facción se elige en el astillero (FlotaJugador.faccion). Lo
## escribe la pantalla de escaramuza y lo lee la batalla. Dura mientras el juego
## está abierto: al volver a la pantalla sigue lo último que se eligió.
class_name AjustesEscaramuza
extends RefCounted

## Cada flota lleva el Arca de su facción y, como mucho, estas otras naves.
const MAX_ESCOLTAS := 6
const SEMILLA_MAX := 9999

## La facción del enemigo, una de FlotaJugador.FACCIONES.
static var faccion_enemiga := &"forja"
## Cuántas escoltas de cada clase, de la más grande a la más chica. Valen para
## cualquier facción: al cambiarla, la flota conserva sus tamaños.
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


static func arca(faccion: StringName) -> DisenoNave:
	return FlotaJugador.fabrica(faccion)[0]


## Las escoltas de una flota, en orden de tamaño. El Arca va aparte.
static func escoltas(faccion: StringName, cuenta: Array[int]) -> Array[DisenoNave]:
	var clases := FlotaJugador.fabrica(faccion).slice(1)
	var lista: Array[DisenoNave] = []
	for i in clases.size():
		for k in cuenta[i]:
			lista.append(clases[i])
	return lista


static func crear_mapa() -> MapaEscaramuza:
	return MapaEscaramuza.crear(semilla, simetria, lado)
