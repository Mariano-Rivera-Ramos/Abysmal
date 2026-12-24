## Editor de naves: el mapa de prueba con luz y sin niebla, para colocar las naves
## que se quieran en los dos bandos y luego probarlas (batalla_editor.tscn). A la
## izquierda tus naves, a la derecha las enemigas; salen de AjustesEditor.catalogo.
##
##   Botón de una nave    arrastrarlo al mapa pone una ahí; un clic la elige para
##                        colocar varias, y otro deja de colocar
##   Clic izquierdo       con una nave elegida, ponerla (arrastrar = hacia dónde
##                        mira); sin ninguna, seleccionar la de debajo y arrastrarla
##   Clic derecho         quitar la nave de debajo; en el agua, dejar de colocar
##   Q / E                girar la que se va a colocar o la seleccionada
##   Supr                 quitar la seleccionada
##   Esc                  dejar de colocar; si no se coloca nada, volver al título
##   Cámara: como en la batalla (MandoCamara)
##
## Capturas: godot --path . res://escenas/editor.tscn -- --capturas=<carpeta>
extends "res://escenas/escena_mapa.gd"

const TITULO := "res://escenas/titulo.tscn"
const BATALLA := "res://escenas/batalla_editor.tscn"
const TEMA := preload("res://datos/temas/astillero_forja.tres")
const ZAFIRO := preload("res://datos/afinaciones/zafiro_hielo.tres")
const FUNCIONANDO := preload("res://datos/estados_gema/funcionando.tres")
const BANDOS := ["Tu flota", "Flota enemiga"]
const C_BANDOS := [HudBatalla.C_CIAN, HudBatalla.C_NARANJA]
const AYUDA := "Arrastra una nave de la lista al mapa, o elígela y haz clic en el agua para poner varias.\nSin nave elegida: arrastra una del mapa para moverla · Q y E la giran · clic derecho la quita."
const GIRO := PI / 12.0
## Píxeles a partir de los que un clic es un arrastre.
const ARRASTRE := 12.0

var empezar: Button

## Lo que se va a colocar (null = nada) y de qué bando.
var _pincel: DisenoNave
var _bando := 0
var _rumbos: Array[float] = [AjustesEditor.rumbo_inicial(0), AjustesEditor.rumbo_inicial(1)]
## La nave que sigue al cursor mientras se coloca.
var _fantasma: Node3D
var _elegida: AjustesEditor.NaveColocada
## NaveColocada -> su modelo en el mapa.
var _modelos := {}
## CascoDef -> radio en planta (m).
var _radios := {}
## Dónde se pulsó cada botón: en pantalla (null = suelto) y, el izquierdo, en el agua.
var _izq_pantalla: Variant = null
var _izq_agua := Vector3.ZERO
var _der_pantalla: Variant = null
var _moviendo := false
## Lo mismo para el botón de una nave de la lista (null = suelto).
var _lista_pantalla: Variant = null
## Se está arrastrando una nave desde la lista.
var _sacando := false
## Los paneles que tapan el mapa.
var _paneles: Array[Control] = []
var _lineas: DibujoOrdenes
var _mat_mal := DibujoOrdenes.material(Color(1.0, 0.15, 0.1))
var _mat_elegida := DibujoOrdenes.material(Color.WHITE)
var _mat_bandos: Array[StandardMaterial3D] = []
var _ui: Control
var _ayuda: Label
var _telon: ColorRect
var _refrescos: Array[Callable] = []


func _ready() -> void:
	_mapa.get_node("Atmosfera").camara = _camara
	_crear_luz_de_trabajo()
	_lineas = DibujoOrdenes.new(PLANO - 4.0)
	add_child(_lineas)
	for c in C_BANDOS:
		_mat_bandos.append(DibujoOrdenes.material(c))
	_construir()
	for n in AjustesEditor.naves:
		_modelos[n] = _crear_modelo(n.diseno, n.bando)
		_situar(n)
	_refrescar()
	var carpeta := _argumento("--capturas")
	if carpeta != "":
		_capturar(carpeta)
	else:
		get_window().mode = Window.MODE_MAXIMIZED


func _process(delta: float) -> void:
	MandoCamara.teclas(_camara, delta, _distancia)
	_seguir_cursor()
	for n: AjustesEditor.NaveColocada in _modelos:
		_pintar(_modelos[n], n.diseno, n.rumbo, _mat_elegida if n == _elegida else _mat_bandos[n.bando])
	if _fantasma and _fantasma.visible:
		_pintar(_fantasma, _pincel, _rumbos[_bando], _mat_bandos[_bando] if puede_ponerse(_pincel, _fantasma.position) else _mat_mal)
	_lineas.volcar()


# --- Naves -----------------------------------------------------------------------------

