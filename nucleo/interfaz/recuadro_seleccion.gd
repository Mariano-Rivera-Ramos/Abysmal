## Elegir naves con el botón izquierdo, igual en la batalla (prueba_movimiento.gd) y
## en la práctica del glosario: un clic elige la que se ve más cerca; arrastrando,
## las que caen dentro del recuadro, que es este panel.
class_name RecuadroSeleccion
extends Panel

## Píxeles: para que un clic cuente como recuadro y para acertar a una nave.
const MINIMO := 8.0
const MARGEN_CLIC := 40.0

var _desde: Variant = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(DibujoOrdenes.COLOR_SELECCION, 0.08)
	estilo.border_color = Color(DibujoOrdenes.COLOR_SELECCION, 0.9)
	estilo.set_border_width_all(1)
	add_theme_stylebox_override(&"panel", estilo)


func empezar(pos: Vector2) -> void:
	_desde = pos


## ¿Está pulsado el botón izquierdo desde `empezar`?
func activo() -> bool:
	return _desde != null


func estirar(hasta: Vector2) -> void:
	if not activo():
		return
	var r := _zona(hasta)
	visible = r.size.length() > MINIMO
	position = r.position
	size = r.size


func cancelar() -> void:
	_desde = null
	visible = false


## Suelta el botón en `pos` y devuelve las naves de `motores` elegidas; con
## `sumar` (Mayús), además de las que ya había en `seleccion`.
func soltar(pos: Vector2, motores: Array[MotorNave], camara: Camera3D, seleccion: Array[MotorNave], sumar: bool) -> Array[MotorNave]:
	var r := _zona(pos)
	cancelar()
	var tocadas: Array[MotorNave] = []
	if r.size.length() > MINIMO:
		for m in motores:
			var p := m.nave.global_position
			if not camara.is_position_behind(p) and r.has_point(camara.unproject_position(p)):
				tocadas.append(m)
	else:
		var cerca := MotorNave.mas_cercana_en_pantalla(motores, camara, pos, MARGEN_CLIC)
		if cerca:
			tocadas.append(cerca)
	if not sumar:
		return tocadas
	var todas: Array[MotorNave] = seleccion.duplicate()
	for m in tocadas:
		if not m in todas:
			todas.append(m)
	return todas


func _zona(hasta: Vector2) -> Rect2:
	return Rect2(_desde, hasta - _desde).abs()
