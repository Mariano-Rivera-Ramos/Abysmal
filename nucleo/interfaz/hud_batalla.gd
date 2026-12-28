## Interfaz de batalla "Mando clásico" (boceto A), al estilo Total War:
##   arriba a la izquierda  medidor de sonar de la flota (Oculta · En el
##                          sonar · Delatada)
##   arriba en el centro    reloj de la batalla y estado del Arca enemiga
##   arriba a la derecha    ayuda: pausa y abre el glosario (`abrir_glosario`);
##                          debajo, la dificultad: cada botón reinicia el
##                          escenario con ese nivel
##   abajo a la izquierda   minimapa con el barrido del sonar (clic izq. lleva
##                          la cámara, clic der. manda a las elegidas en sigilo)
##   abajo en el centro     una tarjeta por nave (casco, calor del motor,
##                          torpedos); pestañas por grupo
##   abajo a la derecha     órdenes: formaciones, marchas y armas; se arrastra
##                          por su cabecera y se pliega con su botón
##   en el centro           al terminar la batalla, el resultado
##                          (`mostrar_final`), con repetir, seguir mirando o
##                          volver al título; con Esc, la pausa (`pausar`)
##
## Es una prueba de interfaz: no tiene reglas propias. Lee el estado de la
## escena (motores, grupos, armamento, visión) y llama a sus funciones, así que
## cualquier escena que tenga lo mismo que `prueba_ui_batalla.gd` la puede usar.
##
## Casco = un tercio de la potencia del núcleo (biblia:
## facciones/forja-de-batis.md#vida-y-daño-base); al acabarse, la nave se hunde
## (nucleo/combate/hundimiento.gd) y su tarjeta desaparece.
class_name HudBatalla
extends Control

const C_PANEL := Color(0.05, 0.08, 0.10, 0.92)
const C_BORDE := Color(0.17, 0.25, 0.29)
const C_INK := Color(0.81, 0.89, 0.92)
const C_DIM := Color(0.50, 0.60, 0.64)
const C_CIAN := PiezasMenu.C_PROPIO
const C_AZUL := Color(0.29, 0.49, 1.0)
const C_NARANJA := PiezasMenu.C_ENEMIGO
const C_ROJO := Color(1.0, 0.23, 0.23)
const C_AMBAR := Color(0.94, 0.63, 0.23)
const C_CASCO := Color(0.6, 0.65, 0.68)
const C_SELECCION := Color(1.0, 0.45, 0.2)
const NIVELES_SONAR := ["Oculta", "En el sonar", "Delatada"]
const COLORES_SONAR := [Color(0.18, 0.44, 0.47), Color(0.82, 0.6, 0.23), Color(1.0, 0.35, 0.23)]
const TECLAS_FORMACION := ["1", "2", "3", "4", "5"]
const BOTONES_FORMACION := ["Escolta", "Cuña", "Línea", "Columna", "Despliegue"]
const GLOSARIO := "res://escenas/glosario.tscn"

## La escena de batalla (prueba_ui_batalla.gd o una que la extienda).
var escena: Node

var _t_batalla := 0.0
var _segmentos_sonar: Array[ColorRect] = []
var _texto_sonar: Label
var _reloj: Label
var _arca_casco: ProgressBar
var _arca_estado: Label
var _aviso: Label
var _pestanas: HBoxContainer
var _rejilla: GridContainer
var _minimapa: Minimapa
var _botones := {}
var _ordenes: PanelContainer
## Lo que se esconde al plegar las órdenes.
var _cuerpo_ordenes: VBoxContainer
var _boton_plegar: Button
## El jugador las sacó de su esquina.
var _ordenes_movidas := false
var _firma_flota := ""
## Nave -> segundo de la batalla en que disparó por última vez.
var _ultimo_disparo := {}
var _firma_grupos := ""
## 0 = todas; si no, índice del grupo + 1.
var _pestana := 0
## Panel del resultado; solo existe con la batalla terminada.
var _final: PanelContainer
var _terminada := false
## Panel de pausa; solo existe con la batalla parada.
var _pausa: PanelContainer
## Capa con el glosario; solo existe mientras se consulta.
var _glosario: CanvasLayer


func _ready() -> void:
	# Anclas y márgenes a toda la pantalla: si no, el tamaño se queda en 0 y,
	# al agrandar la ventana, solo crece la diferencia.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crear_medidor_sonar()
	_crear_reloj()
	_crear_ayuda_y_dificultad()
	_crear_minimapa()
	_crear_tarjetas()
	_crear_ordenes()
	# Diferido: las anclas mueven el panel después de este aviso.
	resized.connect(_sujetar_ordenes, CONNECT_DEFERRED)


# --- Construcción ---------------------------------------------------------------------