func poner(diseno: DisenoNave, bando: int, punto: Vector3, rumbo: float) -> bool:
	if AjustesEditor.de_bando(bando).size() >= AjustesEditor.MAX_POR_BANDO:
		_avisar("Caben %d naves por bando." % AjustesEditor.MAX_POR_BANDO)
		return false
	if not puede_ponerse(diseno, punto):
		_avisar("Ahí no cabe: hay roca u otra nave.")
		return false
	var n := AjustesEditor.colocar(diseno, bando, Vector3(punto.x, 0.0, punto.z), rumbo)
	_modelos[n] = _crear_modelo(diseno, bando)
	_situar(n)
	_avisar("")
	_refrescar()
	return true


func quitar(n: AjustesEditor.NaveColocada) -> void:
	AjustesEditor.naves.erase(n)
	_modelos[n].queue_free()
	_modelos.erase(n)
	if _elegida == n:
		_elegida = null
	_refrescar()


func vaciar(bando: int) -> void:
	for n in AjustesEditor.de_bando(bando):
		quitar(n)


## ¿Cabe ahí, mire hacia donde mire, sin tocar la roca ni otra nave que no sea `salvo`?
func puede_ponerse(diseno: DisenoNave, punto: Vector3, salvo: AjustesEditor.NaveColocada = null) -> bool:
	var relieve: MapaAbismo = _mapa.get_node("Relieve")
	var radio: float = _radio(diseno.casco)
	if not relieve.es_navegable(punto) or not RutasMapa.de(relieve).cabe(punto, radio):
		return false
	return not AjustesEditor.naves.any(func(n: AjustesEditor.NaveColocada) -> bool:
		return n != salvo and MotorNave.distancia_plana(n.posicion, punto) < radio + _radio(n.diseno.casco))


func nave_bajo(cursor: Vector2) -> AjustesEditor.NaveColocada:
	var mejor: AjustesEditor.NaveColocada = null
	var mejor_d := INF
	for n: AjustesEditor.NaveColocada in _modelos:
		var d := _distancia_clic(cursor, _modelos[n].position, _radio(n.diseno.casco))
		if d < mejor_d:
			mejor_d = d
			mejor = n
	return mejor


func _radio(casco: CascoDef) -> float:
	if not _radios.has(casco):
		var n: Node3D = casco.modelo.instantiate()
		add_child(n)
		_radios[casco] = ArmamentoNave.radio_de_caja(ArmamentoNave.caja_de(n))
		n.free()
	return _radios[casco]


## Solo el modelo, con sus gemas encendidas y un aro: aquí no pelea.
func _crear_modelo(diseno: DisenoNave, bando: int) -> Node3D:
	var n: Node3D = diseno.casco.modelo.instantiate()
	add_child(n)
	AplicadorGemas.aplicar_a_todas(n, diseno.afinacion if bando == 0 else ZAFIRO, FUNCIONANDO)
	var radio := _radio(diseno.casco)
	var aro := DibujoOrdenes.aro(radio * 1.05, maxf(2.0, radio * 0.06), _mat_bandos[bando])
	aro.name = "Aro"
	aro.position.y = -6.0
	n.add_child(aro)
	return n


func _situar(n: AjustesEditor.NaveColocada) -> void:
	_modelos[n].position = n.posicion + Vector3(0, PLANO, 0)
	_modelos[n].rotation.y = n.rumbo


## El color del aro y la flecha del rumbo, que se leen desde lejos.
func _pintar(modelo: Node3D, diseno: DisenoNave, rumbo: float, material: StandardMaterial3D) -> void:
	(modelo.get_node("Aro") as MeshInstance3D).material_override = material
	_lineas.flecha(modelo.position, MotorNave.dir_de(rumbo), _radio(diseno.casco), material.albedo_color)


# --- Colocar con el ratón ----------------------------------------------------------------

## Elige qué nave se coloca; la misma otra vez, o null, deja de colocar.
func elegir_pincel(diseno: DisenoNave, bando: int) -> void:
	if diseno == _pincel and bando == _bando:
		diseno = null
	_pincel = diseno
	_bando = bando
	_elegida = null
	if _fantasma:
		_fantasma.queue_free()
		_fantasma = null
	if _pincel:
		_fantasma = _crear_modelo(_pincel, _bando)
		_fantasma.visible = false
	_refrescar()


func _seguir_cursor() -> void:
	if _fantasma == null:
		return
	var cursor := get_viewport().get_mouse_position()
	var punto: Variant = _izq_agua if _izq_pantalla != null else _punto_bajo_raton(cursor)
	_fantasma.visible = punto != null and (_izq_pantalla != null or not _sobre_panel(cursor))
	if punto != null:
		_fantasma.position = Vector3(punto.x, PLANO, punto.z)
		_fantasma.rotation.y = _rumbos[_bando]


