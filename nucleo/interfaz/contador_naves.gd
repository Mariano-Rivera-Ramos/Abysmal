## Cuántas naves de una clase lleva una flota de escaramuza: un botón para quitar,
## el número y otro para añadir. `cuenta` es la lista de AjustesEscaramuza, que
## cambia aquí mismo.
class_name ContadorNaves
extends HBoxContainer

## Quien lo use refresca los demás contadores de la flota: comparten el tope.
signal cambiado

var menos := Button.new()
var mas := Button.new()
var _numero := Label.new()
var _cuenta: Array[int]
var _clase: int


func _init(cuenta: Array[int], clase: int) -> void:
	_cuenta = cuenta
	_clase = clase
	add_theme_constant_override(&"separation", 8)
	menos.text = "−"
	menos.pressed.connect(_cambiar.bind(-1))
	mas.text = "+"
	mas.pressed.connect(_cambiar.bind(1))
	_numero.custom_minimum_size = Vector2(36, 0)
	_numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_numero.add_theme_font_size_override(&"font_size", 24)
	for c: Control in [menos, _numero, mas]:
		add_child(c)
	for b: Button in [menos, mas]:
		b.custom_minimum_size = Vector2(44, 44)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	refrescar()


func refrescar() -> void:
	_numero.text = str(_cuenta[_clase])
	menos.disabled = _cuenta[_clase] == 0
	mas.disabled = AjustesEscaramuza.total(_cuenta) >= AjustesEscaramuza.MAX_ESCOLTAS


func _cambiar(cuantas: int) -> void:
	if AjustesEscaramuza.cambiar(_cuenta, _clase, cuantas):
		cambiado.emit()
