## Un clic que cuenta al soltar el botón, para apuntar con el ratón (PunteriaBengalas,
## PunteriaAliento). Si entretanto se pulsa el otro botón, es que se está moviendo el
## mapa (MandoCamara) y no cuenta.
class_name ClicRaton
extends RefCounted

## Ajeno: no es de un clic empezado aquí. A medias: falta soltar.
enum Paso { AJENO, A_MEDIAS, HECHO }

## La pulsación fue la segunda de un doble clic (al soltar, Godot no lo dice).
var doble := false

## Botón pulsado y aún sin soltar.
var _boton := MOUSE_BUTTON_NONE


## En qué paso del clic, izquierdo o derecho, deja `e`.
func paso(e: InputEvent) -> Paso:
	if not (e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]):
		return Paso.AJENO
	if MandoCamara.ambos_botones(e):
		olvidar()
		return Paso.AJENO
	if e.pressed:
		_boton = e.button_index
		doble = e.double_click
		return Paso.A_MEDIAS
	if e.button_index != _boton:
		return Paso.AJENO
	olvidar()
	return Paso.HECHO


## Olvida el clic que hubiera a medias.
func olvidar() -> void:
	_boton = MOUSE_BUTTON_NONE
