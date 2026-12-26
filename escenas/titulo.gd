## Pantalla de título: la primera que se ve al arrancar el juego. Detrás, el
## Crisol en el dique del astillero (la misma escena, sin su interfaz); a la
## izquierda, el menú:
##   Jugar      la escaramuza. astillero.tscn: eliges los módulos de tus naves, y
##              de ahí pasas a las flotas y el mapa (escaramuza.tscn)
##   Escenarios otro menú aquí mismo:
##     Ataque   prueba_ui_batalla.tscn: tú atacas y la IA defiende su Crisol
##     Defensa  batalla_defensa.tscn: la IA ataca y tú defiendes el tuyo
##   Editor     editor.tscn: colocas naves de los dos bandos y las pruebas
##   Glosario   glosario.tscn: cómo funciona el juego, con prácticas
##   Dificultad seleccion_rango.tscn: cambia el rango
##   Salir
## Jugar y Escenarios pasan antes por el rango, solo hasta que se elige uno.
## Se maneja con el ratón, las flechas e Intro, o el mando. Bajo la nave, dos
## flechas (o izquierda y derecha) enseñan las demás de la Forja y las de Hadal: es
## solo para mirarlas, no cambia la flota. Al cambiar, la cámara se acerca o se
## aleja según su tamaño; arrastrar gira la nave y la rueda la acerca. Desde todas las
## escenas se vuelve aquí con Esc.
##
## Capturas: godot --path . res://escenas/titulo.tscn -- --capturas=<carpeta>
extends Node

const ASTILLERO := preload("res://escenas/astillero.tscn")
const TEMA := preload("res://datos/temas/astillero_forja.tres")
const RANGO := "res://escenas/seleccion_rango.tscn"
const TITULO := "res://escenas/titulo.tscn"
## `escena`: a dónde lleva ("" cierra el juego; TITULO entra o sale de los escenarios).
## `pide_rango`: si no hay rango elegido, se elige antes. `principal`: grande y encendida, para verla primero.
const ENTRADAS := [
	{"texto": "Jugar", "escena": "res://escenas/astillero.tscn", "pide_rango": true, "principal": true,
		"detalle": "Escaramuza: prepara tus naves en el astillero y elige\ndespués las dos flotas y un mapa igual para los dos."},
	{"texto": "Escenarios", "escena": TITULO, "pide_rango": true,
		"detalle": "Batallas ya preparadas: ataque y defensa."},
	{"texto": "Editor", "escena": "res://escenas/editor.tscn",
		"detalle": "Coloca las naves que quieras, tuyas y enemigas,\ny pruébalas. El enemigo se queda quieto."},
	{"texto": "Glosario", "escena": "res://escenas/glosario.tscn",
		"detalle": "Cómo funciona cada cosa, explicada y con naves\npara probarla."},
	{"texto": "Dificultad", "escena": RANGO,
		"detalle": "Cambia tu rango para la escaramuza y los escenarios."},
	{"texto": "Salir", "escena": "", "detalle": "Cerrar el juego."},
]
const ESCENARIOS := [
	{"texto": "Ataque", "escena": "res://escenas/prueba_ui_batalla.tscn",
		"detalle": "El Crisol enemigo espera tras la meseta con su escolta.\nEncuéntralo a oscuras y húndelo."},
	{"texto": "Defensa", "escena": "res://escenas/batalla_defensa.tscn",
		"detalle": "Una armada enemiga viene a por tu flota.\nAguanta y hunde su Crisol."},
	{"texto": "‹  Volver", "escena": TITULO, "detalle": "Volver al menú (Esc)."},
]
## Naves que se pueden enseñar en el dique; la primera es la que sale al arrancar.
const NAVES: Array[DisenoNave] = [
	preload("res://datos/cascos/forja/diseno_crisol.tres"),
	preload("res://datos/cascos/forja/diseno_martillo.tres"),
	preload("res://datos/cascos/forja/diseno_ascua.tres"),
	preload("res://datos/cascos/hadal/diseno_tenebrario.tres"),
	preload("res://datos/cascos/hadal/diseno_sepulcro.tres"),
	preload("res://datos/cascos/hadal/diseno_vigilia.tres"),
]
const C_LOGO := PiezasMenu.C_LOGO
const C_TEXTO := PiezasMenu.C_TEXTO
const C_BRASA := PiezasMenu.C_BRASA
const C_CARMESI := Color(0.95, 0.16, 0.1)
## Ámbar, el complementario del azul verdoso del agua.
const C_PRINCIPAL := Color(1.0, 0.62, 0.12)
const C_PRINCIPAL_FOCO := Color(1.0, 0.78, 0.36)
const C_LETRA_PRINCIPAL := Color(0.08, 0.03, 0.0)

