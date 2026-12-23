## Pantalla de título: la primera que se ve al arrancar el juego. Detrás, el
## Crisol en el dique del astillero (la misma escena, sin su interfaz); a la
## izquierda, el menú:
##   Atacar     prueba_ui_batalla.tscn: tú atacas y la IA defiende su Crisol
##   Defender   batalla_defensa.tscn: la IA ataca y tú defiendes el tuyo (sale
##              apagado mientras esa escena no exista)
##   Astillero  astillero.tscn
##   Salir
## Se maneja con el ratón, las flechas e Intro, o el mando. Desde las tres
## escenas se vuelve aquí con Esc.
##
## Capturas: godot --path . res://escenas/titulo.tscn -- --capturas=<carpeta>
extends Node

const ASTILLERO := preload("res://escenas/astillero.tscn")
const TEMA := preload("res://datos/temas/astillero_forja.tres")
const ENTRADAS := [
	{"texto": "Atacar", "escena": "res://escenas/prueba_ui_batalla.tscn",
		"detalle": "El Crisol enemigo espera tras la meseta con su escolta.\nEncuéntralo a oscuras y húndelo."},
	{"texto": "Defender", "escena": "res://escenas/batalla_defensa.tscn",
		"detalle": "Una armada enemiga viene a por tu Crisol.\nQue siga a flote cuando caiga la última."},
	{"texto": "Astillero", "escena": "res://escenas/astillero.tscn",
		"detalle": "Revisa las naves de la Forja y cambia sus módulos."},
	{"texto": "Salir", "escena": "", "detalle": "Cerrar el juego."},
]
const C_LOGO := Color(0.86, 0.93, 0.95)
const C_TEXTO := Color(0.62, 0.72, 0.75)
const C_BRASA := Color(1.0, 0.55, 0.25)
const C_CARMESI := Color(0.95, 0.16, 0.1)
## Vaivén de la cámara alrededor de la nave (radianes) y lo que tarda (s).
const VAIVEN := 0.3
const VUELTA := 90.0

var botones: Array[Button] = []
var _fondo: Node3D
var _guinada := 0.0
var _t := 0.0
var _detalle: Label
var _telon: ColorRect
var _bajando: Label
var _saliendo := false


func _ready() -> void:
	_fondo = ASTILLERO.instantiate()
	_fondo.solo_fondo = true
	add_child(_fondo)
	# La nave a la derecha y casi a oscuras: mandan los focos del dique y las gemas.
	_guinada = _fondo._guinada
	_fondo._cabeceo = deg_to_rad(12.0)
	_fondo._camara.h_offset = -_fondo._distancia * 0.22
	_fondo._luz_trabajo.light_energy = 0.25
	_crear_menu()
	botones[0].grab_focus()
	var carpeta: String = preload("res://escenas/escena_mapa.gd")._argumento("--capturas")
	if carpeta != "":
		_capturar(carpeta)
	else:
		get_window().mode = Window.MODE_MAXIMIZED


func _process(delta: float) -> void:
	_t += delta
	_fondo._guinada = _guinada + sin(_t / VUELTA * TAU) * VAIVEN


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
	var logo := _texto("ABYSMAL", 112, C_LOGO)
	logo.add_theme_font_override(&"font", letra)
	col.add_child(logo)
	var raya := ColorRect.new()
	raya.color = C_CARMESI
	raya.custom_minimum_size = Vector2(120, 3)
	raya.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(raya)
	col.add_child(_texto("La oscuridad no es ausencia de mundo.\nEs un mundo que todavía no puedes comprender.", 18, C_TEXTO))
	col.add_child(_hueco(44))
	for e in ENTRADAS:
		var b := _entrada(e)
		col.add_child(b)
		botones.append(b)
	col.add_child(_hueco(20))
	_detalle = _texto("", 17, C_TEXTO)
	# Alto de dos líneas: el menú no salta al cambiar de entrada.
	_detalle.custom_minimum_size = Vector2(0, 52)
	col.add_child(_detalle)

	_telon = ColorRect.new()
	_telon.color = Color.BLACK
	_telon.modulate.a = 0.0
	_telon.set_anchors_preset(Control.PRESET_FULL_RECT)
	_telon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_telon)
	_bajando = _texto("Descendiendo…", 24, C_TEXTO)
	_bajando.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_bajando.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_telon.add_child(_bajando)


func _texto(t: String, tamano: int, color: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override(&"font_size", tamano)
	l.add_theme_color_override(&"font_color", color)
	return l


func _hueco(alto: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, alto)
	return c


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
	var b := Button.new()
	b.text = e.texto
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(360, 0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override(&"font_size", 30)
	var pintar := func(con_foco: bool) -> void:
		for estado in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
			b.add_theme_stylebox_override(estado, encendido if con_foco else apagado)
		for estado in [&"font_color", &"font_focus_color", &"font_hover_color", &"font_pressed_color"]:
			b.add_theme_color_override(estado, C_BRASA if con_foco else C_LOGO)
		if con_foco:
			_detalle.text = e.detalle
	pintar.call(false)
	b.focus_entered.connect(pintar.bind(true))
	b.focus_exited.connect(pintar.bind(false))
	b.mouse_entered.connect(func():
		if not b.disabled:
			b.grab_focus())
	b.pressed.connect(_ir.bind(e.escena))
	if e.escena != "" and not ResourceLoader.exists(e.escena):
		b.disabled = true
		b.focus_mode = Control.FOCUS_NONE
		b.text += "  ·  en construcción"
		b.add_theme_stylebox_override(&"disabled", apagado)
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
		if botones[i].disabled:
			continue
		botones[i].grab_focus()
		await get_tree().create_timer(2.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(carpeta.path_join("0%d_titulo_%s.png" % [i + 1, String(ENTRADAS[i].texto).to_lower()]))
	get_tree().quit()
