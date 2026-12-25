## Pantalla de escaramuza: a la izquierda tu flota, a la derecha la enemiga y en
## medio el mapa, como se verá en la batalla (tú al oeste). Los módulos de tus naves
## y tu facción se eligen antes, en el astillero; la facción enemiga, aquí. Cada
## flota lleva el Arca de su facción y hasta AjustesEscaramuza.MAX_ESCOLTAS naves
## más. El mapa se genera al momento a partir de
## su número: el mismo número da siempre el mismo mapa.
## Al empezar se abre batalla_escaramuza.tscn; Esc vuelve al astillero.
##
## Capturas: godot --path . res://escenas/escaramuza.tscn -- --capturas=<carpeta>
extends Control

const ASTILLERO := "res://escenas/astillero.tscn"
const BATALLA := "res://escenas/batalla_escaramuza.tscn"
const TEMA := preload("res://datos/temas/astillero_forja.tres")
const SIMETRIAS := {
	MapaAbismo.Simetria.GIRO: ["Media vuelta", "Tu lado, girado media vuelta, es el del enemigo: los dos tenéis lo mismo a cada mano"],
	MapaAbismo.Simetria.ESPEJO: ["Espejo", "El lado enemigo es el tuyo reflejado"],
}
const C_LOGO := PiezasMenu.C_LOGO
const C_TEXTO := PiezasMenu.C_TEXTO
const C_PROPIO := Color(0.25, 0.82, 0.88)
const C_ENEMIGO := Color(1.0, 0.54, 0.16)
const C_FUMAROLA := Color(0.45, 1.0, 0.35)

## El mapa elegido, sin entrar en la escena: solo se usa su boceto.
var mapa: MapaEscaramuza
var empezar: Button
var volver: Button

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
		_ir(ASTILLERO)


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


func _elegir_dificultad(i: int) -> void:
	AjustesEscaramuza.dificultad = i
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
		AjustesEscaramuza.enemigas[randi() % AjustesEscaramuza.enemigas.size()] += 1
	_refrescar()


func elegir_faccion_enemiga(f: StringName) -> void:
	AjustesEscaramuza.faccion_enemiga = f
	_refrescar()


func _refrescar() -> void:
	for r in _refrescos:
		r.call()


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
	var titulo := PiezasMenu.texto("ESCARAMUZA", 44, C_LOGO)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(titulo)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override(&"separation", 24)
	col.add_child(fila)
	fila.add_child(_panel_flota("Tu flota", C_PROPIO, AjustesEscaramuza.propias, false))
	fila.add_child(_panel_mapa())
	fila.add_child(_panel_flota("Flota enemiga", C_ENEMIGO, AjustesEscaramuza.enemigas, true))
	col.add_child(_pie())
	_telon = PiezasMenu.telon()
	add_child(_telon)


func _panel_flota(nombre: String, color: Color, cuenta: Array[int], enemiga: bool) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(330, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 14)
	p.add_child(v)
	v.add_child(PiezasMenu.texto(nombre, 26, color))
	v.add_child(_facciones_enemigas() if enemiga else _faccion_propia())
	v.add_child(HSeparator.new())
	var faccion := func() -> StringName: return AjustesEscaramuza.faccion_enemiga if enemiga else FlotaJugador.faccion
	v.add_child(_fila_nave(faccion, 0, PiezasMenu.texto("1", 24, C_LOGO)))
	for i in cuenta.size():
		var menos := PiezasMenu.boton("−", func(): _cambiar_nave(cuenta, i, -1), 44)
		var mas := PiezasMenu.boton("+", func(): _cambiar_nave(cuenta, i, 1), 44)
		var n := PiezasMenu.texto("", 24, C_LOGO)
		n.custom_minimum_size = Vector2(36, 0)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var fila := _fila_nave(faccion, i + 1, menos)
		fila.add_child(n)
		fila.add_child(mas)
		v.add_child(fila)
		_refrescos.append(func():
			n.text = str(cuenta[i])
			menos.disabled = cuenta[i] == 0
			mas.disabled = AjustesEscaramuza.total(cuenta) >= AjustesEscaramuza.MAX_ESCOLTAS)
	var total := PiezasMenu.texto("", 16, C_TEXTO)
	v.add_child(total)
	_refrescos.append(func(): total.text = "Escoltas: %d de %d" % [AjustesEscaramuza.total(cuenta), AjustesEscaramuza.MAX_ESCOLTAS])
	if enemiga:
		var igual := PiezasMenu.boton("Igual que la mía", igualar_enemiga)
		igual.tooltip_text = "Tantas naves de cada tamaño como tú, sin cambiar su facción"
		v.add_child(igual)
		v.add_child(PiezasMenu.boton("Al azar", enemiga_al_azar))
	return p