func _panel(ancho := 0.0) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = C_PANEL
	s.border_color = C_BORDE
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(10)
	p.add_theme_stylebox_override(&"panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.custom_minimum_size = Vector2(ancho, 0)
	add_child(p)
	return p


## Lleva el panel (ya relleno) a su esquina, a `margen` del borde, y hace que
## crezca hacia dentro de la pantalla si cambia lo que lleva.
func _colocar(p: Control, esquina: Control.LayoutPreset, margen := 20) -> void:
	p.set_anchors_and_offsets_preset(esquina, Control.PRESET_MODE_MINSIZE, margen)
	p.grow_horizontal = {Control.PRESET_TOP_LEFT: Control.GROW_DIRECTION_END, Control.PRESET_BOTTOM_LEFT: Control.GROW_DIRECTION_END,
			Control.PRESET_TOP_RIGHT: Control.GROW_DIRECTION_BEGIN, Control.PRESET_BOTTOM_RIGHT: Control.GROW_DIRECTION_BEGIN}.get(esquina, Control.GROW_DIRECTION_BOTH)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN if esquina in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_BOTTOM] else Control.GROW_DIRECTION_END


func _etiqueta(texto: String, tamano := 15, color := C_INK) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override(&"font_size", tamano)
	l.add_theme_color_override(&"font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _barra(color: Color, alto := 8.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, alto)
	b.max_value = 1.0
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0.1, 0.15, 0.18)
	var lleno := StyleBoxFlat.new()
	lleno.bg_color = color
	b.add_theme_stylebox_override(&"background", fondo)
	b.add_theme_stylebox_override(&"fill", lleno)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _crear_medidor_sonar() -> void:
	var p := _panel(380)
	var v := VBoxContainer.new()
	p.add_child(v)
	_texto_sonar = _etiqueta("Sonar enemigo", 15, C_DIM)
	v.add_child(_texto_sonar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 4)
	v.add_child(h)
	var nombres := HBoxContainer.new()
	nombres.add_theme_constant_override(&"separation", 4)
	v.add_child(nombres)
	for i in NIVELES_SONAR.size():
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(86, 16)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(r)
		_segmentos_sonar.append(r)
		var l := _etiqueta(NIVELES_SONAR[i], 13, C_DIM)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nombres.add_child(l)
	_colocar(p, Control.PRESET_TOP_LEFT)
	p.tooltip_text = "Lo que el sonar enemigo puede captar de tu flota.\nQuieta o en sigilo: oculta · toda máquina o sobremarcha: en el sonar\ndisparar, hacer ping o cargar el Aliento: delatada"


func _crear_reloj() -> void:
	var p := _panel(380)
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 16)
	p.add_child(h)
	_reloj = _etiqueta("00:00", 30)
	h.add_child(_reloj)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override(&"separation", 3)
	h.add_child(v)
	_arca_estado = _etiqueta("Arca enemiga", 13, C_DIM)
	v.add_child(_arca_estado)
	_arca_casco = _barra(C_CASCO, 9)
	v.add_child(_arca_casco)
	_colocar(p, Control.PRESET_CENTER_TOP, 16)
	_aviso = _etiqueta("", 15, C_AMBAR)
	_aviso.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_aviso.add_theme_constant_override(&"outline_size", 4)
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.custom_minimum_size = Vector2(800, 0)
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_aviso)
	_colocar(_aviso, Control.PRESET_CENTER_TOP, 100)


func _crear_ayuda_y_dificultad() -> void:
	var p := _panel()
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 4)
	p.add_child(v)
	var ayuda := _boton("?  Ayuda", "Pausa la batalla y abre el glosario", abrir_glosario)
	ayuda.custom_minimum_size.y = 28
	_botones["ayuda"] = ayuda
	var cabecera := HBoxContainer.new()
	v.add_child(cabecera)
	var titulo := _etiqueta("Dificultad (reinicia el escenario)", 12, C_DIM)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecera.add_child(titulo)
	cabecera.add_child(ayuda)
	var f := HBoxContainer.new()
	f.add_theme_constant_override(&"separation", 5)
	v.add_child(f)
	for i in AjustesBatalla.PERFILES.size():
		var perfil: PerfilDificultad = escena.perfil_de(i)
		var b := _boton(perfil.nombre, "Reiniciar en %s: %s" % [perfil.nombre, perfil.descripcion],
				func(): escena.elegir_dificultad(i), 120)
		b.toggle_mode = true
		f.add_child(b)
		_botones["dificultad_%d" % i] = b
	_colocar(p, Control.PRESET_TOP_RIGHT)


## Vuelve a poner el reloj a cero (al reiniciar el escenario).
func reiniciar() -> void:
	_t_batalla = 0.0
	_ultimo_disparo.clear()
	_terminada = false
	_cerrar_final()


