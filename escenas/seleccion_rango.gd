## «Admiral – Select Rank»: se elige la dificultad antes de Atacar o Defender. Una
## columna por rango, con sus reglas arriba y, abajo, una pantallita como la del
## glosario (PracticaRango) donde se ve cómo ataca el enemigo con la luz de ese rango.
## Su botón empieza la batalla. Los textos están en datos/rangos/ (RangoDef); lo que el
## juego aún no cumple sale como «pronto».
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
## Brillo de los textos de las columnas sin marcar.
const APAGADA := Color(1.0, 1.0, 1.0, 0.6)

var botones: Array[Button] = []
var columnas: Array[PanelContainer] = []
var practicas: Array[PracticaRango] = []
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
	add_child(PiezasMenu.fondo())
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
		columnas.append(_columna(i))
		fila.add_child(columnas[i])
	volver = PiezasMenu.boton("‹  Título", _ir.bind(TITULO), 150)
	volver.tooltip_text = "Volver a la pantalla de título (Esc)"
	var pie := HBoxContainer.new()
	pie.add_theme_constant_override(&"separation", 24)
	pie.add_child(volver)
	pie.add_child(PiezasMenu.texto("Las naves de la izquierda son tuyas: clic derecho para moverlas en sigilo, doble para ir a toda máquina.", 17, C_TEXTO))
	col.add_child(pie)
	_telon = PiezasMenu.telon()
	add_child(_telon)


## Una columna: nombre y reglas, la pantallita y el botón que empieza la batalla. El
## ratón y el teclado comparten la misma marca (el foco), así nunca hay dos encendidas.
func _columna(i: int) -> PanelContainer:
	var r := RANGOS[i]
	var textos := VBoxContainer.new()
	textos.add_theme_constant_override(&"separation", 8)
	var nombre := PiezasMenu.texto(PERFILES[i].nombre, 32, C_LOGO)
	nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	textos.add_child(nombre)
	for regla in r.reglas:
		textos.add_child(_linea("–  " + regla, r.reglas[regla]))
	textos.add_child(HSeparator.new())
	var conducta := _linea(r.conducta_texto, r.conducta_lista)
	conducta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	textos.add_child(conducta)
	# Ocupan lo mismo en las tres columnas para que las pantallitas queden a la par.
	textos.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var practica := PracticaRango.new(r.conducta, PERFILES[i])
	practica.custom_minimum_size.y = 160.0
	practica.size_flags_vertical = Control.SIZE_EXPAND_FILL
	practica.size_flags_stretch_ratio = 2.0
	practicas.append(practica)
	var b := PiezasMenu.boton("Elegir " + PERFILES[i].nombre, elegir.bind(i))
	botones.append(b)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 10)
	for c: Control in [textos, practica, b]:
		v.add_child(c)
	textos.modulate = APAGADA
	for c: Control in [practica, b]:
		c.focus_entered.connect(func() -> void: textos.modulate = Color.WHITE)
		c.focus_exited.connect(func() -> void: textos.modulate = APAGADA)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(v)
	panel.mouse_entered.connect(b.grab_focus)
	b.mouse_entered.connect(b.grab_focus)
	return panel


func _linea(texto: String, lista: bool) -> Label:
	var l := PiezasMenu.texto(texto if lista else texto + PRONTO, 19, C_LOGO if lista else C_TEXTO)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# --- Capturas -------------------------------------------------------------------

## Cada rango marcado en un momento distinto del bucle, y una ventana pequeña. Escribe
## también los FPS de cada momento.
func _capturar(carpeta: String) -> void:
	DirAccess.make_dir_recursive_absolute(carpeta)
	get_window().size = Vector2i(1920, 1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in botones.size():
		botones[i].grab_focus()
		await _foto(carpeta, "%d_%s" % [i + 1, PERFILES[i].nombre.to_snake_case()], 6.0)
	get_window().size = Vector2i(1152, 648)
	await _foto(carpeta, "4_ventana_pequena", 2.5)
	get_tree().quit()


func _foto(carpeta: String, nombre: String, espera: float) -> void:
	await get_tree().create_timer(espera).timeout
	await RenderingServer.frame_post_draw
	print("%s: %d FPS, %s" % [nombre, Engine.get_frames_per_second(), practicas.map(func(p: PracticaRango) -> String: return PracticaRango.Fase.keys()[p.fase])])
	get_viewport().get_texture().get_image().save_png(carpeta.path_join(nombre + ".png"))
