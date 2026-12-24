## Glosario del juego: a la izquierda, los temas; en el centro, el texto del tema;
## a la derecha, una pantallita para practicarlo (PracticaFormaciones) con los
## dibujos que se pulsan justo encima, para ver moverse las naves al pulsarlos, y
## debajo la ficha del pulsado. Los textos están en datos/glosario/ (TemaGlosario,
## FichaGlosario).
##
## Se abre desde el título o, con la batalla en pausa detrás, con su botón de ayuda
## (HudBatalla.abrir_glosario).
##
## Teclas: 1-9 la ficha de ese número, como en batalla; Esc vuelve a donde se abrió.
##
## Capturas: godot --path . res://escenas/glosario.tscn -- --capturas=<carpeta>
extends Control

const TITULO := "res://escenas/titulo.tscn"
const TEMA := preload("res://datos/temas/astillero_forja.tres")
const INDICE := preload("res://datos/glosario/glosario.tres")
const C_TEXTO := Color(0.72, 0.82, 0.85)
const AYUDA := "Naves   ·   Clic: elegir una   ·   Arrastrar: elegir varias (Mayús suma)   ·   Clic derecho: mover en sigilo   ·   Doble clic derecho: a toda máquina   ·   Arrastrar con el derecho: trazar el frente\nCámara   ·   WASD o flechas: mover   ·   Izquierdo y derecho a la vez: arrastrar el mapa   ·   Rueda: acercar   ·   Botón central: girar   ·   F: ir a lo elegido"

## Lo que cierra el glosario abierto sobre una batalla. Vacío: se vuelve al título.
var volver_a_batalla := Callable()
var tema_abierto: TemaGlosario
var ficha_abierta: FichaGlosario
var practica: PracticaFormaciones
var botones_ficha: Array[Button] = []

var _botones_tema := {}
var _titulo: Label
var _texto: RichTextLabel
var _dibujos: HBoxContainer
var _derecha: Control
var _ficha_titulo: Label
var _ficha_texto: RichTextLabel


func _ready() -> void:
	theme = TEMA
	_construir()
	abrir_tema(INDICE.primero_con_texto())
	if volver_a_batalla.is_valid():
		return  # la ventana y las capturas son cosa de la batalla
	var carpeta: String = preload("res://escenas/escena_mapa.gd")._argumento("--capturas")
	if carpeta != "":
		_capturar(carpeta)
	else:
		get_window().mode = Window.MODE_MAXIMIZED


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		volver()
	elif e is InputEventKey and e.pressed and not e.echo:
		var i: int = e.keycode - KEY_1
		if i >= 0 and i < mini(botones_ficha.size(), 9):
			abrir_ficha(tema_abierto.fichas[i])


func volver() -> void:
	if volver_a_batalla.is_valid():
		volver_a_batalla.call()
	else:
		volver_al_titulo()


func volver_al_titulo() -> void:
	get_tree().change_scene_to_file(TITULO)


# --- Contenido ------------------------------------------------------------------

func abrir_tema(t: TemaGlosario) -> void:
	tema_abierto = t
	# Sin señal, el ButtonGroup no suelta a los demás: se pone cada uno.
	for otro: TemaGlosario in _botones_tema:
		_botones_tema[otro].set_pressed_no_signal(otro == t)
	_titulo.text = t.titulo
	_texto.text = t.texto
	for b in botones_ficha:
		b.queue_free()
	botones_ficha.clear()
	var solo_una := ButtonGroup.new()
	for f in t.fichas:
		var b := _boton_ficha(f)
		b.button_group = solo_una
		_dibujos.add_child(b)
		botones_ficha.append(b)
	_derecha.visible = not t.fichas.is_empty()
	if not t.fichas.is_empty():
		abrir_ficha(t.fichas[0])
		practica.encuadrar()


func abrir_ficha(f: FichaGlosario) -> void:
	ficha_abierta = f
	for i in botones_ficha.size():
		botones_ficha[i].set_pressed_no_signal(tema_abierto.fichas[i] == f)
	_ficha_titulo.text = f.titulo
	_ficha_texto.text = f.texto
	practica.practicar(f)
	practica.grab_focus()


# --- Construcción ---------------------------------------------------------------

func _construir() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(0.0, 0.012, 0.018)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var fila := HBoxContainer.new()
	fila.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
	fila.add_theme_constant_override(&"separation", 16)
	add_child(fila)
	fila.add_child(_crear_indice())
	fila.add_child(_crear_centro())
	_derecha = _crear_derecha()
	fila.add_child(_derecha)


