## Pantalla de escaramuza: a la izquierda tu flota, a la derecha la enemiga y en
## medio el mapa, como se verá en la batalla (tú al oeste). Cada flota lleva un
## Crisol y hasta AjustesEscaramuza.MAX_ESCOLTAS naves más. El mapa se genera al
## momento a partir de su número: el mismo número da siempre el mismo mapa.
## Al empezar se abre batalla_escaramuza.tscn; Esc vuelve al título.
##
## Capturas: godot --path . res://escenas/escaramuza.tscn -- --capturas=<carpeta>
extends Control

const TITULO := "res://escenas/titulo.tscn"
const ASTILLERO := "res://escenas/astillero.tscn"
const BATALLA := "res://escenas/batalla_escaramuza.tscn"
const TEMA := preload("res://datos/temas/astillero_forja.tres")
const DIFICULTADES := ["Couch General", "Comandante", "Abisal"]
const SIMETRIAS := {
	MapaAbismo.Simetria.GIRO: ["Media vuelta", "Tu lado, girado media vuelta, es el del enemigo: los dos tenéis lo mismo a cada mano"],
	MapaAbismo.Simetria.ESPEJO: ["Espejo", "El lado enemigo es el tuyo reflejado"],
}
const C_LOGO := Color(0.86, 0.93, 0.95)
const C_TEXTO := Color(0.62, 0.72, 0.75)
const C_BRASA := Color(1.0, 0.55, 0.25)
const C_PROPIO := Color(0.25, 0.82, 0.88)
const C_ENEMIGO := Color(1.0, 0.54, 0.16)
const C_FUMAROLA := Color(0.45, 1.0, 0.35)

## El mapa elegido, sin entrar en la escena: solo se usa su boceto.
var mapa: MapaEscaramuza
var empezar: Button
var modificar: Button

var _vista: VistaMapa
var _pie_mapa: Label
var _numero: SpinBox
## Refrescan cada parte con lo que hay en AjustesEscaramuza.
var _refrescos: Array[Callable] = []
var _telon: ColorRect


func _ready() -> void:
	theme = TEMA
	_construir()
	generar_mapa()
	_refrescar()
	empezar.grab_focus()
	var carpeta: String = preload("res://escenas/escena_mapa.gd")._argumento("--capturas")
	if carpeta != "":
		_capturar(carpeta)
	else:
		get_window().mode = Window.MODE_MAXIMIZED


func _exit_tree() -> void:
	if is_instance_valid(mapa):
		mapa.free()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_ir(TITULO)


# --- Mapa -----------------------------------------------------------------------

func generar_mapa() -> void:
	if is_instance_valid(mapa):
		mapa.free()
	mapa = AjustesEscaramuza.crear_mapa()
	_vista.mostrar(mapa)
	_pie_mapa.text = "%d rutas entre las dos salidas · %.1f × %.1f km" % [mapa.rutas, AjustesEscaramuza.lado / 1000.0, AjustesEscaramuza.lado / 1000.0]


func otro_mapa() -> void:
	# Cambiar el número ya genera el mapa.
	_numero.value = randi_range(1, AjustesEscaramuza.SEMILLA_MAX)


func _elegir_semilla(v: float) -> void:
	AjustesEscaramuza.semilla = int(v)
	generar_mapa()


func _elegir_simetria(s: MapaAbismo.Simetria) -> void:
	AjustesEscaramuza.simetria = s
	generar_mapa()
	_refrescar()


func _elegir_tamano(lado: float) -> void:
	AjustesEscaramuza.lado = lado
	generar_mapa()
	_refrescar()


# --- Flotas ---------------------------------------------------------------------

func _cambiar_nave(cuenta: Array[int], i: int, cuantas: int) -> void:
	AjustesEscaramuza.cambiar(cuenta, i, cuantas)
	_refrescar()


func igualar_enemiga() -> void:
	AjustesEscaramuza.enemigas.assign(AjustesEscaramuza.propias)
	_refrescar()


func enemiga_al_azar() -> void:
	AjustesEscaramuza.enemigas.fill(0)
	for k in randi_range(AjustesEscaramuza.MAX_ESCOLTAS / 2, AjustesEscaramuza.MAX_ESCOLTAS):
		AjustesEscaramuza.enemigas[randi() % AjustesEscaramuza.ESCOLTAS.size()] += 1
	_refrescar()