## Enseña el resultado de la batalla y para el reloj.
func mostrar_final(victoria: bool, detalle: String) -> void:
	_cerrar_final()
	_terminada = true
	_final = _panel(420)
	_final.name = "Final"
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 10)
	_final.add_child(v)
	for l: Label in [_etiqueta("Victoria" if victoria else "Derrota", 40, C_CIAN if victoria else C_ROJO),
			_etiqueta("%s\nTiempo: %s" % [detalle, _reloj.text], 16)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override(&"separation", 8)
	v.add_child(h)
	h.add_child(_boton("Repetir", "Empezar la batalla otra vez, con la misma dificultad", func(): escena.repetir_batalla(), 150))
	h.add_child(_boton("Seguir mirando", "Cerrar este panel y quedarse en el mapa", _cerrar_final, 150))
	if escena.pantalla_previa != "":
		h.add_child(_boton(escena.texto_previa, "Volver a preparar la batalla", func(): escena.volver_a_preparar(), 150))
	h.add_child(_boton("Volver al título", "Salir de la batalla", func(): escena.volver_al_titulo(), 150))
	_colocar(_final, Control.PRESET_CENTER)
	_final.grow_vertical = Control.GROW_DIRECTION_BOTH


func _cerrar_final() -> void:
	if is_instance_valid(_final):
		_final.queue_free()
	_final = null


## Para la batalla y ofrece seguir, repetirla o volver al título.
func pausar() -> void:
	if is_instance_valid(_pausa):
		return
	visible = true  # con la interfaz oculta (H) no se vería cómo seguir
	get_tree().paused = true
	_pausa = _panel(300)
	_pausa.name = "Pausa"
	_pausa.process_mode = Node.PROCESS_MODE_ALWAYS
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	_pausa.add_child(v)
	var titulo := _etiqueta("Pausa", 32, C_CIAN)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(titulo)
	var seguir := _boton("Seguir", "Volver a la batalla (Esc)", reanudar, 260)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	seguir.shortcut = Shortcut.new()
	seguir.shortcut.events = [esc]
	v.add_child(seguir)
	v.add_child(_control_volumen())
	v.add_child(_boton("Repetir la batalla", "Empezarla otra vez, con la misma dificultad", func():
		reanudar()
		escena.repetir_batalla(), 260))
	if escena.pantalla_previa != "":
		v.add_child(_boton(escena.texto_previa, "Volver a preparar la batalla", func(): escena.volver_a_preparar(), 260))
	v.add_child(_boton("Volver al título", "Salir de la batalla", func(): escena.volver_al_titulo(), 260))
	_colocar(_pausa, Control.PRESET_CENTER)
	_pausa.grow_vertical = Control.GROW_DIRECTION_BOTH


## El volumen general. Al soltarlo suena un ping, para juzgarlo con la batalla parada.
func _control_volumen() -> Control:
	var v := VBoxContainer.new()
	var fila := HBoxContainer.new()
	var nombre := _etiqueta("Volumen")
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(nombre)
	var cifra := _etiqueta("", 15, C_CIAN)
	fila.add_child(cifra)
	v.add_child(fila)
	var control := HSlider.new()
	control.name = "Volumen"
	control.custom_minimum_size = Vector2(260, 32)
	control.focus_mode = Control.FOCUS_NONE
	control.max_value = 100.0
	control.step = 5.0
	control.value = roundf(AjustesBatalla.volumen * 100.0)
	cifra.text = "%d %%" % control.value
	var muestra := AudioStreamPlayer.new()
	muestra.stream = PingSonar.SONIDO.tomas[0]
	muestra.bus = PingSonar.SONIDO.bus
	control.add_child(muestra)
	control.value_changed.connect(func(x: float) -> void:
		AjustesBatalla.volumen = x / 100.0
		cifra.text = "%d %%" % x)
	control.drag_ended.connect(func(_cambio: bool) -> void: muestra.play())
	control.tree_exiting.connect(AjustesBatalla.guardar)
	v.add_child(control)
	return v


func reanudar() -> void:
	get_tree().paused = false
	if is_instance_valid(_pausa):
		_pausa.queue_free()
	_pausa = null


## Para la batalla y abre encima el glosario; al cerrarlo sigue donde estaba.
func abrir_glosario() -> void:
	if is_instance_valid(_glosario):
		return
	get_tree().paused = true
	# El glosario la tapa entera: no se gasta en dibujarla.
	get_viewport().disable_3d = true
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	_glosario = CanvasLayer.new()
	_glosario.layer = 10
	_glosario.process_mode = Node.PROCESS_MODE_ALWAYS
	var g: Control = load(GLOSARIO).instantiate()
	g.volver_a_batalla = cerrar_glosario
	_glosario.add_child(g)
	add_child(_glosario)


func cerrar_glosario() -> void:
	# La batalla sigue cuando las naves de la práctica ya no están: si no, su visión
	# y la IA las contarían durante un fotograma.
	_glosario.tree_exited.connect(func() -> void:
		get_viewport().disable_3d = false
		get_tree().paused = false, CONNECT_DEFERRED)
	_glosario.queue_free()


func _crear_minimapa() -> void:
	var p := _panel(280)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(_etiqueta("Minimapa · barrido de sonar", 13, C_DIM))
	_minimapa = Minimapa.new()
	_minimapa.hud = self
	_minimapa.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_minimapa.tooltip_text = "Clic izq.: llevar la cámara · Clic der.: mover las elegidas en sigilo"
	v.add_child(_minimapa)
	_colocar(p, Control.PRESET_BOTTOM_LEFT)


func _crear_tarjetas() -> void:
	var p := _panel()
	p.name = "Tarjetas"
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 6)
	p.add_child(v)
	_pestanas = HBoxContainer.new()
	_pestanas.add_theme_constant_override(&"separation", 6)
	v.add_child(_pestanas)
	_rejilla = GridContainer.new()
	_rejilla.columns = 10
	_rejilla.add_theme_constant_override(&"h_separation", 6)
	_rejilla.add_theme_constant_override(&"v_separation", 6)
	v.add_child(_rejilla)
	_colocar(p, Control.PRESET_CENTER_BOTTOM)