## Si está abierto el menú de escenarios. Se conserva al ir a elegir rango o a una
## batalla, para volver a él.
static var en_escenarios := false

var botones: Array[Button] = []
var _lista: VBoxContainer
var _fondo: Node3D
var _i_nave := 0
var _nombre_nave: Label
var _version: Label
var _detalle: Label
var _telon: ColorRect
var _bajando: Label
var _saliendo := false


func _ready() -> void:
	_fondo = ASTILLERO.instantiate()
	_fondo.solo_fondo = true
	_fondo.flota_inicial = NAVES
	# La nave a la derecha y casi a oscuras: mandan los focos del dique y las gemas.
	_fondo._cabeceo = deg_to_rad(12.0)
	_fondo.vaiven = 0.3
	_fondo.periodo_vaiven = 90.0
	_fondo.desvio = 0.22
	add_child(_fondo)
	_fondo._luz_trabajo.light_energy = 0.25
	# Si se salió del rango sin elegir, se vuelve al menú principal.
	en_escenarios = en_escenarios and AjustesBatalla.elegida()
	_crear_menu()
	_mostrar_entradas(0)
	var carpeta: String = preload("res://escenas/escena_mapa.gd")._argumento("--capturas")
	if carpeta != "":
		_capturar(carpeta)
	else:
		get_window().mode = Window.MODE_MAXIMIZED


# --- La nave del dique --------------------------------------------------------------

## Pasa a la nave siguiente (1) o a la anterior (-1).
func cambiar_nave(paso: int) -> void:
	if _saliendo:
		return
	_i_nave = posmod(_i_nave + paso, NAVES.size())
	_nombre_nave.text = NAVES[_i_nave].casco.nombre.to_upper()
	_fondo.cambiar_con_zoom(_i_nave)


## Izquierda y derecha, del teclado o del mando. Va en _input para que el menú no
## se quede antes con ellas.
func _input(e: InputEvent) -> void:
	for d in [[&"ui_left", -1], [&"ui_right", 1]]:
		if e.is_action_pressed(d[0]):
			cambiar_nave(d[1])
			get_viewport().set_input_as_handled()
	if en_escenarios and not _saliendo and e.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_alternar_escenarios()


func _crear_selector(ui: Control) -> void:
	var bloque := VBoxContainer.new()
	# Centrado bajo la nave, que queda a la derecha del menú.
	bloque.anchor_left = 0.66
	bloque.anchor_right = 0.66
	bloque.anchor_top = 1.0
	bloque.anchor_bottom = 1.0
	bloque.offset_bottom = -24
	bloque.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bloque.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui.add_child(bloque)
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override(&"separation", 12)
	bloque.add_child(fila)
	var ayuda := PiezasMenu.texto("Arrastra para girarla, rueda para acercarla", 15, C_TEXTO)
	ayuda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bloque.add_child(ayuda)
	_nombre_nave = PiezasMenu.texto(NAVES[0].casco.nombre.to_upper(), 26, C_LOGO)
	_nombre_nave.custom_minimum_size = Vector2(220, 0)
	_nombre_nave.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for d in [["‹", -1, "Nave anterior (flecha izquierda)"], ["›", 1, "Nave siguiente (flecha derecha)"]]:
		var b := Button.new()
		b.text = d[0]
		b.tooltip_text = d[2]
		b.custom_minimum_size = Vector2(52, 48)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override(&"font_size", 28)
		b.pressed.connect(cambiar_nave.bind(d[1]))
		fila.add_child(b)
	fila.add_child(_nombre_nave)
	fila.move_child(_nombre_nave, 1)