func _refrescar() -> void:
	for r in _refrescos:
		r.call()


## Al salir del astillero se vuelve aquí.
func ir_al_astillero() -> void:
	load("res://escenas/astillero.gd").volver_a = scene_file_path
	_ir(ASTILLERO)


# --- Construcción ---------------------------------------------------------------

func _construir() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(0.0, 0.012, 0.018)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 18)
	centro.add_child(col)
	var titulo := _texto("ESCARAMUZA", 44, C_LOGO)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(titulo)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override(&"separation", 24)
	col.add_child(fila)
	fila.add_child(_panel_flota("Tu flota", C_PROPIO, AjustesEscaramuza.propias, false))
	fila.add_child(_panel_mapa())
	fila.add_child(_panel_flota("Flota enemiga", C_ENEMIGO, AjustesEscaramuza.enemigas, true))
	col.add_child(_pie())
	_telon = ColorRect.new()
	_telon.color = Color.BLACK
	_telon.visible = false
	_telon.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_telon)
	var bajando := _texto("Descendiendo…", 24, C_TEXTO)
	bajando.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	bajando.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_telon.add_child(bajando)


func _panel_flota(nombre: String, color: Color, cuenta: Array[int], enemiga: bool) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(330, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 14)
	p.add_child(v)
	v.add_child(_texto(nombre, 26, color))
	v.add_child(HSeparator.new())
	v.add_child(_fila_nave(AjustesEscaramuza.CRISOL, _texto("1", 24, C_LOGO)))
	for i in AjustesEscaramuza.ESCOLTAS.size():
		var menos := _boton("−", func(): _cambiar_nave(cuenta, i, -1), 44)
		var mas := _boton("+", func(): _cambiar_nave(cuenta, i, 1), 44)
		var n := _texto("", 24, C_LOGO)
		n.custom_minimum_size = Vector2(36, 0)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var fila := _fila_nave(AjustesEscaramuza.ESCOLTAS[i], menos)
		fila.add_child(n)
		fila.add_child(mas)
		v.add_child(fila)
		_refrescos.append(func():
			n.text = str(cuenta[i])
			menos.disabled = cuenta[i] == 0
			mas.disabled = AjustesEscaramuza.total(cuenta) >= AjustesEscaramuza.MAX_ESCOLTAS)
	var total := _texto("", 16, C_TEXTO)
	v.add_child(total)
	_refrescos.append(func(): total.text = "Escoltas: %d de %d" % [AjustesEscaramuza.total(cuenta), AjustesEscaramuza.MAX_ESCOLTAS])
	if enemiga:
		v.add_child(_boton("Igual que la mía", igualar_enemiga))
		v.add_child(_boton("Al azar", enemiga_al_azar))
	else:
		modificar = _boton("Modificar mis naves", ir_al_astillero)
		modificar.tooltip_text = "Abre el astillero para cambiar sus módulos. Al volver sigue lo que has elegido aquí."
		v.add_child(modificar)
	return p


func _fila_nave(diseno: DisenoNave, derecha: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 8)
	var nombre := _texto(diseno.casco.nombre, 20, C_LOGO)
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nombre)
	h.add_child(derecha)
	return h


func _panel_mapa() -> Control:
	var p := PanelContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 10)
	p.add_child(v)
	_vista = VistaMapa.new()
	_vista.custom_minimum_size = Vector2(480, 480)
	v.add_child(_vista)
	_pie_mapa = _texto("", 15, C_TEXTO)
	_pie_mapa.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_pie_mapa)
	var numero := HBoxContainer.new()
	numero.add_theme_constant_override(&"separation", 8)
	v.add_child(numero)
	numero.add_child(_texto("Mapa n.º", 16, C_TEXTO))
	_numero = SpinBox.new()
	_numero.min_value = 1
	_numero.max_value = AjustesEscaramuza.SEMILLA_MAX
	_numero.value = AjustesEscaramuza.semilla
	_numero.value_changed.connect(_elegir_semilla)
	numero.add_child(_numero)
	var otro := _boton("Otro mapa", otro_mapa)
	otro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	numero.add_child(otro)
	var tamanos := {}
	for nombre: String in MapaEscaramuza.TAMANOS:
		tamanos[MapaEscaramuza.TAMANOS[nombre]] = [nombre, ""]
	v.add_child(_opciones(tamanos, func(): return AjustesEscaramuza.lado, _elegir_tamano))
	v.add_child(_opciones(SIMETRIAS, func(): return AjustesEscaramuza.simetria, _elegir_simetria))
	return p


