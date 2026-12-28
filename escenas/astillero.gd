## Astillero: la nave elegida en un dique seco, con los recuadros de sus huecos
## alrededor. Abajo, las tres clases; arriba, la facción, que se conserva para la
## escaramuza y la próxima partida.
## Al pulsar un recuadro se abre la ficha con los módulos que caben, según el
## tonelaje y el nivel de tecnología.
## Lo que se monta en una clase (FlotaJugador) lo llevan todas sus naves en las
## batallas, y cada cambio se guarda. De aquí se pasa a elegir las flotas y el mapa.
## Biblia: tecnologia/naves.md (plantillas, requisitos de un módulo).
## Teclas: Tab siguiente clase, 1-3 nivel de tecnología, Esc cierra la ficha o,
## si no hay ninguna abierta, vuelve al título.
## Ratón: arrastra (con cualquier botón) para girar la cámara, rueda para acercar.
extends Node3D

## Naves que se enseñan con `solo_fondo`. Sin él, la flota del jugador.
@export var flota_inicial: Array[DisenoNave] = []
@export var tema: Theme = preload("res://datos/temas/astillero_forja.tres")
@export_range(1, 3) var nivel_tecnologia: int = 1
## Solo la nave en su dique, sin interfaz ni teclas (el ratón sí mueve la cámara): el
## fondo de la pantalla de título.
@export var solo_fondo := false

const TITULO := "res://escenas/titulo.tscn"
const ESCARAMUZA := "res://escenas/escaramuza.tscn"

const IZQUIERDA := [Tipos.Hueco.TORRETA, Tipos.Hueco.UTIL_DELANTERA, Tipos.Hueco.SENSOR]
const DERECHA := [Tipos.Hueco.DEFENSA, Tipos.Hueco.MOTOR, Tipos.Hueco.UTIL_TRASERA]
const C_BRONCE := Color(0.52, 0.36, 0.2, 0.75)
const C_BRASA := PiezasMenu.C_BRASA
const C_TENUE := Color(0.45, 0.55, 0.58)

## Lo que se ve de un hueco en su columna.
class Recuadro:
	var boton: Button
	var modulo: Label
	var energia: Label

var dique := DiqueAstillero.new()
var _flota: Array[DisenoNave] = []
var _i_nave := 0
var _huecos: Array[HuecoNave] = []
var _recuadros: Dictionary[HuecoNave, Recuadro] = {}
var _hueco_encima: HuecoNave

# Interfaz.
var volver: Button
var siguiente: Button
## Clave de FlotaJugador.FACCIONES -> su botón.
var botones_faccion: Dictionary[StringName, Button] = {}
## Uno por clase, en el orden de `_flota`.
var botones_nave: Array[Button] = []
var _ui: Control
var _lineas: Control
var _col_izq: VBoxContainer
var _col_der: VBoxContainer
var _clases: HBoxContainer
var _nombre_faccion: Label
var _titulo_nave: Label
var _sub_nave: Label
var _energia_barra: ProgressBar
var _energia_texto: Label
var _botones_tec: Array[Button] = []
var _ficha := FichaModulos.new()
var _grupo_flota := ButtonGroup.new()
var _grupo_huecos := ButtonGroup.new()


func _ready() -> void:
	if solo_fondo:
		for d in flota_inicial:
			_flota.append(d.copiar())
	else:
		_flota = FlotaJugador.naves()
	add_child(dique)
	_crear_interfaz()
	_mostrar_faccion()
	_mostrar_nave(0)
	if solo_fondo:
		_ui.visible = false


# ---------------------------------------------------------------- datos

func _diseno() -> DisenoNave:
	return _flota[_i_nave]


## El de la nave a la vista: en el fondo del título no tiene por qué ser de la facción
## del jugador.
func _catalogo() -> CatalogoModulos:
	return FlotaJugador.faccion_de(_diseno().casco).catalogo


# ---------------------------------------------------------------- la nave a la vista

func _mostrar_nave(i: int, con_zoom := false) -> void:
	_i_nave = i
	_ficha.cerrar()
	_hueco_encima = null
	var d := _diseno()
	if con_zoom:
		dique.mostrar_con_zoom(d)
	else:
		dique.mostrar(d)
	_huecos = HuecoNave.de_casco(d.casco, dique.caja)
	dique.marcar(_huecos)
	_rellenar_columnas()
	_actualizar_cabecera()
	for j in botones_nave.size():
		botones_nave[j].set_pressed_no_signal(j == i)


