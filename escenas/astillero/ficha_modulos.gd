## La ficha de un hueco en el astillero: los módulos que caben, con lo que cuestan y por
## qué no se puede montar el que está apagado.
##   ficha.elegido.connect(func(h, m): ...)   # m es null si se deja vacío
##   ficha.abrir(hueco, diseno, catalogo, tecnologia, recuadro)
class_name FichaModulos
extends PanelContainer

signal elegido(hueco: HuecoNave, modulo: ModuloDef)
signal cerrada

const C_AVISO := Color(1.0, 0.4, 0.3)

## El que enseña, o null si está cerrada.
var hueco: HuecoNave
var lista: VBoxContainer
var _titulo: Label
var _sub: Label
var _scroll: ScrollContainer


func _init() -> void:
	theme_type_variation = &"Ficha"
	custom_minimum_size = Vector2(400, 0)
	visible = false
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 6)
	add_child(fv)
	var fcab := HBoxContainer.new()
	fv.add_child(fcab)
	var fcab_v := VBoxContainer.new()
	fcab_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fcab.add_child(fcab_v)
	_sub = Label.new()
	_sub.theme_type_variation = &"Subtitulo"
	fcab_v.add_child(_sub)
	_titulo = Label.new()
	_titulo.add_theme_font_size_override("font_size", 20)
	_titulo.add_theme_color_override("font_color", PiezasMenu.C_BRASA)
	fcab_v.add_child(_titulo)
	var aspa := Button.new()
	aspa.text = "✕"
	aspa.tooltip_text = "Cerrar (Esc)"
	aspa.pressed.connect(cerrar)
	aspa.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	fcab.add_child(aspa)
	fv.add_child(HSeparator.new())
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Con su sitio siempre guardado, que salga la barra no cambia el ancho del texto.
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	_scroll.custom_minimum_size = Vector2(0, 120)
	fv.add_child(_scroll)
	lista = VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 6)
	_scroll.add_child(lista)


## Enseña el hueco junto a su recuadro, del lado de la nave.
func abrir(h: HuecoNave, d: DisenoNave, catalogo: CatalogoModulos, tecnologia: int, recuadro: Control) -> void:
	hueco = h
	visible = true
	await llenar(d, catalogo, tecnologia)
	# Mientras tanto se ha cerrado o se ha elegido otro hueco.
	if hueco != h:
		return
	var r := recuadro.get_global_rect()
	var pantalla := get_viewport().get_visible_rect().size
	var izq := r.get_center().x < pantalla.x * 0.5
	var x := r.end.x + 46.0 if izq else r.position.x - 46.0 - size.x
	# En una ventana baja puede tapar la cabecera o la flota, pero no salirse.
	var tope := maxf(12.0, pantalla.y - size.y - 120.0)
	var y := clampf(r.get_center().y - size.y * 0.4, minf(90.0, tope), tope)
	position = Vector2(x, y)
	pivot_offset = Vector2(0.0 if izq else size.x, size.y * 0.4)
	# Si la animación anterior no ha acabado, parte del tamaño entero y no del que llevaba.
	scale = Vector2.ONE
	modulate.a = 1.0
	TweenFX.pop_in(self, 0.22, 0.06)


func cerrar() -> void:
	cerrada.emit()
	hueco = null
	visible = false


## Pone los módulos que caben en `hueco`, con el montado marcado.
func llenar(d: DisenoNave, catalogo: CatalogoModulos, tecnologia: int) -> void:
	var h := hueco
	for hijo in lista.get_children():
		hijo.queue_free()
	var actual := d.modulo_en(h.ids[0])
	var monturas := h.ids.size()
	_sub.text = h.titulo.to_upper() + ("  ·  %d monturas" % monturas if monturas > 1 else "")
	_titulo.text = actual.nombre_en_ficha() if actual else "Vacío"
	var libre := d.casco.potencia_nucleo - d.energia_usada() + h.energia(actual, d.casco)
	var opciones: Array = h.opciones(d.casco, catalogo)
	if HuecoNave.puede_ir_vacio(h.tipo):
		opciones.push_front(null)
	if opciones.is_empty() or (opciones.size() == 1 and opciones[0] == actual):
		var nada := Label.new()
		nada.theme_type_variation = &"Subtitulo"
		nada.text = "No hay otros módulos para este hueco."
		lista.add_child(nada)
	for m in opciones:
		lista.add_child(_opcion(d, m, actual, libre, tecnologia))
	_scroll.custom_minimum_size.y = 60.0
	await get_tree().process_frame
	_scroll.custom_minimum_size.y = clampf(lista.get_combined_minimum_size().y, 60.0, 440.0)
	reset_size()


func _opcion(d: DisenoNave, m: ModuloDef, actual: ModuloDef, libre: float, tecnologia: int) -> Button:
	var h := hueco
	var b := Button.new()
	b.theme_type_variation = &"Opcion"
	b.toggle_mode = true
	b.button_pressed = m == actual
	b.custom_minimum_size = Vector2(368, 0)
	var coste := h.energia(m, d.casco)
	var motivo := ""
	if m:
		motivo = m.motivo_bloqueo(d.casco.tonelaje, tecnologia)
		if motivo == "" and not h.anclajes.is_empty() and m.tamano > h.anclajes[0].tamano_maximo:
			motivo = "No cabe en este hueco (tamaño %d, máximo %d)" % [m.tamano, h.anclajes[0].tamano_maximo]
		if motivo == "" and m != actual and coste > libre + 0.01:
			motivo = "Falta energía: necesita %d, quedan %d" % [roundi(coste), roundi(libre)]
	b.disabled = motivo != "" and m != actual
	var marg := MarginContainer.new()
	marg.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["margin_left", "margin_right"]:
		marg.add_theme_constant_override(lado, 12)
	marg.add_theme_constant_override("margin_top", 7)
	marg.add_theme_constant_override("margin_bottom", 7)
	marg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(marg)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marg.add_child(v)
	var fila := HBoxContainer.new()
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(fila)
	var nombre := Label.new()
	nombre.text = ("◆ " if m == actual else "") + (m.nombre_en_ficha() if m else "Dejar vacío")
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nombre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if b.disabled:
		nombre.add_theme_color_override("font_color", Color(0.4, 0.42, 0.43))
	elif m == actual:
		nombre.add_theme_color_override("font_color", PiezasMenu.C_BRASA)
	fila.add_child(nombre)
	if m:
		var niv := Label.new()
		niv.theme_type_variation = &"Subtitulo"
		niv.text = "NIVEL %s  ·  %d E" % [FlotaJugador.ROMANOS[m.nivel - 1], roundi(coste)]
		niv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fila.add_child(niv)
		var ef := Label.new()
		ef.theme_type_variation = &"Subtitulo"
		ef.text = m.efecto
		ef.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ef.custom_minimum_size = Vector2(340, 0)
		ef.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ef)
	if motivo != "" and m != actual:
		var bl := Label.new()
		bl.theme_type_variation = &"Subtitulo"
		bl.text = "⚿ " + motivo
		bl.add_theme_color_override("font_color", C_AVISO)
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(bl)
	# La altura la marca el contenido. No con `resized`: ahí el texto aún tiene los
	# renglones del ancho anterior, y la altura y la barra se persiguen sin fin.
	marg.minimum_size_changed.connect(func(): b.custom_minimum_size.y = marg.get_combined_minimum_size().y)
	b.custom_minimum_size.y = 0
	b.pressed.connect(elegido.emit.bind(h, m))
	b.ready.connect(func(): b.custom_minimum_size.y = marg.get_combined_minimum_size().y)
	return b