func _boton(texto: String, ayuda: String, accion: Callable, ancho := 76.0) -> Button:
	var b := Button.new()
	b.text = texto
	b.tooltip_text = ayuda
	b.custom_minimum_size = Vector2(ancho, 40)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override(&"font_size", 14)
	for estado in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed"]:
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(4)
		s.set_border_width_all(1)
		s.border_color = C_BORDE
		s.bg_color = Color(0.07, 0.10, 0.13)
		if estado == &"hover":
			s.border_color = C_CIAN
		elif estado == &"pressed" or estado == &"hover_pressed":
			s.bg_color = Color(0.09, 0.19, 0.22)
			s.border_color = C_CIAN
		elif estado == &"disabled":
			s.bg_color = Color(0.05, 0.07, 0.08)
		b.add_theme_stylebox_override(estado, s)
	b.add_theme_color_override(&"font_pressed_color", C_CIAN)
	b.add_theme_color_override(&"font_hover_pressed_color", C_CIAN)
	b.add_theme_color_override(&"font_disabled_color", Color(0.3, 0.36, 0.38))
	b.pressed.connect(accion)
	return b


func _fila(v: VBoxContainer, titulo: String) -> HBoxContainer:
	v.add_child(_etiqueta(titulo, 12, C_DIM))
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 5)
	v.add_child(h)
	return h


func _crear_ordenes() -> void:
	_ordenes = _panel()
	var todo := VBoxContainer.new()
	todo.add_theme_constant_override(&"separation", 4)
	_ordenes.add_child(todo)
	var cabecera := HBoxContainer.new()
	cabecera.mouse_filter = Control.MOUSE_FILTER_STOP
	cabecera.mouse_default_cursor_shape = Control.CURSOR_MOVE
	cabecera.tooltip_text = "Arrastra para mover este panel"
	cabecera.gui_input.connect(_arrastrar_ordenes)
	todo.add_child(cabecera)
	var titulo := _etiqueta("Órdenes")
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecera.add_child(titulo)
	_boton_plegar = _boton("Plegar", "Esconder o enseñar las órdenes; las teclas siguen funcionando", plegar_ordenes)
	_boton_plegar.custom_minimum_size.y = 28
	cabecera.add_child(_boton_plegar)
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 4)
	todo.add_child(v)
	_cuerpo_ordenes = v
	var f := _fila(v, "Formación")
	for i in FormacionFlota.NOMBRES.size():
		var nombre: String = FormacionFlota.NOMBRES[i]
		var b := _boton(BOTONES_FORMACION[i], "%s (tecla %s)" % [nombre, TECLAS_FORMACION[i]],
				func(): escena.poner_formacion(i as FormacionFlota.Tipo), 92)
		b.toggle_mode = true
		f.add_child(b)
		_botones["formacion_%d" % i] = b
	var m := _fila(v, "Marcha")
	for d in [["sigilo", "Sigilo", "Media velocidad: el sonar pasivo enemigo no la oye (clic der.)", GrupoFlota.SIGILO],
			["toda", "Toda máquina", "Velocidad máxima: el sonar enemigo la capta (doble clic der.)", GrupoFlota.TODA]]:
		var b := _boton(d[1], d[2], _poner_marcha.bind(d[3]), 128)
		b.toggle_mode = true
		m.add_child(b)
		_botones[d[0]] = b
	var sm := _boton("Sobremarcha", "+30 % sobre toda máquina, 20 s; luego se enfría 20 s (U)", func(): escena.alternar_sobremarcha(), 128)
	sm.toggle_mode = true
	m.add_child(sm)
	_botones["sobremarcha"] = sm
	var a := _fila(v, "Armas")
	for d in [["fuego", "Fuego", "Encendido: las elegidas disparan solas. Apagado: alto el fuego, también al moverse (Espacio)", func(): escena.alternar_fuego()],
			["torpedos", "Torpedos", "Las elegidas giran y lanzan los torpedos de proa (Q)", func(): escena.torpedos()],
			["aliento", "Aliento", "Superarma de proa del Arca: gira, carga 15 s y dispara (E)\nCrisol: Aliento de Batis · Tenebrario: Apagavelas, que deja sin energía a lo que atraviesa\nSin naves elegidas: pasa de un Arca a otra para elegir a dónde dispara", func(): escena.aliento()],
			["purga", "Purgar", "Purgar el calor de las torretas de las elegidas (P)", _purgar],
			["bengala", "Bengala", "Pon varias zonas con clic izq. y dispáralas pulsando otra vez (B). Una por nave elegida; recarga 15 s", func(): escena.bengalas.alternar()]]:
		var b := _boton(d[1], d[2], d[3], 88)
		if d[0] in ["fuego", "aliento", "bengala"]:
			b.toggle_mode = true
		a.add_child(b)
		_botones[d[0]] = b
	var s := _fila(v, "Sonar")
	var ping := _boton("Ping", "Sonar activo (K): marca e identifica a los enemigos a 1.000 m (1.300 el Ascua y la Vigilia) sin roca por medio.\nLo lanza una de las elegidas, la de más alcance, y el enemigo la oye a 2.200 m.\nCada nave espera %.0f s entre pings." % PingSonar.ESPERA, func(): escena.ping(), 128)
	s.add_child(ping)
	_botones["ping"] = ping
	v.add_child(_etiqueta("Clic der. mover en sigilo · doble clic toda máquina\nClic der. sobre un enemigo: atacar · H ocultar la interfaz", 12, C_DIM))
	_colocar(_ordenes, Control.PRESET_BOTTOM_RIGHT)


