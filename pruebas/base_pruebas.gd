## Base de los archivos `pruebas_*.gd`: contar comprobaciones y lo que usa más de uno.
## Cada archivo prueba un sistema y su `todas()` llama a cada prueba en una línea: plan.ps1 lee esas listas.
extends RefCounted

var arbol: SceneTree
var fallos := 0
var total := 0


func todas() -> void:
	pass


## Un mapa de roca maciza con una trinchera recta de `ancho` m a lo largo de X y una
## llanura aparte, sin añadir a la escena.
func _mapa_con_tallas(ancho := 200.0) -> MapaAbismo:
	var mapa := MapaAbismo.new()
	mapa.modo = MapaAbismo.Modo.ROCA_MACIZA
	mapa.despliegues = PackedVector2Array()
	mapa.tamano = Vector2(1200, 1200)
	mapa.resolucion = 10.0
	var t := TallaTrinchera.new()
	t.ancho = ancho
	t.irregularidad = 0.0
	var c := Curve3D.new()
	c.add_point(Vector3(-600, 0, 0))
	c.add_point(Vector3(600, 0, 0))
	t.curve = c
	mapa.add_child(t)
	var llanura := TallaLlanura.new()
	llanura.radio = 150.0
	llanura.irregularidad = 0.0
	llanura.position = Vector3(0, 0, 400)
	mapa.add_child(llanura)
	return mapa


## [param raiz]: dónde suele estar la causa, si se sabe. Solo se escribe al fallar.
func _comprobar(condicion: bool, descripcion: String, raiz := "") -> void:
	total += 1
	if condicion:
		print("  ok   ", descripcion)
	else:
		fallos += 1
		print("  FALLA ", descripcion)
		# El marco 0 es esta función; el 1, la prueba que la llamó.
		for traza in Engine.capture_script_backtraces():
			if traza.get_frame_count() > 1:
				print("        en %s:%d (%s)" % [traza.get_frame_file(1), traza.get_frame_line(1), traza.get_frame_function(1)])
		if raiz:
			print("        raíz: ", raiz)


## Sin ventana la pantalla mide 64×64 y las distancias en píxeles no valen: aquí
## van las escenas que se prueban con el ratón.
func _pantalla_de_prueba() -> SubViewport:
	var pantalla := SubViewport.new()
	pantalla.size = Vector2i(1920, 1080)
	arbol.root.add_child(pantalla)
	return pantalla


func _avanzar(segundos: float) -> void:
	for i in int(segundos * Engine.physics_ticks_per_second):
		await arbol.physics_frame


func _textos(nodo: Node) -> String:
	if nodo == null:
		return ""
	return "\n".join(nodo.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))


## Elegir con el botón izquierdo en `escena` (batalla o pantallita): clic, recuadro y Mayús.
func _prueba_recuadro(nombre: String, escena: Node, entrada: Callable) -> void:
	var naves: Array[MotorNave] = escena.motores
	var en_pantalla := func(m: MotorNave) -> Vector2: return escena._camara.unproject_position(m.nave.global_position)
	var arrastrar := func(caja: Rect2, sumar: bool) -> void:
		entrada.call(_evento_clic(caja.end, MOUSE_BUTTON_LEFT, false))
		var mover := InputEventMouseMotion.new()
		mover.position = caja.position
		mover.button_mask = MOUSE_BUTTON_MASK_LEFT
		entrada.call(mover)
		_comprobar(escena._recuadro.visible and escena._recuadro.get_rect().is_equal_approx(caja), "%s: el recuadro se ve mientras se arrastra" % nombre)
		var soltar := _evento_clic(caja.position, MOUSE_BUTTON_LEFT, false)
		soltar.pressed = false
		soltar.shift_pressed = sumar
		entrada.call(soltar)
	var a: Vector2 = en_pantalla.call(naves[0])
	var b: Vector2 = en_pantalla.call(naves[1])
	var dos := Rect2(a, Vector2.ZERO).expand(b).grow(10.0)
	var dentro := naves.filter(func(m: MotorNave) -> bool: return dos.has_point(en_pantalla.call(m)))
	arrastrar.call(dos, false)
	_comprobar(escena.seleccion == dentro and dentro.size() >= 2 and not escena._recuadro.visible, "%s: el recuadro elige las naves de dentro (%d de %d)" % [nombre, escena.seleccion.size(), naves.size()])
	escena.seleccion.assign([naves[0]])
	arrastrar.call(Rect2(b, Vector2.ZERO).grow(10.0), true)
	_comprobar(naves[0] in escena.seleccion and naves[1] in escena.seleccion, "%s: con Mayús se suman a las que había" % nombre)
	entrada.call(_evento_clic(b, MOUSE_BUTTON_LEFT, false))
	var fin := _evento_clic(b, MOUSE_BUTTON_LEFT, false)
	fin.pressed = false
	entrada.call(fin)
	_comprobar(escena.seleccion == [naves[1]], "%s: un clic elige solo esa nave" % nombre)
	escena.seleccion = naves.duplicate()