func _crear_indice() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	var en_batalla := volver_a_batalla.is_valid()
	var salir := Button.new()
	salir.text = "‹  Batalla" if en_batalla else "‹  Título"
	salir.tooltip_text = "Seguir la batalla donde estaba (Esc)" if en_batalla else "Volver a la pantalla de título (Esc)"
	salir.custom_minimum_size = Vector2(0, 40)
	salir.pressed.connect(volver)
	v.add_child(salir)
	v.add_child(_etiqueta(INDICE.titulo.to_upper(), &"Titulo"))
	v.add_child(HSeparator.new())
	var solo_uno := ButtonGroup.new()
	for t in INDICE.subtemas:
		v.add_child(_entrada(t, solo_uno))
	return _panel(_con_barra(v), 230.0)


## Un tema del índice. Si tiene subtemas, se pliega y despliega al pulsarlo.
func _entrada(t: TemaGlosario, solo_uno: ButtonGroup) -> Control:
	var b := Button.new()
	b.text = t.titulo
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.toggle_mode = true
	b.disabled = t.pendiente()
	if b.disabled:
		b.text += "  ·  pronto"
	if t.subtemas.is_empty():
		b.button_group = solo_uno
		b.pressed.connect(abrir_tema.bind(t))
		_botones_tema[t] = b
		return b
	var hijos := VBoxContainer.new()
	for s in t.subtemas:
		hijos.add_child(_entrada(s, solo_uno))
	var sangria := MarginContainer.new()
	sangria.add_theme_constant_override(&"margin_left", 18)
	sangria.add_child(hijos)
	b.toggled.connect(func(abierto: bool) -> void:
		b.text = ("▾  " if abierto else "▸  ") + t.titulo
		sangria.visible = abierto)
	b.button_pressed = true
	var v := VBoxContainer.new()
	v.add_child(b)
	v.add_child(sangria)
	return v


func _crear_centro() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 18)
	_titulo = _etiqueta("", &"Titulo")
	_titulo.add_theme_font_size_override(&"font_size", 34)
	v.add_child(_titulo)
	_texto = _parrafos(18)
	v.add_child(_texto)
	var p := _panel(_con_barra(v), 360.0)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p


func _crear_derecha() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 16)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_stretch_ratio = 1.5
	var arriba := VBoxContainer.new()
	var cabecera := HBoxContainer.new()
	var rotulo := _etiqueta("PRACTICA", &"Subtitulo")
	rotulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecera.add_child(rotulo)
	var todas := Button.new()
	todas.text = "Elegir todas"
	todas.tooltip_text = "Las órdenes vuelven a ser para la flota entera"
	cabecera.add_child(todas)
	arriba.add_child(cabecera)
	_dibujos = HBoxContainer.new()
	_dibujos.add_theme_constant_override(&"separation", 6)
	arriba.add_child(_dibujos)
	practica = PracticaFormaciones.new()
	practica.size_flags_vertical = Control.SIZE_EXPAND_FILL
	todas.pressed.connect(practica.elegir_todas)
	arriba.add_child(practica)
	var ayuda := _etiqueta(AYUDA, &"Subtitulo")
	ayuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ayuda.custom_minimum_size = Vector2(400, 0)
	arriba.add_child(ayuda)
	var marco := _panel(arriba, 420.0)
	marco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	marco.size_flags_stretch_ratio = 3.0
	v.add_child(marco)

	var ficha := VBoxContainer.new()
	ficha.add_theme_constant_override(&"separation", 10)
	_ficha_titulo = _etiqueta("", &"Titulo")
	ficha.add_child(_ficha_titulo)
	_ficha_texto = _parrafos(16)
	ficha.add_child(_ficha_texto)
	var abajo := _panel(_con_barra(ficha), 420.0)
	abajo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(abajo)
	return v


func _boton_ficha(f: FichaGlosario) -> Button:
	var b := Button.new()
	b.theme_type_variation = &"Recuadro"
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(0, 116)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = "%s (tecla %d)" % [f.titulo, tema_abierto.fichas.find(f) + 1]
	b.pressed.connect(abrir_ficha.bind(f))
	var dibujo := _dibujo(f)
	dibujo.offset_bottom = -26
	b.add_child(dibujo)
	var nombre := _etiqueta(f.titulo, &"")
	nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nombre.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	nombre.offset_top = -30
	nombre.add_theme_font_size_override(&"font_size", 14)
	b.add_child(nombre)
	return b