func _arrastrar_ordenes(e: InputEvent) -> void:
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_ordenes_movidas = true
		_ordenes.position += e.relative
		_sujetar_ordenes()


## Que el panel movido no se salga de la pantalla.
func _sujetar_ordenes() -> void:
	if _ordenes_movidas:
		_ordenes.position = _ordenes.position.clamp(Vector2.ZERO, (size - _ordenes.size).max(Vector2.ZERO))


## Pliega o abre las órdenes. No se mueve la esquina del panel más cercana a la
## de la pantalla, para que plegado se quede en el borde.
func plegar_ordenes() -> void:
	var antes := _ordenes.get_rect()
	var centro := antes.get_center()
	var fija := Vector2(float(centro.x > size.x * 0.5), float(centro.y > size.y * 0.5))
	_cuerpo_ordenes.visible = not _cuerpo_ordenes.visible
	_boton_plegar.text = "Plegar" if _cuerpo_ordenes.visible else "Abrir"
	_ordenes.reset_size()
	_ordenes.position += (antes.size - _ordenes.size) * fija
	_sujetar_ordenes()


# --- Órdenes ---------------------------------------------------------------------------

func _grupos_elegidos() -> Array[GrupoFlota]:
	var lista: Array[GrupoFlota] = []
	for g: GrupoFlota in escena.grupos:
		if escena._elegidas().any(func(m): return m in g.motores):
			lista.append(g)
	return lista


func _poner_marcha(f: float) -> void:
	for g in _grupos_elegidos():
		g.poner_marcha(f)


func _purgar() -> void:
	for m: MotorNave in escena._elegidas():
		ArmamentoNave.de(m.nave).purgar()


## Elige una nave desde su tarjeta (Mayús suma o quita) o, con doble clic,
## lleva la cámara a ella.
func elegir(m: MotorNave, sumar: bool, centrar: bool) -> void:
	if centrar:
		MandoCamara.ir_a(escena._camara, m.nave.global_position)
		return
	if not sumar:
		escena.seleccion.clear()
		escena.seleccion.append(m)
	elif m in escena.seleccion:
		escena.seleccion.erase(m)
	else:
		escena.seleccion.append(m)


func _elegir_grupo(i: int) -> void:
	_pestana = i
	if i == 0:
		escena.seleccion = escena.motores.duplicate()
	else:
		var g: GrupoFlota = escena.grupos[i - 1]
		escena.seleccion = g.motores.duplicate()


# --- Cada fotograma --------------------------------------------------------------------

func _process(delta: float) -> void:
	if escena == null or not is_instance_valid(escena):
		return
	_t_batalla += delta
	if not _terminada:
		_reloj.text = "%02d:%02d" % [int(_t_batalla) / 60, int(_t_batalla) % 60]
	_actualizar_medidor_sonar()
	_actualizar_arca()
	_actualizar_tarjetas()
	_actualizar_botones()
	_aviso.text = ("⚠ " + escena._aviso) if escena._aviso_t > 0.0 else _ayuda_bengalas() + escena.punteria_aliento.ayuda()
	_minimapa.queue_redraw()


## Qué hacer mientras se apuntan bengalas ("" si no se apuntan).
func _ayuda_bengalas() -> String:
	var b: PunteriaBengalas = escena.bengalas
	if not b.activa:
		return ""
	if b.zonas.is_empty():
		return "Bengalas: clic izq. pone una zona" + (" · doble clic repite las últimas" if not b.ultima_salva.is_empty() else "")
	return "Bengalas %d/%d: clic izq. sobre la última (o B) dispara · clic der. la quita" % [b.zonas.size(), b.disponibles()]


## Lo que el sonar enemigo puede captar de una nave: 0 oculta · 1 en el sonar ·
## 2 delatada.
func nivel_sonar(m: MotorNave) -> int:
	var arm := ArmamentoNave.de(m.nave)
	if escena.vision._ruido.has(m.nave) or (arm and arm.estado_aliento == ArmamentoNave.EstadoAliento.CARGANDO):
		return 2
	# Disparó en el último barrido: una torreta brilló (fogonazo) o un tubo
	# acaba de lanzar.
	if arm:
		var barrido: float = escena.vision.periodo_barrido
		if arm.torretas.any(func(t): return t.brillo > 0.5):
			_ultimo_disparo[m] = _t_batalla
		if _t_batalla - _ultimo_disparo.get(m, -INF) < barrido:
			return 2
		for t in arm.tubos:
			if t.espera > (t.arma as ArmaDef).segundos_por_ciclo() - barrido:
				return 2
	if escena.vision.delatada_por_ping(m.nave):
		return 2
	if not m.en_sigilo() and absf(m.velocidad) > escena.vision.velocidad_ruidosa:
		return 1
	return 0