## Para el título: pasa a otra nave y la cámara se acerca o se aleja hasta encuadrarla.
func cambiar_con_zoom(i: int) -> void:
	_mostrar_nave(i, true)


func _process(_delta: float) -> void:
	dique.encendidos = [_ficha.hueco, _hueco_encima]
	_lineas.queue_redraw()


func _unhandled_input(evento: InputEvent) -> void:
	dique.mover_camara(evento)
	if solo_fondo:
		return
	if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
		_ficha.cerrar()
	elif evento is InputEventKey and evento.pressed and not evento.echo:
		match evento.keycode:
			KEY_TAB:
				_mostrar_nave((_i_nave + 1) % _flota.size())
			KEY_1, KEY_2, KEY_3:
				_fijar_tecnologia(evento.keycode - KEY_0)
			KEY_ESCAPE:
				if _ficha.visible:
					_ficha.cerrar()
				else:
					_ir(TITULO)


func _ir(escena: String) -> void:
	get_tree().change_scene_to_file(escena)


# ---------------------------------------------------------------- interfaz

func _crear_interfaz() -> void:
	var capa := CanvasLayer.new()
	add_child(capa)
	_ui = Control.new()
	_ui.theme = tema
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_ui)

	# Líneas de los recuadros a sus anclajes (debajo de todo lo demás).
	_lineas = Control.new()
	_lineas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lineas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lineas.draw.connect(_dibujar_lineas)
	_ui.add_child(_lineas)

	# Velo de consola: líneas de barrido y viñeta, sobre la escena y debajo de la interfaz.
	var velo := ColorRect.new()
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
void fragment() {
	vec2 uv = SCREEN_UV;
	float barrido = 0.5 + 0.5 * sin(uv.y * 900.0);
	float onda = smoothstep(0.0, 0.02, abs(fract(uv.y - TIME * 0.05) - 0.5) - 0.48);
	float vineta = smoothstep(0.35, 0.95, length(uv - 0.5) * 1.25);
	// Bandas oscuras arriba y abajo: la cabecera y la flota se leen sobre negro.
	float bandas = smoothstep(0.16, 0.0, uv.y) * 0.75 + smoothstep(0.8, 1.0, uv.y) * 0.5;
	COLOR = vec4(0.0, 0.02, 0.03, clamp(barrido * 0.05 + vineta * 0.55 + bandas + (1.0 - onda) * 0.015, 0.0, 0.95));
}
"""
	var vm := ShaderMaterial.new()
	vm.shader = sh
	velo.material = vm
	_ui.add_child(velo)

	# Cabecera.
	var cabecera := HBoxContainer.new()
	cabecera.set_anchors_preset(Control.PRESET_TOP_WIDE)
	cabecera.offset_left = 28
	cabecera.offset_right = -28
	cabecera.offset_top = 18
	cabecera.add_theme_constant_override("separation", 24)
	_ui.add_child(cabecera)
	cabecera.add_child(_caja_faccion())
	var bloque := VBoxContainer.new()
	bloque.add_theme_constant_override("separation", 0)
	cabecera.add_child(bloque)
	_nombre_faccion = Label.new()
	_nombre_faccion.theme_type_variation = &"Subtitulo"
	bloque.add_child(_nombre_faccion)
	_titulo_nave = Label.new()
	_titulo_nave.theme_type_variation = &"Titulo"
	bloque.add_child(_titulo_nave)
	_sub_nave = Label.new()
	_sub_nave.theme_type_variation = &"Subtitulo"
	bloque.add_child(_sub_nave)
	var fabrica := Button.new()
	fabrica.text = "De fábrica"
	fabrica.tooltip_text = "Devuelve esta clase a sus módulos de serie"
	fabrica.custom_minimum_size = Vector2(110, 40)
	fabrica.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fabrica.pressed.connect(_de_fabrica)
	cabecera.add_child(fabrica)
	var hueco := Control.new()
	hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hueco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cabecera.add_child(hueco)

	var caja_energia := VBoxContainer.new()
	caja_energia.custom_minimum_size = Vector2(300, 0)
	cabecera.add_child(caja_energia)
	var fila_e := HBoxContainer.new()
	caja_energia.add_child(fila_e)
	var et_e := Label.new()
	et_e.theme_type_variation = &"Subtitulo"
	et_e.text = "ENERGÍA DEL NÚCLEO"
	et_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_e.add_child(et_e)
	_energia_texto = Label.new()
	_energia_texto.theme_type_variation = &"Cifra"
	fila_e.add_child(_energia_texto)
	_energia_barra = ProgressBar.new()
	_energia_barra.show_percentage = false
	_energia_barra.custom_minimum_size = Vector2(300, 12)
	caja_energia.add_child(_energia_barra)

	var caja_tec := VBoxContainer.new()
	cabecera.add_child(caja_tec)
	var et_t := Label.new()
	et_t.theme_type_variation = &"Subtitulo"
	et_t.text = "TECNOLOGÍA"
	caja_tec.add_child(et_t)
	var fila_t := HBoxContainer.new()
	caja_tec.add_child(fila_t)
	var grupo_tec := ButtonGroup.new()
	for n in [1, 2, 3]:
		var b := Button.new()
		b.text = FlotaJugador.ROMANOS[n - 1]
		b.toggle_mode = true
		b.button_group = grupo_tec
		b.custom_minimum_size = Vector2(44, 34)
		b.tooltip_text = "Nivel de tecnología %s (tecla %d). Desbloquea los módulos de ese nivel." % [FlotaJugador.ROMANOS[n - 1], n]
		b.button_pressed = n == nivel_tecnologia
		b.pressed.connect(_fijar_tecnologia.bind(n))
		fila_t.add_child(b)
		_botones_tec.append(b)

	# Columnas de recuadros.
	_col_izq = _columna(Control.PRESET_CENTER_LEFT, 28)
	_col_der = _columna(Control.PRESET_CENTER_RIGHT, -28)

	# Barra de la flota.
	var pie := PanelContainer.new()
	pie.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	pie.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pie.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pie.offset_bottom = -18
	_ui.add_child(pie)
	var pie_v := VBoxContainer.new()
	pie.add_child(pie_v)
	var et_f := Label.new()
	et_f.theme_type_variation = &"Subtitulo"
	et_f.text = "TUS NAVES  ·  Los módulos valen para todas las de su clase  ·  Tab para pasar de una a otra"
	pie_v.add_child(et_f)
	_clases = HBoxContainer.new()
	_clases.add_theme_constant_override("separation", 8)
	pie_v.add_child(_clases)

	volver = _boton_paso("‹  Título", TITULO, Control.PRESET_BOTTOM_LEFT)
	volver.tooltip_text = "Volver a la pantalla de título (Esc)"
	siguiente = _boton_paso("Siguiente: Flotas  ›", ESCARAMUZA, Control.PRESET_BOTTOM_RIGHT)
	siguiente.tooltip_text = "Elegir las dos flotas y el mapa. Tus cambios ya están guardados."
	siguiente.add_theme_color_override("font_color", C_BRASA)

	_ficha.elegido.connect(_elegir)
	_ficha.cerrada.connect(_soltar_recuadro)
	_ui.add_child(_ficha)


## Un botón por facción, con su nombre mientras no haya logos.
func _caja_faccion() -> Control:
	var caja := VBoxContainer.new()
	var et := Label.new()
	et.theme_type_variation = &"Subtitulo"
	et.text = "FACCIÓN"
	caja.add_child(et)
	var fila := HBoxContainer.new()
	caja.add_child(fila)
	var grupo := ButtonGroup.new()
	for id in FlotaJugador.FACCIONES:
		var f: FaccionDef = FlotaJugador.FACCIONES[id]
		var b := Button.new()
		b.text = f.nombre
		b.toggle_mode = true
		b.button_group = grupo
		b.custom_minimum_size = Vector2(84, 34)
		b.tooltip_text = "Jugar con %s. Cada facción guarda sus módulos." % f.catalogo.faccion
		b.pressed.connect(_elegir_faccion.bind(id))
		fila.add_child(b)
		botones_faccion[id] = b
	return caja


func _columna(preset: int, margen: float) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.set_anchors_preset(preset)
	c.grow_vertical = Control.GROW_DIRECTION_BOTH
	c.grow_horizontal = Control.GROW_DIRECTION_END if margen > 0.0 else Control.GROW_DIRECTION_BEGIN
	c.offset_left = margen
	c.offset_right = margen
	c.offset_top = -10
	c.offset_bottom = -10
	c.add_theme_constant_override("separation", 8)
	c.custom_minimum_size = Vector2(260, 0)
	_ui.add_child(c)
	return c


## Botón de una esquina de abajo, para ir a la pantalla anterior o a la siguiente.
func _boton_paso(texto: String, escena: String, esquina: Control.LayoutPreset) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(180, 52)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(_ir.bind(escena))
	_ui.add_child(b)
	b.set_anchors_and_offsets_preset(esquina, Control.PRESET_MODE_MINSIZE, 28)
	return b


func _boton_nave(i: int) -> Button:
	var d := _flota[i]
	var b := Button.new()
	b.theme_type_variation = &"BotonFlota"
	b.toggle_mode = true
	b.button_group = _grupo_flota
	b.custom_minimum_size = Vector2(124, 58)
	b.pressed.connect(func(): _mostrar_nave(i))
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 12
	v.offset_top = 6
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var n := Label.new()
	n.text = d.nombre.to_upper()
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(n)
	var t := Label.new()
	t.theme_type_variation = &"Subtitulo"
	t.text = Tipos.NOMBRES_TONELAJE[d.casco.tonelaje] + (" · Arca" if d.casco.tonelaje == Tipos.Tonelaje.INSIGNIA else "")
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(t)
	return b


func _rellenar_columnas() -> void:
	for c in [_col_izq, _col_der]:
		for hijo in c.get_children():
			hijo.queue_free()
	_recuadros.clear()
	var retraso := 0.0
	for lista in [IZQUIERDA, DERECHA]:
		var col := _col_izq if lista == IZQUIERDA else _col_der
		for tipo in lista:
			for h in _huecos:
				if h.tipo == tipo:
					_recuadros[h] = _crear_recuadro(h)
					col.add_child(_recuadros[h].boton)
					_aparecer(_recuadros[h].boton, retraso)
					retraso += 0.04
	_actualizar_recuadros()


func _crear_recuadro(h: HuecoNave) -> Recuadro:
	var r := Recuadro.new()
	var b := Button.new()
	b.theme_type_variation = &"Recuadro"
	b.toggle_mode = true
	b.button_group = _grupo_huecos
	b.custom_minimum_size = Vector2(260, 56)
	b.pressed.connect(_abrir_ficha.bind(h))
	b.mouse_entered.connect(func(): _hueco_encima = h)
	b.mouse_exited.connect(func(): if _hueco_encima == h: _hueco_encima = null)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 12)
	m.add_theme_constant_override("margin_top", 6)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	var fila := HBoxContainer.new()
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(fila)
	var t := Label.new()
	t.theme_type_variation = &"Subtitulo"
	var monturas := "" if h.ids.size() == 1 else "  ×%d" % h.ids.size()
	t.text = h.titulo.to_upper() + monturas
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_child(t)
	r.energia = Label.new()
	r.energia.theme_type_variation = &"Subtitulo"
	r.energia.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_child(r.energia)
	r.modulo = Label.new()
	r.modulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.modulo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	r.modulo.custom_minimum_size = Vector2(240, 0)
	v.add_child(r.modulo)
	r.boton = b
	return r


func _actualizar_recuadros() -> void:
	var d := _diseno()
	for h in _recuadros:
		var r := _recuadros[h]
		var m := d.modulo_en(h.ids[0])
		if m:
			r.modulo.text = "%s  %s" % [m.nombre_en_ficha(), FlotaJugador.ROMANOS[m.nivel - 1]]
			r.modulo.add_theme_color_override("font_color", Color(0.85, 0.93, 0.95))
			r.energia.text = "%d" % roundi(h.energia(m, d.casco))
		else:
			r.modulo.text = "— vacío —"
			r.modulo.add_theme_color_override("font_color", C_TENUE)
			r.energia.text = ""


func _actualizar_cabecera() -> void:
	var d := _diseno()
	_titulo_nave.text = d.nombre.to_upper()
	var tono: String = Tipos.NOMBRES_TONELAJE[d.casco.tonelaje]
	_sub_nave.text = "Plantilla %s%s  ·  %s  ·  %d m/s  ·  casco %d" % [
		tono.to_lower(), " (el Arca)" if d.casco.tonelaje == Tipos.Tonelaje.INSIGNIA else "",
		d.casco.subclase.capitalize() if d.casco.subclase != "" else "", roundi(d.velocidad_max()),
		roundi(d.casco.vida() * d.mejora(&"mult_casco"))]
	var usada := d.energia_usada()
	var total := d.casco.potencia_nucleo
	_energia_texto.text = "%d / %d" % [roundi(usada), roundi(total)]
	_energia_barra.max_value = total
	var t := create_tween()
	t.tween_property(_energia_barra, "value", usada, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_energia_texto.add_theme_color_override("font_color", FichaModulos.C_AVISO if usada > total * 0.95 else Color(0.35, 0.85, 0.95))


func _dibujar_lineas() -> void:
	for h in _recuadros:
		var boton := _recuadros[h].boton
		if not boton.is_visible_in_tree():
			continue
		var mundo := dique.nave.to_global(h.punto)
		if dique.camara.is_position_behind(mundo):
			continue
		var p := dique.camara.unproject_position(mundo)
		var r := boton.get_global_rect()
		var izq := r.get_center().x < get_viewport().get_visible_rect().size.x * 0.5
		var a := Vector2(r.end.x if izq else r.position.x, r.get_center().y)
		var codo := a + Vector2(28.0 if izq else -28.0, 0.0)
		var activo := h in dique.encendidos
		var color := C_BRASA if activo else C_BRONCE
		var ancho := 2.0 if activo else 1.0
		_lineas.draw_polyline(PackedVector2Array([a, codo, p]), color, ancho, true)
		var s := 5.0 if activo else 3.5
		_lineas.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)]), color)


func _fijar_tecnologia(n: int) -> void:
	nivel_tecnologia = n
	for i in _botones_tec.size():
		_botones_tec[i].set_pressed_no_signal(i + 1 == n)
	_llenar_ficha()


func _elegir_faccion(id: StringName) -> void:
	if id == FlotaJugador.faccion:
		return
	FlotaJugador.faccion = id
	_flota = FlotaJugador.naves()
	_mostrar_faccion()
	# La misma clase en la otra facción.
	_mostrar_nave(_i_nave)


## Pone la cabecera y los botones de las clases de la facción elegida.
func _mostrar_faccion() -> void:
	for id in botones_faccion:
		botones_faccion[id].set_pressed_no_signal(id == FlotaJugador.faccion)
	_nombre_faccion.text = "ASTILLERO  ·  %s" % _catalogo().faccion.to_upper()
	for b in botones_nave:
		b.queue_free()
	botones_nave.clear()
	for i in _flota.size():
		botones_nave.append(_boton_nave(i))
		_clases.add_child(botones_nave[i])


func _abrir_ficha(h: HuecoNave) -> void:
	if _ficha.hueco == h:
		_ficha.cerrar()
		return
	await _ficha.abrir(h, _diseno(), _catalogo(), nivel_tecnologia, _recuadros[h].boton)


func _soltar_recuadro() -> void:
	if _ficha.hueco:
		_recuadros[_ficha.hueco].boton.set_pressed_no_signal(false)


func _llenar_ficha() -> void:
	if _ficha.hueco:
		_ficha.llenar(_diseno(), _catalogo(), nivel_tecnologia)


func _elegir(h: HuecoNave, m: ModuloDef) -> void:
	if m == _diseno().modulo_en(h.ids[0]):
		_llenar_ficha()
		return
	for id in h.ids:
		_diseno().montar(id, m, FlotaJugador.GEMA)
	FlotaJugador.guardar()
	_actualizar_recuadros()
	_actualizar_cabecera()
	_llenar_ficha()
	var r := _recuadros[h]
	r.boton.pivot_offset = r.boton.size * 0.5
	TweenFX.punch_in(r.boton, 0.18, 0.12)
	TweenFX.flash(r.modulo, 0.06, 2)


## Devuelve la clase elegida a sus módulos de serie.
func _de_fabrica() -> void:
	FlotaJugador.restaurar(_diseno())
	_mostrar_nave(_i_nave)


func _aparecer(c: Control, retraso: float) -> void:
	c.modulate.a = 0.0
	var t := create_tween()
	t.tween_interval(retraso)
	t.tween_property(c, "modulate:a", 1.0, 0.25)