func _pie() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 24)
	var volver := _boton("Volver", _ir.bind(TITULO), 150)
	h.add_child(volver)
	var niveles := {}
	for i in DIFICULTADES.size():
		niveles[i] = [DIFICULTADES[i], preload("res://escenas/escena_mapa.gd").PERFILES[i].descripcion]
	var dificultad := _opciones(niveles, func(): return AjustesEscaramuza.dificultad, func(i: int):
		AjustesEscaramuza.dificultad = i
		_refrescar())
	dificultad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(dificultad)
	empezar = _boton("Empezar", _ir.bind(BATALLA), 220)
	empezar.add_theme_font_size_override(&"font_size", 24)
	h.add_child(empezar)
	return h


## Una fila de botones de los que solo hay uno pulsado. `opciones`: valor ->
## [texto, ayuda].
func _opciones(opciones: Dictionary, actual: Callable, elegir: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 6)
	for valor in opciones:
		var b := _boton(opciones[valor][0], elegir.bind(valor))
		b.tooltip_text = opciones[valor][1]
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
		_refrescos.append(func(): b.set_pressed_no_signal(actual.call() == valor))
	return h


func _boton(texto: String, accion: Callable, ancho := 0.0) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(ancho, 44)
	b.add_theme_font_size_override(&"font_size", 17)
	# El tema no marca el foco: aquí se maneja también con teclado o mando.
	var foco := StyleBoxFlat.new()
	foco.draw_center = false
	foco.border_color = C_BRASA
	foco.set_border_width_all(2)
	b.add_theme_stylebox_override(&"focus", foco)
	b.pressed.connect(accion)
	return b


func _texto(t: String, tamano: int, color: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override(&"font_size", tamano)
	l.add_theme_color_override(&"font_color", color)
	return l


## Preparar el mapa tarda un momento: el rótulo se dibuja antes de cambiar.
func _ir(escena: String) -> void:
	if _telon.visible:
		return
	_telon.visible = escena == BATALLA
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(escena)


# --- El mapa desde arriba -------------------------------------------------------

class VistaMapa extends Control:
	var _mapa: MapaEscaramuza
	var _fondo: ImageTexture

	func mostrar(m: MapaEscaramuza) -> void:
		_mapa = m
		_fondo = ImageTexture.create_from_image(m.imagen())
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(_mapa):
			return
		var l := minf(size.x, size.y)
		var cuadro := Rect2((size - Vector2(l, l)) * 0.5, Vector2(l, l))
		draw_texture_rect(_fondo, cuadro, false)
		var a_pantalla := func(p: Vector3) -> Vector2:
			return cuadro.get_center() + Vector2(p.x, p.z) / _mapa.relieve.tamano * l
		for f in _mapa.fumarolas:
			draw_circle(a_pantalla.call(f), 5.0, C_FUMAROLA)
		for s in [[_mapa.salida_propia, C_PROPIO], [_mapa.salida_enemiga, C_ENEMIGO]]:
			draw_circle(a_pantalla.call(s[0]), 9.0, s[1])
			draw_arc(a_pantalla.call(s[0]), MapaEscaramuza.RADIO_SALIDA / _mapa.relieve.tamano.x * l, 0.0, TAU, 48, Color(s[1], 0.35), 1.5, true)
		draw_rect(cuadro, Color(0.3, 0.21, 0.12), false, 1.0)


# --- Capturas -------------------------------------------------------------------

## Varios mapas de cada simetría y tamaño.
func _capturar(carpeta: String) -> void:
	DirAccess.make_dir_recursive_absolute(carpeta)
	get_window().size = Vector2i(1920, 1080)
	var i := 0
	for s: MapaAbismo.Simetria in SIMETRIAS:
		_elegir_simetria(s)
		for lado: float in MapaEscaramuza.TAMANOS.values():
			_elegir_tamano(lado)
			for semilla in [1, 2, 3]:
				_numero.value = semilla
				i += 1
				await get_tree().create_timer(0.3).timeout
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(carpeta.path_join("%02d_%s_%d_n%d.png" % [i, SIMETRIAS[s][0].to_snake_case(), int(lado), semilla]))
	get_tree().quit()