func _actualizar_medidor_sonar() -> void:
	var nivel := 0
	var quien := ""
	for m: MotorNave in escena.motores:
		var r := nivel_sonar(m)
		if r > nivel:
			nivel = r
			quien = m.nave.name
	for i in NIVELES_SONAR.size():
		_segmentos_sonar[i].color = COLORES_SONAR[i] if i <= nivel else Color(0.09, 0.13, 0.16)
	_texto_sonar.text = "Sonar enemigo" + ((" · la delata: " + quien) if nivel >= 2 else "")


## Casco que queda (0-1) según el daño recibido.
static func vida(arm: ArmamentoNave) -> float:
	return clampf(1.0 - arm.dano_recibido / arm.casco_max(), 0.0, 1.0)


func _actualizar_arca() -> void:
	var total := 0.0
	var dano := 0.0
	var visto: bool = not escena.vision.activa
	var hundida := true
	for arm: ArmamentoNave in escena.objetivos():
		total += arm.casco_max()
		dano += minf(arm.dano_recibido, arm.casco_max())
		if not arm.esta_hundida:
			hundida = false
			visto = visto or escena.vision.visibilidad_de(arm.nave) > 0.5
	_arca_casco.value = 1.0 - dano / maxf(total, 1.0)
	_arca_estado.text = "%s · %s" % [escena.nombre_objetivo, "hundida" if hundida
			else "%s · daño %.0f" % ["a la vista" if visto else "oculta", dano]]


func _actualizar_tarjetas() -> void:
	var firma := str(escena.motores.map(func(m): return m.get_instance_id()))
	if firma != _firma_flota:
		_firma_flota = firma
		for c in _rejilla.get_children():
			c.queue_free()
		for m: MotorNave in escena.motores:
			var t := Tarjeta.new()
			t.hud = self
			t.motor = m
			_rejilla.add_child(t)
		_rejilla.columns = mini(10, maxi(1, escena.motores.size()))
	var grupos := str(escena.grupos.map(func(g): return [g.get_instance_id(), g.tipo, g.motores.size()]))
	if grupos != _firma_grupos:
		_firma_grupos = grupos
		for c in _pestanas.get_children():
			c.queue_free()
		var todas := _boton("Todas · %d" % escena.motores.size(), "Elegir toda la flota (Tab)", _elegir_grupo.bind(0), 0)
		todas.custom_minimum_size = Vector2(0, 30)
		_pestanas.add_child(todas)
		for i in escena.grupos.size():
			var g: GrupoFlota = escena.grupos[i]
			var b := _boton("%d %s · %d" % [i + 1, BOTONES_FORMACION[g.tipo], g.motores.size()],
					"Elegir este grupo", _elegir_grupo.bind(i + 1), 0)
			b.custom_minimum_size = Vector2(0, 30)
			_pestanas.add_child(b)
	for t in _rejilla.get_children():
		t.queue_redraw()


func _actualizar_botones() -> void:
	for i in AjustesBatalla.PERFILES.size():
		if _botones.has("dificultad_%d" % i):
			_botones["dificultad_%d" % i].set_pressed_no_signal(escena._nivel == i)
	var gs := _grupos_elegidos()
	var g: GrupoFlota = gs[0] if not gs.is_empty() else null
	for i in FormacionFlota.NOMBRES.size():
		_botones["formacion_%d" % i].set_pressed_no_signal(g != null and g.tipo == i)
	_botones["sigilo"].set_pressed_no_signal(g != null and g.marcha <= GrupoFlota.SIGILO + 0.001)
	_botones["toda"].set_pressed_no_signal(g != null and g.marcha > GrupoFlota.SIGILO + 0.001)
	_botones["sobremarcha"].set_pressed_no_signal(g != null and g.sobremarcha)
	_botones["sobremarcha"].text = "Sobremarcha" if g == null or not g.recalentado() else "Enfriando"
	var lista: Array[MotorNave] = escena._elegidas()
	_botones["fuego"].set_pressed_no_signal(lista.any(escena.puede_disparar))
	var con_bengala: int = escena.bengalas.disponibles()
	_botones["bengala"].set_pressed_no_signal(escena.bengalas.activa)
	_botones["bengala"].disabled = con_bengala == 0
	_botones["bengala"].text = "Beng. %d/%d" % [con_bengala, lista.size()] if con_bengala > 0 else "Beng. %.0f s" % ceilf(escena.espera_bengalas())
	var espera_ping: float = escena.espera_ping()
	_botones["ping"].text = "Ping" if espera_ping <= 0.0 or espera_ping == INF else "Ping %.0f" % ceilf(espera_ping)
	_botones["ping"].disabled = espera_ping > 0.0
	var listos := 0
	var tubos := 0
	for m in lista:
		var arm := ArmamentoNave.de(m.nave)
		listos += arm.torpedos_listos()
		tubos += arm.tubos.size()
	_botones["torpedos"].text = "Torp. %d/%d" % [listos, tubos]
	_botones["torpedos"].disabled = listos == 0
	_actualizar_boton_aliento()


func _actualizar_boton_aliento() -> void:
	var b: Button = _botones["aliento"]
	b.set_pressed_no_signal(escena.punteria_aliento.activa())
	var m: MotorNave = escena.arca_del_aliento()
	if m == null:
		b.text = "Aliento"
		b.disabled = true
		return
	var arm := ArmamentoNave.de(m.nave)
	b.text = ["", arm.nombre_superarma(), "Cargando", "Apagón", "Espera"][arm.estado_aliento]
	if arm.estado_aliento > ArmamentoNave.EstadoAliento.LISTO:
		b.text += " %.0f" % arm.segundos_aliento()
	# Sin naves elegidas siempre se puede pasar a otra Arca.
	b.disabled = arm.sin_energia() and not escena.seleccion.is_empty()


