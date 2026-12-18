## La frecuencia a la que una facción afina sus gemas: su color y su elemento.
@tool
class_name Afinacion
extends Resource

@export var nombre: String = "Sin afinar"
@export var elemento: Tipos.Elemento = Tipos.Elemento.NINGUNO
@export var color_emision: Color = Color(0.25, 0.85, 0.9)
@export var color_secundario: Color = Color(0.1, 0.3, 0.35)
## Multiplica la velocidad de pulso de todas las gemas afinadas así.
@export_range(0.1, 5.0, 0.01) var mult_pulso: float = 1.0
@export_multiline var filosofia: String = ""
