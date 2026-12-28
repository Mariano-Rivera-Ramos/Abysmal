## Un sonido del juego: sus tomas, su volumen y desde qué distancia se oye entero.
## Los suelta `Sonidos.tocar`.
@tool
class_name SonidoDef
extends Resource

## Casi iguales, para que no canse al repetirse.
@export var tomas: Array[AudioStream] = []
@export_range(-24.0, 6.0, 0.5, "suffix:dB") var volumen: float = 0.0
## De la cámara al sonido: hasta aquí se oye entero; al doble, 6 dB menos.
@export_range(10.0, 10000.0, 10.0, "suffix:m") var metros_pleno: float = 500.0
## Segundo de la toma en el que revienta, para casarlo con lo que se ve.
@export_range(0.0, 10.0, 0.001, "suffix:s") var golpe: float = 0.0
@export var bus: StringName = &"Explosiones"

var _ultima := -1


## Una toma al azar, nunca la misma dos veces seguidas.
func otra_toma() -> AudioStream:
	if tomas.is_empty():
		return null
	if _ultima < 0 or tomas.size() == 1:
		_ultima = randi() % tomas.size()
	else:
		_ultima = (_ultima + randi_range(1, tomas.size() - 1)) % tomas.size()
	return tomas[_ultima]