# --- Tarjeta de una nave -----------------------------------------------------------------

class Tarjeta extends Control:
	var hud: HudBatalla
	var motor: MotorNave
	var _dano_antes := 0.0
	var _golpe := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(84, 104)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _ready() -> void:
		tooltip_text = "Clic: elegir · Mayús: sumar · doble clic: ir a la nave\n\n" + _modulos()

	## Lo que lleva montado, para comprobar en batalla lo elegido en el astillero.
	func _modulos() -> String:
		var cuenta := {}
		for a in ArmamentoNave.de(motor.nave).diseno.asignaciones:
			if a and a.modulo:
				cuenta[a.modulo.nombre] = cuenta.get(a.modulo.nombre, 0) + 1
		return "\n".join(cuenta.keys().map(func(n: String) -> String: return n if cuenta[n] == 1 else "%s ×%d" % [n, cuenta[n]]))

	func _process(delta: float) -> void:
		if not is_instance_valid(motor):
			return
		var arm := ArmamentoNave.de(motor.nave)
		if arm.dano_recibido > _dano_antes + 0.01:
			_golpe = 0.6
		_dano_antes = arm.dano_recibido
		_golpe = maxf(_golpe - delta, 0.0)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			hud.elegir(motor, e.shift_pressed, e.double_click)
			accept_event()

	func _draw() -> void:
		if not is_instance_valid(motor) or not is_instance_valid(hud.escena):
			return
		var arm := ArmamentoNave.de(motor.nave)
		var elegida: bool = motor in hud.escena.seleccion
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.06, 0.10, 0.12) if not elegida else Color(0.10, 0.12, 0.12))
		if _golpe > 0.0:
			draw_rect(r, Color(HudBatalla.C_ROJO, _golpe * 0.4))
		draw_rect(r, HudBatalla.C_SELECCION if elegida else HudBatalla.C_BORDE, false, 2.0 if elegida else 1.0)
		# Silueta: un triángulo mayor cuanto más tonelaje.
		var ton := float(arm.diseno.casco.tonelaje)
		var s := 9.0 + ton * 4.0
		var c := Vector2(size.x * 0.5, 30)
		var col := Color(1.0, 0.82, 0.48) if ton >= 3 else HudBatalla.C_CIAN
		draw_colored_polygon(PackedVector2Array([c + Vector2(s * 1.3, 0), c + Vector2(-s, -s * 0.7), c + Vector2(-s * 0.55, 0), c + Vector2(-s, s * 0.7)]), col)
		# Gema: punto con su escalón de sonar.
		var nivel := hud.nivel_sonar(motor)
		draw_circle(Vector2(size.x - 11, 11), 5.0, HudBatalla.COLORES_SONAR[nivel].lightened(0.2))
		var fuente := get_theme_default_font()
		draw_string(fuente, Vector2(6, 64), String(motor.nave.name), HORIZONTAL_ALIGNMENT_CENTER, size.x - 12, 12, HudBatalla.C_INK)
		_barra(73, HudBatalla.vida(arm), HudBatalla.C_CASCO, 9)
		_barra(88, motor.calor / MotorNave.CALOR_MAX, HudBatalla.C_AMBAR if not motor.recalentado else HudBatalla.C_ROJO, 3)
		# Torpedos listos: un punto por tubo.
		for i in arm.tubos.size():
			draw_circle(Vector2(10 + i * 9, 97), 3.0, HudBatalla.C_CIAN if i < arm.torpedos_listos() else Color(0.2, 0.26, 0.28))
		if arm.sin_energia():
			draw_rect(r, Color(0.0, 0.0, 0.03, 0.65))
			draw_string(fuente, Vector2(6, 34), "Sin energía", HORIZONTAL_ALIGNMENT_CENTER, size.x - 12, 12, HudBatalla.C_INK)
			draw_string(fuente, Vector2(6, 50), "%.0f s" % ceilf(arm.segundos_sin_energia()), HORIZONTAL_ALIGNMENT_CENTER, size.x - 12, 12, HudBatalla.C_INK)

	func _barra(y: float, p: float, col: Color, alto: float) -> void:
		draw_rect(Rect2(8, y, size.x - 16, alto), Color(0.1, 0.15, 0.18))
		draw_rect(Rect2(8, y, (size.x - 16) * clampf(p, 0.0, 1.0), alto), col)


# --- Minimapa ------------------------------------------------------------------------------