## El dibujo de `f`, para llenar el control en el que se ponga.
func _dibujo(f: FichaGlosario) -> Control:
	var d: Control
	if f is FichaCamara:
		d = DibujoCamara.new()
		d.gesto = f.gesto
	else:
		d = DibujoFormacion.new()
		d.ficha = f
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	return d


func _panel(contenido: Control, ancho: float) -> PanelContainer:
	var margen := MarginContainer.new()
	for lado in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margen.add_theme_constant_override(lado, 8)
	margen.add_child(contenido)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(ancho, 0)
	p.add_child(margen)
	return p


func _con_barra(contenido: Control) -> ScrollContainer:
	contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.add_child(contenido)
	return s


func _etiqueta(t: String, variante: StringName) -> Label:
	var l := Label.new()
	l.text = t
	l.theme_type_variation = variante
	return l


func _parrafos(tamano: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override(&"normal_font_size", tamano)
	r.add_theme_color_override(&"default_color", C_TEXTO)
	r.add_theme_constant_override(&"line_separation", 4)
	return r


# --- Capturas -------------------------------------------------------------------

## Cada control de la cámara, ya usado; cada formación recién elegida y ya formada;
## la flota en marcha, el frente que se traza, el recuadro de elegir, dos naves aparte y la pantalla
## en una ventana pequeña.
func _capturar(carpeta: String) -> void:
	DirAccess.make_dir_recursive_absolute(carpeta)
	get_window().size = Vector2i(1920, 1080)
	await _foto(carpeta, "camara_1_mover", 14.0)
	abrir_ficha(tema_abierto.fichas[1])
	practica._gui_input(_arrastre(Vector2(-120, 60), MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT))
	await _foto(carpeta, "camara_2_arrastrar", 0.5)
	abrir_ficha(tema_abierto.fichas[2])
	for k in 6:
		practica._gui_input(_clic(Vector2.ZERO, true, MOUSE_BUTTON_WHEEL_DOWN))
	await _foto(carpeta, "camara_3_acercar", 0.5)
	abrir_ficha(tema_abierto.fichas[3])
	practica._gui_input(_arrastre(Vector2(150, -170), MOUSE_BUTTON_MASK_MIDDLE))
	await _foto(carpeta, "camara_4_girar", 0.5)
	abrir_ficha(tema_abierto.fichas[4])
	practica.seleccion.assign([practica.motores[3]])
	var f_pulsada := InputEventKey.new()
	f_pulsada.keycode = KEY_F
	f_pulsada.pressed = true
	practica._gui_input(f_pulsada)
	await _foto(carpeta, "camara_5_ir_a_la_nave", 0.5)
	abrir_tema(preload("res://datos/glosario/tema_formaciones.tres"))
	for i in tema_abierto.fichas.size():
		var f := tema_abierto.fichas[i]
		abrir_ficha(f)
		await _foto(carpeta, "%02d_%s" % [i + 1, f.titulo.to_snake_case()], 14.0)
	abrir_ficha(tema_abierto.fichas[1])
	practica.ordenar(Vector3(80, 0, -60))
	practica.acelerar()
	await _foto(carpeta, "06_en_marcha", 4.0)
	var medio := practica.size * 0.5
	practica._gui_input(_clic(medio + Vector2(-110, 40), true))
	practica._raton = medio + Vector2(130, 20)
	await _foto(carpeta, "07_trazando_el_frente", 0.5)
	practica._gui_input(_clic(practica._raton, false))
	practica._gui_input(_clic(medio - Vector2(150, 110), true, MOUSE_BUTTON_LEFT))
	practica._recuadro.estirar(medio + Vector2(150, 110))
	await _foto(carpeta, "08_recuadro", 0.5)
	practica._recuadro.cancelar()
	practica.seleccion.assign(practica.motores.slice(2))
	practica.ordenar(Vector3(-90, 0, 60), NAN, GrupoFlota.TODA)
	await _foto(carpeta, "09_dos_aparte", 3.0)
	get_window().size = Vector2i(1152, 648)
	await _foto(carpeta, "10_ventana_pequena", 0.5)
	get_tree().quit()


func _clic(pos: Vector2, pulsado: bool, boton := MOUSE_BUTTON_RIGHT) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = boton
	e.position = pos
	e.pressed = pulsado
	return e


func _arrastre(pixeles: Vector2, botones: int) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.position = practica.size * 0.5
	e.relative = pixeles
	e.button_mask = botones
	return e


func _foto(carpeta: String, nombre: String, espera: float) -> void:
	await get_tree().create_timer(espera).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(carpeta.path_join(nombre + ".png"))