# --- Menú -------------------------------------------------------------------------

func _crear_menu() -> void:
	var capa := CanvasLayer.new()
	add_child(capa)
	var ui := Control.new()
	ui.theme = TEMA
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(ui)

	# Sombra que entra por la izquierda, para leer el menú sobre la escena.
	var sombra := TextureRect.new()
	var degradado := GradientTexture2D.new()
	degradado.gradient = Gradient.new()
	degradado.gradient.colors = PackedColorArray([Color(0.0, 0.008, 0.012, 0.95), Color(0.0, 0.008, 0.012, 0.0)])
	degradado.fill_to = Vector2(1, 0)
	sombra.texture = degradado
	sombra.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sombra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sombra.anchor_right = 0.62
	sombra.anchor_bottom = 1.0
	ui.add_child(sombra)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.offset_left = 96
	col.add_theme_constant_override(&"separation", 6)
	ui.add_child(col)

	var letra := FontVariation.new()
	letra.base_font = TEMA.default_font
	letra.spacing_glyph = 16
	var logo := PiezasMenu.texto("ABYSMAL", 112, C_LOGO)
	logo.add_theme_font_override(&"font", letra)
	col.add_child(logo)
	var raya := ColorRect.new()
	raya.color = C_CARMESI
	raya.custom_minimum_size = Vector2(120, 3)
	raya.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(raya)
	col.add_child(PiezasMenu.texto("La oscuridad no es ausencia de mundo.\nEs un mundo que todavía no puedes comprender.", 18, C_TEXTO))
	col.add_child(_hueco(28))
	_lista = VBoxContainer.new()
	_lista.add_theme_constant_override(&"separation", 6)
	col.add_child(_lista)
	col.add_child(_hueco(20))
	_detalle = PiezasMenu.texto("", 17, C_TEXTO)
	# Alto de dos líneas: el menú no salta al cambiar de entrada.
	_detalle.custom_minimum_size = Vector2(0, 52)
	col.add_child(_detalle)

	_crear_selector(ui)

	_version = PiezasMenu.texto("v" + str(ProjectSettings.get_setting("application/config/version")), 15, C_TEXTO)
	_version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	ui.add_child(_version)

	_telon = ColorRect.new()
	_telon.color = Color.BLACK
	_telon.modulate.a = 0.0
	_telon.set_anchors_preset(Control.PRESET_FULL_RECT)
	_telon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_telon)
	_bajando = PiezasMenu.texto("Descendiendo…", 24, C_TEXTO)
	_bajando.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_bajando.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_telon.add_child(_bajando)


func _hueco(alto: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, alto)
	return c


## Pone en la lista el menú que toca y marca la entrada `marcada`.
func _mostrar_entradas(marcada: int) -> void:
	for b in botones:
		b.hide()
		b.queue_free()
	botones.clear()
	for e in ESCENARIOS if en_escenarios else ENTRADAS:
		var b := _entrada(e)
		_lista.add_child(b)
		botones.append(b)
	botones[marcada].grab_focus()


func _alternar_escenarios() -> void:
	en_escenarios = not en_escenarios
	# Al volver queda marcada Escenarios, la segunda.
	_mostrar_entradas(0 if en_escenarios else 1)


func _pulsar(e: Dictionary) -> void:
	if _saliendo:
		return
	if e.escena == RANGO or (e.get("pide_rango", false) and not AjustesBatalla.elegida()):
		# Después del rango se sigue a donde se iba; Escenarios se abre al volver aquí.
		en_escenarios = e.escena == TITULO
		AjustesBatalla.escena = TITULO if e.escena == RANGO else e.escena
		_ir(RANGO)
	elif e.escena == TITULO:
		_alternar_escenarios()
	else:
		_ir(e.escena)