class Minimapa extends Control:
	var hud: HudBatalla
	var _fondo: ImageTexture
	var _mapa: MapaAbismo
	var _lado := 5000.0
	var _origen := Vector3.ZERO

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true
		custom_minimum_size = Vector2(256, 236)

	## Pinta una vez la roca del mapa (lo no navegable) en una imagen pequeña.
	func _preparar() -> void:
		_mapa = hud.escena._mapa.get_node("Relieve")
		_lado = maxf(_mapa.tamano.x, _mapa.tamano.y)
		_origen = _mapa.global_position
		const N := 96
		var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
		for y in N:
			for x in N:
				var p := _mundo(Vector2((x + 0.5) / N, (y + 0.5) / N))
				img.set_pixel(x, y, Color(0.03, 0.05, 0.06) if _mapa.es_navegable(p) else Color(0.12, 0.17, 0.2))
		_fondo = ImageTexture.create_from_image(img)

	func _cuadro() -> Rect2:
		var l := minf(size.x, size.y)
		return Rect2((size - Vector2(l, l)) * 0.5, Vector2(l, l))

	## De fracción del mapa (0-1) a punto del mundo, y al revés.
	func _mundo(f: Vector2) -> Vector3:
		return _origen + Vector3((f.x - 0.5) * _lado, 0, (f.y - 0.5) * _lado)

	func _pantalla(p: Vector3) -> Vector2:
		var q := _cuadro()
		return q.position + Vector2((p.x - _origen.x) / _lado + 0.5, (p.z - _origen.z) / _lado + 0.5) * q.size

	func _gui_input(e: InputEvent) -> void:
		if not (e is InputEventMouseButton and e.pressed) or _fondo == null:
			return
		var q := _cuadro()
		var p := _mundo((e.position - q.position) / q.size)
		if e.button_index == MOUSE_BUTTON_LEFT:
			MandoCamara.ir_a(hud.escena._camara, p)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			p.y = hud.escena.PLANO
			hud.escena.ordenar(p, NAN, e.shift_pressed, GrupoFlota.SIGILO)
		accept_event()

	func _draw() -> void:
		if hud == null or not is_instance_valid(hud.escena):
			return
		if _fondo == null:
			_preparar()
		var q := _cuadro()
		var esc: Node = hud.escena
		draw_texture_rect(_fondo, q, false)
		draw_rect(q, HudBatalla.C_BORDE, false, 1.0)
		var vision: SistemaVision = esc.vision
		# Barrido del sonar: una línea que da la vuelta en cada periodo.
		var centro := _pantalla(esc._centro_flota())
		var ang: float = fmod(hud._t_batalla, vision.periodo_barrido) / vision.periodo_barrido * TAU - PI * 0.5
		var alcance := 1500.0 / _lado * q.size.x
		draw_arc(centro, alcance, 0, TAU, 48, Color(HudBatalla.C_CIAN, 0.15), 1.0)
		draw_line(centro, centro + Vector2.from_angle(ang) * alcance, Color(HudBatalla.C_CIAN, 0.5), 1.5)
		# Ondas de los pings: tuyos y enemigos que se oyen.
		for p in vision.pings_audibles():
			var cp := vision.color_ping_propio if p.bando == vision.bando_jugador else vision.color_ping_enemigo
			draw_arc(_pantalla(p.origen), p.radio / _lado * q.size.x, 0, TAU, 48, Color(cp, 0.9 if p.radio < p.alcance else 0.35), 1.5)
		# Contactos: aro azul sin identificar, punto naranja identificado, triángulo rojo torpedo.
		# Aro partido: se le oye a través de la roca.
		if vision.activa:
			for c in vision.contactos_actuales():
				var s := _pantalla(c.posicion)
				if c.torpedo:
					var d := Vector2(c.direccion.x, c.direccion.z).normalized() * 5.0
					draw_colored_polygon(PackedVector2Array([s + d, s - d + d.orthogonal() * 0.7, s - d - d.orthogonal() * 0.7]), HudBatalla.C_ROJO)
					continue
				var conocido: bool = vision.identificadas.has(c.unidad)
				var cc := HudBatalla.C_NARANJA if conocido else HudBatalla.C_AZUL
				if conocido:
					draw_circle(s, 2.5 if c.tras_roca else 3.5, cc)
				if c.tras_roca:
					MarcasContacto.aro_discontinuo(self, s, 5.5, cc)
				elif not conocido:
					draw_arc(s, 4.0, 0, TAU, 12, cc, 1.5)
		for n in esc.enemigos():
			if not vision.activa or vision.visibilidad_de(n) > 0.3:
				draw_rect(Rect2(_pantalla(n.global_position) - Vector2(4, 4), Vector2(8, 8)), HudBatalla.C_NARANJA, false, 1.5)
		for m: MotorNave in esc.motores:
			var col := HudBatalla.C_SELECCION if m in esc.seleccion else HudBatalla.C_CIAN
			draw_circle(_pantalla(m.nave.global_position), 2.5 + float(ArmamentoNave.de(m.nave).diseno.casco.tonelaje) * 0.5, col)
		# Lo que ve la cámara: las cuatro esquinas de la pantalla sobre el plano.
		var cam: Camera3D = esc._camara
		var vp := cam.get_viewport().get_visible_rect().size
		var esquinas := PackedVector2Array()
		for e in [Vector2.ZERO, Vector2(vp.x, 0), vp, Vector2(0, vp.y)]:
			var o := cam.project_ray_origin(e)
			var dir := cam.project_ray_normal(e)
			if dir.y > -0.01:
				return
			var p := o + dir * (-o.y / dir.y)
			esquinas.append(_pantalla(p))
		esquinas.append(esquinas[0])
		draw_polyline(esquinas, Color(1, 1, 1, 0.5), 1.0)
