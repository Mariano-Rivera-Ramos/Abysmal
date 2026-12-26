## «Admiral – Select Rank»: se elige la dificultad antes de Atacar o Defender. Una
## columna por rango, con sus reglas arriba y, abajo, un dibujo animado de cómo se
## comporta el enemigo (DibujoRango), con el aspecto del glosario. Pulsar una columna
## empieza la batalla. Los textos están en datos/rangos/ (RangoDef); lo que el juego
## aún no cumple sale como «pronto».
##
## Se maneja con el ratón, las flechas e Intro, o el mando; Esc vuelve al título.
##
## Capturas: godot --path . res://escenas/seleccion_rango.tscn -- --capturas=<carpeta>
extends Control

const TITULO := "res://escenas/titulo.tscn"
const TEMA := preload("res://datos/temas/astillero_forja.tres")
const PERFILES := preload("res://escenas/escena_mapa.gd").PERFILES
## En el mismo orden que PERFILES.
const RANGOS: Array[RangoDef] = [
	preload("res://datos/rangos/armchair.tres"),
	preload("res://datos/rangos/staff.tres"),
	preload("res://datos/rangos/linea.tres"),
]
const PRONTO := "  ·  pronto"
const C_LOGO := PiezasMenu.C_LOGO
const C_TEXTO := PiezasMenu.C_TEXTO
## Brillo de las columnas sin marcar.
const APAGADA := Color(1.0, 1.0, 1.0, 0.6)

var botones: Array[Button] = []
var volver: Button

var _telon: ColorRect


func _ready() -> void:
	theme = TEMA
	_construir()
	botones[AjustesBatalla.dificultad].grab_focus()
	var carpeta: String = preload("res://escenas/escena_mapa.gd")._argumento("--capturas")
	if carpeta != "":
		_capturar(carpeta)
	else:
		get_window().mode = Window.MODE_MAXIMIZED


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_ir(TITULO)


func elegir(i: int) -> void:
	AjustesBatalla.dificultad = i
	_ir(AjustesBatalla.escena)


func _ir(escena: String) -> void:
	PiezasMenu.ir(_telon, escena)


# --- Construcción ---------------------------------------------------------------

func _construir() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(0.0, 0.012, 0.018)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	col.add_theme_constant_override(&"separation", 10)
	add_child(col)
	for t in [PiezasMenu.texto("ADMIRAL", 48, C_LOGO), PiezasMenu.texto("–  Select Rank  –", 22, PiezasMenu.C_BRASA)]:
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(t)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override(&"separation", 16)
	fila.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fila)
	for i in RANGOS.size():
		var b := _columna(i)
		fila.add_child(b)
		botones.append(b)
	volver = PiezasMenu.boton("‹  Título", _ir.bind(TITULO), 150)
	volver.tooltip_text = "Volver a la pantalla de título (Esc)"
	volver.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(volver)
	_telon = PiezasMenu.telon()
	add_child(_telon)


## Una columna entera es un botón. El ratón y el teclado comparten la misma marca
## (el foco), así nunca hay dos encendidas.
func _columna(i: int) -> Button:
	var r := RANGOS[i]
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	var nombre := PiezasMenu.texto(PERFILES[i].nombre, 32, C_LOGO)
	nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nombre)
	for regla in r.reglas:
		v.add_child(_linea("–  " + regla, r.reglas[regla]))
	v.add_child(HSeparator.new())
	var conducta := _linea(r.conducta_texto, r.conducta_lista)
	conducta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(conducta)
	var dibujo := DibujoRango.new()
	dibujo.conducta = r.conducta
	dibujo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(dibujo)
	var margen := MarginContainer.new()
	margen.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margen.add_theme_constant_override(lado, 16)
	margen.add_child(v)

	var b := Button.new()
	b.theme_type_variation = &"Recuadro"
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = PERFILES[i].descripcion
	b.add_child(margen)
	# Los clics son para el botón, no para lo que lleva dentro.
	margen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c: Control in margen.find_children("*", "Control", true, false):
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	PiezasMenu.marcar_foco(b)
	margen.modulate = APAGADA
	b.focus_entered.connect(func() -> void: margen.modulate = Color.WHITE)
	b.focus_exited.connect(func() -> void: margen.modulate = APAGADA)
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(elegir.bind(i))
	return b


func _linea(texto: String, lista: bool) -> Label:
	var l := PiezasMenu.texto(texto if lista else texto + PRONTO, 19, C_LOGO if lista else C_TEXTO)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# --- Capturas -------------------------------------------------------------------

## Cada rango marcado, en momentos distintos de los dibujos, y una ventana pequeña.
func _capturar(carpeta: String) -> void:
	DirAccess.make_dir_recursive_absolute(carpeta)
	get_window().size = Vector2i(1920, 1080)
	for i in botones.size():
		botones[i].grab_focus()
		await _foto(carpeta, "%d_%s" % [i + 1, PERFILES[i].nombre.to_snake_case()], 2.7)
	get_window().size = Vector2i(1152, 648)
	await _foto(carpeta, "4_ventana_pequena", 0.5)
	get_tree().quit()


func _foto(carpeta: String, nombre: String, espera: float) -> void:
	await get_tree().create_timer(espera).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(carpeta.path_join(nombre + ".png"))