func _diseno() -> DisenoNave:
	return load("res://datos/cascos/diseno_vigia_carmesi.tres")


func _estado(nombre: String) -> EstadoGemaDef:
	return load("res://datos/estados_gema/%s.tres" % nombre)


func _evento_clic(pos: Vector2, boton: MouseButton, doble: bool) -> InputEventMouseButton:
	var c := InputEventMouseButton.new()
	c.button_index = boton
	c.pressed = true
	c.double_click = doble
	c.position = pos
	return c


## Pulsa los dos botones en ese orden, arrastra `mover` píxeles y los suelta.
func _dos_botones(entrada: Callable, orden: Array, pos: Vector2, mover: Vector2) -> void:
	var mascaras := {MOUSE_BUTTON_LEFT: MOUSE_BUTTON_MASK_LEFT, MOUSE_BUTTON_RIGHT: MOUSE_BUTTON_MASK_RIGHT}
	var mascara := 0
	for boton in orden:
		mascara |= mascaras[boton]
		var c := _evento_clic(pos, boton, false)
		c.button_mask = mascara
		entrada.call(c)
	var m := InputEventMouseMotion.new()
	m.position = pos + mover
	m.relative = mover
	m.button_mask = mascara
	entrada.call(m)
	for boton in orden:
		mascara &= ~mascaras[boton]
		var c := _evento_clic(pos + mover, boton, false)
		c.pressed = false
		c.button_mask = mascara
		entrada.call(c)


static func _borrar_flota_de_prueba() -> void:
	if FileAccess.file_exists("user://prueba_flota.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://prueba_flota.json"))
	_olvidar_dificultad()


## Como la primera vez que se abre el juego: sin rango elegido.
static func _olvidar_dificultad() -> void:
	if FileAccess.file_exists(AjustesBatalla.ruta):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AjustesBatalla.ruta))
	AjustesBatalla.ruta = AjustesBatalla.ruta


## Un Martillo con esos módulos (anclaje -> archivo) además de los de serie.
func _martillo_con(modulos: Dictionary) -> DisenoNave:
	var d: DisenoNave = (load("res://datos/cascos/forja/diseno_martillo.tres") as DisenoNave).copiar()
	for id in modulos:
		d.asignaciones = d.asignaciones.filter(func(a: AsignacionModulo) -> bool: return a.anclaje_id != id)
		var a := AsignacionModulo.new()
		a.anclaje_id = id
		a.modulo = load("res://datos/modulos/forja/%s.tres" % modulos[id])
		d.asignaciones.append(a)
	return d


func _montar_nave(d: DisenoNave, pos: Vector3, bando: int) -> ArmamentoNave:
	var n := d.casco.modelo.instantiate() as Node3D
	arbol.root.add_child(n)
	n.global_position = pos
	var arm := ArmamentoNave.montar(n, d, bando)
	MotorNave.montar(n, d.casco)
	return arm
