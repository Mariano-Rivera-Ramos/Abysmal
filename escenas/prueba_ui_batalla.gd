## Prueba de la interfaz de batalla "Mando clásico" (boceto A), al estilo
## Total War, sobre la prueba de ataque al Arca: el mismo mapa, la misma flota
## de la Forja y el mismo Arca enemiga quieta, con la niebla en Abisal.
##
## Todo lo de la prueba de ataque funciona igual (teclas y ratón); la interfaz
## (nucleo/interfaz/hud_batalla.gd) añade:
##   - medidor de ruido de la flota, arriba a la izquierda
##   - reloj y estado del Arca enemiga, arriba en el centro
##   - minimapa con el barrido del sonar: clic izq. lleva la cámara, clic der.
##     manda a las elegidas en sigilo (Mayús = en cola)
##   - tarjetas de las naves: clic elige, Mayús suma, doble clic va a la nave;
##     pestañas por grupo
##   - botones de formación, marcha y armas (con la tecla de cada uno en la
##     ayuda). Ping, escudo y modo silencio salen apagados: aún no existen.
##   H oculta la interfaz. Bengala: el botón la arma y el siguiente clic en el
##   mapa la lanza (Esc la desarma); la tecla B la lanza donde está el ratón.
##
## Empieza con 10 naves (T cambia entre 5, 10 y 20), en Abisal sin círculos de
## luz: solo alumbran gemas, motores, fogonazos y explosiones (O los vuelve a
## poner; ver prueba_ataque_arca.gd).
##
## Capturas: godot --path . res://escenas/prueba_ui_batalla.tscn -- --capturas=<carpeta>
extends "res://escenas/prueba_ataque_arca.gd"

var hud: HudBatalla


func _ready() -> void:
	hud = HudBatalla.new()
	hud.name = "HudBatalla"
	hud.escena = self
	$Interfaz.add_child(hud)
	super()
	_texto.visible = false
	# Aquí se juzga cómo se ve la batalla: sin los círculos de luz.
	_solo_luz_natural = true
	_aplicar_luz_natural()
	if not _automatico:
		crear_flota(10)
		get_window().mode = Window.MODE_MAXIMIZED


func _unhandled_input(e: InputEvent) -> void:
	if not _automatico:
		if e is InputEventKey and e.pressed and not e.echo:
			if e.keycode == KEY_H:
				hud.visible = not hud.visible
				get_viewport().set_input_as_handled()
				return
			if e.keycode == KEY_ESCAPE and hud.bengala_armada:
				hud.bengala_armada = false
				get_viewport().set_input_as_handled()
				return
		if hud.bengala_armada and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			var p: Variant = _punto_bajo_raton(e.position)
			if p != null:
				lanzar_bengala(p)
			hud.bengala_armada = false
			get_viewport().set_input_as_handled()
			return
	super(e)


# --- Capturas ------------------------------------------------------------------------

func _capturar(carpeta: String) -> void:
	_automatico = true
	DirAccess.make_dir_recursive_absolute(carpeta)
	get_window().size = Vector2i(1920, 1080)
	await _esperar(0.5)
	_texto.visible = false
	crear_flota(10)
	await _esperar(1.5)
	# 1. Al empezar: flota quieta, en silencio, todas elegidas.
	_vista(_centro_flota(), 1400.0, -60.0)
	await _esperar(1.0)
	await _foto(carpeta, "01_ui_inicio")
	# 2. Un grupo de cinco elegido y a toda máquina hacia el Arca.
	seleccion.clear()
	seleccion.append_array(motores.slice(0, 5))
	_automatico = false
	poner_formacion(FormacionFlota.Tipo.CUNA)
	ordenar(_centro_flota().lerp(POS_ARCA, 0.45), NAN, false, GrupoFlota.TODA)
	await _esperar(4.0)
	_pivote.position = _centro_flota()
	await _esperar(0.5)
	await _foto(carpeta, "02_ui_grupo_toda_maquina")
	# 3. Todas atacan el Arca: se acercan y disparan (el ruido sube a Delatado).
	seleccion = motores.duplicate()
	atacar(arca.nave, GrupoFlota.TODA)
	var t := 0.0
	while t < 40.0 and arca.dano_recibido < 1.0:
		await _esperar(0.5)
		t += 0.5
		_pivote.position = _pivote.position.lerp(_centro_flota().lerp(POS_ARCA, 0.4), 0.3)
	await _esperar(4.0)
	await _foto(carpeta, "03_ui_atacando")
	# 4. Una sola nave elegida desde su tarjeta.
	seleccion.clear()
	seleccion.append(motores[1])
	await _esperar(0.5)
	await _foto(carpeta, "04_ui_una_nave")
	get_tree().quit()
