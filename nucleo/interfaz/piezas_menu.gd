## Piezas comunes de las pantallas de menú (título, rango, escaramuza y editor de naves):
## los mismos textos, botones y colores en todas.
class_name PiezasMenu
extends RefCounted

const C_LOGO := Color(0.86, 0.93, 0.95)
const C_TEXTO := Color(0.62, 0.72, 0.75)
const C_BRASA := Color(1.0, 0.55, 0.25)
const C_CARMESI := Color(0.95, 0.16, 0.1)
## Lo tuyo y lo enemigo en los mapas y en el HUD.
const C_PROPIO := Color(0.25, 0.82, 0.88)
const C_ENEMIGO := Color(1.0, 0.54, 0.16)


static func texto(t: String, tamano: int, color: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override(&"font_size", tamano)
	l.add_theme_color_override(&"font_color", color)
	return l


static func boton(texto_: String, accion: Callable, ancho := 0.0) -> Button:
	var b := Button.new()
	b.text = texto_
	b.custom_minimum_size = Vector2(ancho, 44)
	b.add_theme_font_size_override(&"font_size", 17)
	marcar_foco(b)
	b.pressed.connect(accion)
	return b


## Un borde en el botón con el foco: el tema no lo marca, y los menús se manejan
## también con teclado o mando.
static func marcar_foco(b: Button) -> void:
	var foco := StyleBoxFlat.new()
	foco.draw_center = false
	foco.border_color = C_BRASA
	foco.set_border_width_all(2)
	b.add_theme_stylebox_override(&"focus", foco)


## Una fila de botones de los que solo hay uno pulsado. `valores`: valor ->
## [texto, ayuda]. Añade a `refrescos` lo que marca el botón de `actual`.
static func opciones(valores: Dictionary, actual: Callable, elegir: Callable, refrescos: Array[Callable]) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 6)
	for valor in valores:
		var b := boton(valores[valor][0], elegir.bind(valor))
		b.tooltip_text = valores[valor][1]
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
		refrescos.append(func(): b.set_pressed_no_signal(actual.call() == valor))
	return h


## La fila de opciones con los tres niveles de dificultad.
static func dificultades(actual: Callable, elegir: Callable, refrescos: Array[Callable]) -> HBoxContainer:
	var niveles := {}
	for i in AjustesBatalla.PERFILES.size():
		var p := AjustesBatalla.PERFILES[i]
		niveles[i] = [p.nombre, p.descripcion]
	return opciones(niveles, actual, elegir, refrescos)


## El fondo casi negro de las pantallas sin escena detrás.
static func fondo() -> ColorRect:
	var f := ColorRect.new()
	f.color = Color(0.0, 0.012, 0.018)
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


## Pantalla negra con el rótulo de carga, oculta hasta que haga falta.
static func telon() -> ColorRect:
	var t := ColorRect.new()
	t.color = Color.BLACK
	t.visible = false
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bajando := texto("Descendiendo…", 24, C_TEXTO)
	bajando.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	bajando.grow_horizontal = Control.GROW_DIRECTION_BOTH
	t.add_child(bajando)
	return t


## Cambia de escena. Preparar un mapa tarda un momento: el telón se dibuja antes.
static func ir(telon_: ColorRect, escena: String) -> void:
	if telon_.visible:
		return
	telon_.visible = true
	var arbol := telon_.get_tree()
	await arbol.process_frame
	await arbol.process_frame
	arbol.change_scene_to_file(escena)