## El arrastre de una nave de la lista al mapa. El botón pulsado se queda con el
## ratón hasta que se suelta, así que nada de esto llega a _unhandled_input.
func _entrada_boton(e: InputEvent, boton: Button, diseno: DisenoNave, bando: int) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_lista_pantalla = e.global_position
		else:
			# Soltar en el mismo botón es un clic: lo atiende `pressed`.
			if _sacando and not boton.get_global_rect().has_point(e.global_position):
				_soltar_de_lista(e.global_position)
			_lista_pantalla = null
			_sacando = false
	elif e is InputEventMouseMotion and _lista_pantalla != null and not _sacando:
		if e.global_position.distance_to(_lista_pantalla) >= ARRASTRE:
			_sacando = true
			if _pincel != diseno or _bando != bando:
				elegir_pincel(diseno, bando)


## Pone la nave arrastrada y la deja seleccionada, para girarla o moverla.
func _soltar_de_lista(cursor: Vector2) -> void:
	# Esc a medio arrastre ya la soltó.
	if _pincel == null:
		return
	var punto: Variant = null if _sobre_panel(cursor) else _punto_bajo_raton(cursor)
	var puesta: bool = punto != null and poner(_pincel, _bando, punto, _rumbos[_bando])
	elegir_pincel(null, _bando)
	if puesta:
		_elegida = AjustesEditor.naves[-1]


func _sobre_panel(cursor: Vector2) -> bool:
	return _paneles.any(func(p: Control) -> bool: return p.get_global_rect().has_point(cursor))


func _pulsar_izquierdo(cursor: Vector2) -> void:
	var punto: Variant = _punto_bajo_raton(cursor)
	if punto == null:
		return
	_izq_pantalla = cursor
	_izq_agua = punto
	_moviendo = false
	if _pincel == null:
		_elegida = nave_bajo(cursor)


func _arrastrar(cursor: Vector2) -> void:
	if not _moviendo and cursor.distance_to(_izq_pantalla) < ARRASTRE:
		return
	_moviendo = true
	var punto: Variant = _punto_bajo_raton(cursor)
	if punto == null:
		return
	if _pincel:
		_rumbos[_bando] = MotorNave.rumbo_de(punto - _izq_agua)
	elif _elegida and puede_ponerse(_elegida.diseno, punto, _elegida):
		_elegida.posicion = Vector3(punto.x, 0.0, punto.z)
		_situar(_elegida)


func _soltar_izquierdo() -> void:
	if _izq_pantalla != null and _pincel:
		poner(_pincel, _bando, _izq_agua, _rumbos[_bando])
	_izq_pantalla = null


func _soltar_derecho(cursor: Vector2) -> void:
	if _der_pantalla == null or cursor.distance_to(_der_pantalla) >= ARRASTRE:
		_der_pantalla = null
		return
	_der_pantalla = null
	var n := nave_bajo(cursor)
	if n:
		quitar(n)
	else:
		elegir_pincel(null, _bando)


func _girar(angulo: float) -> void:
	if _pincel:
		_rumbos[_bando] = wrapf(_rumbos[_bando] + angulo, -PI, PI)
	elif _elegida:
		_elegida.rumbo = wrapf(_elegida.rumbo + angulo, -PI, PI)
		_situar(_elegida)


func _unhandled_input(e: InputEvent) -> void:
	if _telon.visible:
		return
	_entrada_camara(e)
	if MandoCamara.ambos_botones(e):
		_izq_pantalla = null
		_der_pantalla = null
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_pulsar_izquierdo(e.position)
			else:
				_soltar_izquierdo()
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			if e.pressed:
				_der_pantalla = e.position
			else:
				_soltar_derecho(e.position)
	elif e is InputEventMouseMotion:
		if _izq_pantalla != null:
			_arrastrar(e.position)
	elif e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_Q:
				_girar(GIRO)
			KEY_E:
				_girar(-GIRO)
			KEY_DELETE:
				if _elegida:
					quitar(_elegida)
			KEY_ESCAPE:
				if e.echo:
					return
				if _pincel:
					elegir_pincel(null, _bando)
				else:
					_ir(TITULO)


# --- Interfaz ----------------------------------------------------------------------------

func _construir() -> void:
	_ui = MarginContainer.new()
	_ui.theme = TEMA
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for lado in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_ui.add_theme_constant_override(lado, 20)
	$Interfaz.add_child(_ui)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(col)
	var fila := HBoxContainer.new()
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fila)
	_ayuda = PiezasMenu.texto(AYUDA, 17, PiezasMenu.C_LOGO)
	_ayuda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ayuda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ayuda.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_ayuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ayuda.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_ayuda.add_theme_constant_override(&"outline_size", 5)
	var catalogo := AjustesEditor.catalogo()
	_paneles = [_panel_bando(0, catalogo), _panel_bando(1, catalogo), _pie()]
	fila.add_child(_paneles[0])
	fila.add_child(_ayuda)
	fila.add_child(_paneles[1])
	col.add_child(_paneles[2])
	# Sin foco: las flechas y el espacio son del mapa, no de los botones.
	for b: Button in _ui.find_children("*", "Button", true, false):
		b.focus_mode = Control.FOCUS_NONE
	_telon = PiezasMenu.telon()
	_telon.theme = TEMA
	$Interfaz.add_child(_telon)


