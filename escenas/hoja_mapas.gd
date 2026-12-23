## Hoja de muestra del generador de mapas de escaramuza: una página por tipo de
## mapa y simetría, con varios números y tamaños en cada una. Sirve para ver de un
## vistazo si los mapas son variados y justos después de tocar mapa_escaramuza.gd.
## Flechas izquierda y derecha: cambiar de página.
##
## Capturas: godot --path . res://escenas/hoja_mapas.tscn -- --capturas=<carpeta>
## Imprime de cada mapa las rutas, lo navegable, los repartos probados y el tiempo.
extends Control

const SIMETRIAS := {MapaAbismo.Simetria.GIRO: "media_vuelta", MapaAbismo.Simetria.ESPEJO: "espejo"}
## Número y tamaño de cada mapa de la página.
const MUESTRAS := [[1, "Pequeño"], [2, "Pequeño"], [3, "Mediano"], [4, "Mediano"], [5, "Mediano"], [6, "Mediano"], [7, "Grande"], [8, "Grande"]]
const COLUMNAS := 4
const LADO := 440
const MARGEN := 10
const C_PROPIO := Color(0.25, 0.82, 0.88)
const C_ENEMIGO := Color(1.0, 0.54, 0.16)
const C_VIVA := Color(0.45, 1.0, 0.35)
const C_MUERTA := Color(0.6, 0.62, 0.65)

var _pagina := 0
var _dibujo := TextureRect.new()


func _ready() -> void:
	_dibujo.set_anchors_preset(PRESET_FULL_RECT)
	_dibujo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dibujo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_dibujo)
	var carpeta: String = preload("res://escenas/escena_mapa.gd")._argumento("--capturas")
	if carpeta == "":
		_mostrar(0)
		return
	DirAccess.make_dir_recursive_absolute(carpeta)
	for i in _paginas():
		pagina(i).save_png(carpeta.path_join("%02d_%s.png" % [i + 1, _titulo(i)]))
	get_tree().quit()


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"ui_right"):
		_mostrar(_pagina + 1)
	elif e.is_action_pressed(&"ui_left"):
		_mostrar(_pagina - 1)


func _paginas() -> int:
	return SIMETRIAS.size() * MapaEscaramuza.Centro.size()


func _simetria(i: int) -> MapaAbismo.Simetria:
	return SIMETRIAS.keys()[i % SIMETRIAS.size()]


func _titulo(i: int) -> String:
	return "%s_%s" % [MapaEscaramuza.NOMBRES[i / SIMETRIAS.size()].to_snake_case(), SIMETRIAS[_simetria(i)]]


func _mostrar(i: int) -> void:
	_pagina = posmod(i, _paginas())
	get_window().title = _titulo(_pagina)
	_dibujo.texture = ImageTexture.create_from_image(pagina(_pagina))


func pagina(i: int) -> Image:
	var celda := LADO + MARGEN
	var hoja := Image.create_empty(COLUMNAS * celda + MARGEN, ceili(float(MUESTRAS.size()) / COLUMNAS) * celda + MARGEN, false, Image.FORMAT_RGBA8)
	hoja.fill(Color(0.3, 0.21, 0.12))
	print(_titulo(i))
	for k in MUESTRAS.size():
		var t0 := Time.get_ticks_msec()
		var m := MapaEscaramuza.crear(MUESTRAS[k][0], _simetria(i), MapaEscaramuza.TAMANOS[MUESTRAS[k][1]], i / SIMETRIAS.size())
		print("  n.º %d %s: %d rutas, %d %% navegable, reparto %d%s, %d ms" % [MUESTRAS[k][0], MUESTRAS[k][1], m.rutas,
				roundi(m.boceto.fraccion_navegable() * 100), m.intentos, "" if m.valido else " NO VALE", Time.get_ticks_msec() - t0])
		hoja.blit_rect(_plano(m), Rect2i(0, 0, LADO, LADO), Vector2i(k % COLUMNAS, k / COLUMNAS) * celda + Vector2i(MARGEN, MARGEN))
		m.free()
	return hoja


func _plano(m: MapaEscaramuza) -> Image:
	var img := m.imagen()
	img.resize(LADO, LADO, Image.INTERPOLATE_BILINEAR)
	for f: Vector3 in m.fumarolas:
		_marca(img, m, f, 6, C_VIVA)
	for f: Vector3 in m.fumarolas_muertas:
		_marca(img, m, f, 6, C_MUERTA)
	_marca(img, m, m.salida_propia, 11, C_PROPIO)
	_marca(img, m, m.salida_enemiga, 11, C_ENEMIGO)
	return img


func _marca(img: Image, m: MapaEscaramuza, p: Vector3, radio: int, color: Color) -> void:
	var c := Vector2i(((Vector2(p.x, p.z) / m.relieve.tamano + Vector2(0.5, 0.5)) * LADO).round())
	for y in range(-radio, radio + 1):
		for x in range(-radio, radio + 1):
			var q := c + Vector2i(x, y)
			if x * x + y * y <= radio * radio and Rect2i(0, 0, LADO, LADO).has_point(q):
				img.set_pixelv(q, color)