## La tuya solo se enseña: se cambia en el astillero, con sus módulos.
func _faccion_propia() -> Control:
	var l := PiezasMenu.texto("", 17, C_TEXTO)
	# Tan alta como los botones del enemigo, para que las dos listas queden a la par.
	l.custom_minimum_size = Vector2(0, 44)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	l.tooltip_text = "Tu facción se cambia en el astillero"
	_refrescos.append(func(): l.text = "Facción: %s" % FlotaJugador.FACCIONES[FlotaJugador.faccion].nombre)
	return l


func _facciones_enemigas() -> Control:
	var valores := {}
	for f: StringName in FlotaJugador.FACCIONES:
		valores[f] = [FlotaJugador.FACCIONES[f].nombre, "Contra qué facción peleas"]
	return PiezasMenu.opciones(valores, func(): return AjustesEscaramuza.faccion_enemiga, elegir_faccion_enemiga, _refrescos)


## La nave de tamaño `i` (0, el Arca) de la facción que devuelve `faccion`.
func _fila_nave(faccion: Callable, i: int, derecha: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 8)
	var nombre := PiezasMenu.texto("", 20, C_LOGO)
	_refrescos.append(func(): nombre.text = FlotaJugador.fabrica(faccion.call())[i].casco.nombre)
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
	_pie_mapa = PiezasMenu.texto("", 15, C_TEXTO)
	_pie_mapa.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_pie_mapa)
	var numero := HBoxContainer.new()
	numero.add_theme_constant_override(&"separation", 8)
	v.add_child(numero)
	numero.add_child(PiezasMenu.texto("Mapa n.º", 16, C_TEXTO))
	_numero = SpinBox.new()
	_numero.min_value = 1
	_numero.max_value = AjustesEscaramuza.SEMILLA_MAX
	_numero.value = AjustesEscaramuza.semilla
	_numero.value_changed.connect(_elegir_semilla)
	numero.add_child(_numero)
	var otro := PiezasMenu.boton("Otro mapa", otro_mapa)
	otro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	numero.add_child(otro)
	var tamanos := {}
	for nombre: String in MapaEscaramuza.TAMANOS:
		tamanos[MapaEscaramuza.TAMANOS[nombre]] = [nombre, ""]
	v.add_child(PiezasMenu.opciones(tamanos, func(): return AjustesEscaramuza.lado, _elegir_tamano, _refrescos))
	v.add_child(PiezasMenu.opciones(SIMETRIAS, func(): return AjustesEscaramuza.simetria, _elegir_simetria, _refrescos))
	return p


func _pie() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 24)
	volver = PiezasMenu.boton("‹  Astillero", _ir.bind(ASTILLERO), 150)
	volver.tooltip_text = "Volver al astillero (Esc). Al regresar sigue lo que has elegido aquí."
	h.add_child(volver)
	var dificultad := PiezasMenu.dificultades(func(): return AjustesEscaramuza.dificultad, _elegir_dificultad, _refrescos)
	dificultad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(dificultad)
	empezar = PiezasMenu.boton("Empezar", _ir.bind(BATALLA), 220)
	empezar.add_theme_font_size_override(&"font_size", 24)
	h.add_child(empezar)
	return h


func _ir(escena: String) -> void:
	PiezasMenu.ir(_telon, escena)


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

## Varios mapas de cada simetría y tamaño, y las dos facciones enemigas.
func _capturar(carpeta: String) -> void:
	DirAccess.make_dir_recursive_absolute(carpeta)
	get_window().size = Vector2i(1920, 1080)
	for f: StringName in FlotaJugador.FACCIONES:
		elegir_faccion_enemiga(f)
		await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(carpeta.path_join("00_contra_%s.png" % f))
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