func _panel_bando(bando: int, catalogo: Dictionary[String, Array]) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(250, 0)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", 8)
	p.add_child(v)
	var titulo := PiezasMenu.texto("", 24, C_BANDOS[bando])
	v.add_child(titulo)
	_refrescos.append(func(): titulo.text = "%s · %d" % [BANDOS[bando], AjustesEditor.de_bando(bando).size()])
	for faccion in catalogo:
		v.add_child(PiezasMenu.texto(faccion, 15, PiezasMenu.C_TEXTO))
		for diseno: DisenoNave in catalogo[faccion]:
			var b := PiezasMenu.boton("", elegir_pincel.bind(diseno, bando))
			b.toggle_mode = true
			b.gui_input.connect(_entrada_boton.bind(b, diseno, bando))
			v.add_child(b)
			_refrescos.append(func():
				var cuantas := AjustesEditor.de_bando(bando).filter(func(n): return n.diseno == diseno).size()
				b.text = diseno.casco.nombre + (" ×%d" % cuantas if cuantas > 0 else "")
				b.set_pressed_no_signal(_pincel == diseno and _bando == bando))
	var quitar_todas := PiezasMenu.boton("Quitar todas", vaciar.bind(bando))
	v.add_child(quitar_todas)
	_refrescos.append(func(): quitar_todas.disabled = AjustesEditor.de_bando(bando).is_empty())
	return p


func _pie() -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var h := HBoxContainer.new()
	h.add_theme_constant_override(&"separation", 24)
	p.add_child(h)
	h.add_child(PiezasMenu.boton("‹  Título", _ir.bind(TITULO), 130))
	var dificultad := PiezasMenu.dificultades(func(): return AjustesEditor.dificultad, _elegir_dificultad, _refrescos)
	dificultad.custom_minimum_size = Vector2(480, 0)
	h.add_child(dificultad)
	empezar = PiezasMenu.boton("Empezar", _ir.bind(BATALLA), 200)
	empezar.add_theme_font_size_override(&"font_size", 24)
	h.add_child(empezar)
	_refrescos.append(func():
		empezar.disabled = AjustesEditor.de_bando(0).is_empty() or AjustesEditor.de_bando(1).is_empty()
		empezar.tooltip_text = "Hace falta al menos una nave en cada bando" if empezar.disabled else "Jugar con estas naves")
	return p


func _elegir_dificultad(i: int) -> void:
	AjustesEditor.dificultad = i
	_refrescar()


func _refrescar() -> void:
	for r in _refrescos:
		r.call()


## Un aviso en lugar de la ayuda ("" = la ayuda otra vez).
func _avisar(aviso: String) -> void:
	_ayuda.text = aviso if aviso != "" else AYUDA
	_ayuda.add_theme_color_override(&"font_color", PiezasMenu.C_BRASA if aviso != "" else PiezasMenu.C_LOGO)


func _ir(escena: String) -> void:
	PiezasMenu.ir(_telon, escena)


# --- Capturas ----------------------------------------------------------------------------

func _capturar(carpeta: String) -> void:
	DirAccess.make_dir_recursive_absolute(carpeta)
	get_window().size = Vector2i(1920, 1080)
	await _esperar(1.5)
	await _foto(carpeta, "01_al_abrir")
	var ascua := FlotaJugador.ASCUA
	for i in 4:
		poner(ascua, 1, Vector3(-900, 0, -150 + i * 100), PI * 0.5)
	elegir_pincel(ascua, 0)
	get_viewport().warp_mouse(Vector2(700, 750))
	await _esperar(1.0)
	await _foto(carpeta, "02_colocando")
	elegir_pincel(null, 0)
	vaciar(1)
	await _esperar(0.5)
	await _foto(carpeta, "03_sin_enemigas")
	vaciar(0)
	var hadal: Array = AjustesEditor.catalogo()["Hadal"]
	for bando in 2:
		for i in hadal.size():
			poner(hadal[i], bando, AjustesEditor.sitio_inicial(bando, i), AjustesEditor.rumbo_inicial(bando))
	await _esperar(0.5)
	await _foto(carpeta, "04_hadal")
	# La batalla sigue con sus propias capturas, ahora con estas naves.
	_ir(BATALLA)