## Una entrada del menú. El ratón y el teclado comparten la misma marca (el
## foco), así nunca hay dos encendidas.
func _entrada(e: Dictionary) -> Button:
	var apagado := StyleBoxFlat.new()
	apagado.bg_color = Color.TRANSPARENT
	apagado.border_color = Color(0.3, 0.21, 0.12)
	apagado.border_width_left = 2
	apagado.content_margin_left = 20
	apagado.content_margin_right = 20
	apagado.content_margin_top = 8
	apagado.content_margin_bottom = 8
	var encendido: StyleBoxFlat = apagado.duplicate()
	encendido.bg_color = Color(0.3, 0.07, 0.04, 0.4)
	encendido.border_color = C_BRASA
	encendido.border_width_left = 5
	encendido.content_margin_left = 28
	var letra := C_LOGO
	var letra_foco := C_BRASA
	var principal: bool = e.get("principal", false)
	if principal:
		apagado.bg_color = C_PRINCIPAL
		apagado.border_color = C_PRINCIPAL
		encendido.bg_color = C_PRINCIPAL_FOCO
		encendido.border_color = Color.WHITE
		letra = C_LETRA_PRINCIPAL
		letra_foco = C_LETRA_PRINCIPAL
	var b := Button.new()
	b.text = e.texto
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(360, 0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override(&"font_size", 46 if principal else 30)
	var pintar := func(con_foco: bool) -> void:
		for estado in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
			b.add_theme_stylebox_override(estado, encendido if con_foco else apagado)
		for estado in [&"font_color", &"font_focus_color", &"font_hover_color", &"font_pressed_color"]:
			b.add_theme_color_override(estado, letra_foco if con_foco else letra)
		if con_foco:
			_detalle.text = e.detalle
	pintar.call(false)
	b.focus_entered.connect(pintar.bind(true))
	b.focus_exited.connect(pintar.bind(false))
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(_pulsar.bind(e))
	return b


## Baja el telón y cambia de escena ("" = salir). El mapa tarda un momento en
## prepararse: por eso el rótulo se dibuja antes de cambiar.
func _ir(escena: String) -> void:
	if _saliendo:
		return
	_saliendo = true
	_bajando.visible = escena != ""
	_telon.mouse_filter = Control.MOUSE_FILTER_STOP
	var t := create_tween()
	t.tween_property(_telon, "modulate:a", 1.0, 0.35)
	await t.finished
	await get_tree().process_frame
	if escena == "":
		get_tree().quit()
	else:
		get_tree().change_scene_to_file(escena)


# --- Capturas ----------------------------------------------------------------------

func _capturar(carpeta: String) -> void:
	DirAccess.make_dir_recursive_absolute(carpeta)
	get_window().size = Vector2i(1920, 1080)
	for i in botones.size():
		botones[i].grab_focus()
		await get_tree().create_timer(2.0).timeout
		await _foto(carpeta, "0%d_titulo_%s" % [i + 1, String(ENTRADAS[i].texto).to_lower()])
	_alternar_escenarios()
	await get_tree().create_timer(0.5).timeout
	await _foto(carpeta, "07_escenarios")
	_alternar_escenarios()
	get_window().size = Vector2i(1152, 648)
	await get_tree().create_timer(0.5).timeout
	await _foto(carpeta, "07_ventana_pequena")
	get_window().size = Vector2i(1920, 1080)
	for i in NAVES.size():
		cambiar_nave(1)
		var nombre := "%02d_nave_%s" % [botones.size() + i + 1, NAVES[_i_nave].casco.nombre.to_lower()]
		await get_tree().create_timer(0.2).timeout
		await _foto(carpeta, nombre + "_antes_del_zoom")
		await get_tree().create_timer(_fondo.SEGUNDOS_ZOOM + 0.5).timeout
		await _foto(carpeta, nombre)
	# Girada a estribor, el lado del muro, como si se arrastrara el ratón.
	var arrastre := InputEventMouseMotion.new()
	arrastre.button_mask = MOUSE_BUTTON_MASK_LEFT
	arrastre.relative = Vector2(500, 0)
	_fondo._mover_camara(arrastre)
	await get_tree().create_timer(0.5).timeout
	await _foto(carpeta, "%02d_girada" % (botones.size() + NAVES.size() + 1))
	get_tree().quit()


func _foto(carpeta: String, nombre: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(carpeta.path_join(nombre + ".png"))
