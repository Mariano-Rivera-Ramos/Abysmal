## Banco de pruebas del generador de explosiones: un Martillo de blanco y
## cada receta detonando a su lado, con el tamaño, la distancia y el color a mano.
##
## Teclas:
##   1 golpe directo · 2 contacto · 3 proximidad · 4 mina · 5 secundaria · 6 derribo
##   7 torpedo de la Forja · 8 láser de ráfaga · 9 flak pesado de Hadal (recetas del arma)
##   Espacio / clic izquierdo  detonar      R  repetir cada 3 s
##   + / -   tamaño (escala)                 D  distancia al casco
##   F       distancia de tiro (solo 7, 8 y 9: la caída del arma)
##   C       color del elemento              Ratón: botón derecho gira, rueda acerca
##
## Con "--capturas=<carpeta>" detona cada receta y guarda capturas PNG.
extends Node3D

const RECETAS := [
	preload("res://datos/explosiones/golpe_directo.tres"),
	preload("res://datos/explosiones/contacto.tres"),
	preload("res://datos/explosiones/proximidad.tres"),
	preload("res://datos/explosiones/mina.tres"),
	preload("res://datos/explosiones/secundaria.tres"),
	preload("res://datos/explosiones/derribo.tres"),
]
const ARMAS := [
	[preload("res://datos/armas/forja/tubo_torpedos.tres"), ExplosionDef.Detonacion.CONTACTO],
	[preload("res://datos/armas/forja/torreta_mediana.tres"), ExplosionDef.Detonacion.IMPACTO],
	[preload("res://datos/armas/hadal/flak_doble_pesado.tres"), ExplosionDef.Detonacion.FLAK],
]
const BLANCO := preload("res://datos/cascos/forja/diseno_martillo.tres")
const DISTANCIAS_CASCO := [0.0, 8.0, 25.0, 60.0]
const DISTANCIAS_TIRO := [0.0, 250.0, 475.0, 902.0]
const COLORES := [
	["fuego", Color(1.0, 0.45, 0.2)],
	["hielo", Color(0.45, 0.75, 1.0)],
	["índigo de Hadal", Color(0.2, 0.13, 1.0)],
	["electricidad", Color(1.0, 0.75, 0.25)],
	["gema carmesí", Color(0.95, 0.15, 0.12)],
]

var _i := 1
var _escala := 1.0
var _i_casco := 0
var _i_tiro := 0
var _i_color := 0
var _repetir := false
var _espera := 0.0
var _borde := 10.0
var _blanco: ArmamentoNave
var _superficie := {}
var _yaw := 0.9
var _pitch := -0.3
var _dist_cam := 150.0
@onready var _camara: Camera3D = $Camara
@onready var _texto: Label = $Interfaz/Texto


func _ready() -> void:
	var n: Node3D = BLANCO.casco.modelo.instantiate()
	n.name = "Blanco"
	add_child(n)
	_blanco = ArmamentoNave.montar(n, BLANCO, 1)
	_borde = _medio_ancho(n)
	_camara_orbita()
	var arg := ""
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with("--capturas="):
			arg = a.substr(11)
		elif a == "--sin-effekseer":
			EfectosEffekseer.activo = false
	if arg != "":
		_capturas(arg)


## Medio ancho del casco en X: las cargas estallan contra ese costado.
func _medio_ancho(n: Node3D) -> float:
	var caja := AABB()
	var primero := true
	for v in n.find_children("*", "VisualInstance3D", true, false):
		var b: AABB = (v as VisualInstance3D).global_transform * (v as VisualInstance3D).get_aabb()
		caja = b if primero else caja.merge(b)
		primero = false
	return maxf(caja.end.x, 2.0) if not primero else 10.0


func _receta() -> ExplosionDef:
	if _i < RECETAS.size():
		return RECETAS[_i]
	var a: Array = ARMAS[_i - RECETAS.size()]
	return GeneradorExplosiones.receta_arma(a[0], a[1])


func _escala_total() -> float:
	if _i < RECETAS.size():
		return _escala
	var arma: ArmaDef = ARMAS[_i - RECETAS.size()][0]
	return _escala * GeneradorExplosiones.escala_a_distancia(arma, DISTANCIAS_TIRO[_i_tiro])


func _detonar() -> void:
	# El costado de verdad (la malla del casco), no la caja que lo envuelve.
	if _superficie.is_empty():
		_superficie = _blanco.superficie(Vector3(_borde + 5.0, 0.0, 0.0), Vector3.LEFT)
		if not _superficie.is_empty():
			_borde = _superficie.punto.x
	var normal: Vector3 = _superficie.get("normal", Vector3.RIGHT)
	var origen: Vector3 = _superficie.get("punto", Vector3(_borde, 0.0, 0.0))
	var d: float = DISTANCIAS_CASCO[_i_casco]
	GeneradorExplosiones.detonar(self, origen + normal * d, _receta(), _escala_total(), COLORES[_i_color][1], normal, d)


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_yaw -= evento.relative.x * 0.005
		_pitch = clampf(_pitch - evento.relative.y * 0.005, -1.45, 0.3)
	elif evento is InputEventMouseButton and evento.pressed:
		if evento.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist_cam = maxf(_dist_cam * 0.9, 15.0)
		elif evento.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist_cam = minf(_dist_cam * 1.1, 2000.0)
		elif evento.button_index == MOUSE_BUTTON_LEFT:
			_detonar()
	elif evento is InputEventKey and evento.pressed and not evento.echo:
		var k: int = evento.keycode
		if k >= KEY_1 and k <= KEY_9:
			_i = k - KEY_1
			_detonar()
		match k:
			KEY_SPACE:
				_detonar()
			KEY_R:
				_repetir = not _repetir
				_espera = 0.0
			KEY_PLUS, KEY_KP_ADD, KEY_EQUAL:
				_escala = minf(_escala * 1.25, 8.0)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_escala = maxf(_escala / 1.25, 0.1)
			KEY_D:
				_i_casco = (_i_casco + 1) % DISTANCIAS_CASCO.size()
			KEY_F:
				_i_tiro = (_i_tiro + 1) % DISTANCIAS_TIRO.size()
			KEY_C:
				_i_color = (_i_color + 1) % COLORES.size()
			KEY_E:
				EfectosEffekseer.activo = not EfectosEffekseer.activo


func _process(delta: float) -> void:
	if _repetir:
		_espera -= delta
		if _espera <= 0.0:
			_espera = 3.0
			_detonar()
	_camara_orbita()
	var r := _receta()
	var lineas := [
		"Receta: %s   (radio %.1f m × %.2f = %.1f m)" % [r.nombre, r.radio, _escala_total(), r.radio * _escala_total()],
		"Distancia al casco: %.0f m   Color: %s   Repetir: %s" % [DISTANCIAS_CASCO[_i_casco], COLORES[_i_color][0], "sí" if _repetir else "no"],
	]
	if _i >= RECETAS.size():
		lineas.append("Distancia de tiro: %.0f m (caída del arma)" % DISTANCIAS_TIRO[_i_tiro])
	lineas.append("Effekseer: %s" % ("sí" if EfectosEffekseer.disponible() else ("apagado" if not EfectosEffekseer.activo else "sin plugin")))
	lineas.append("1-6 recetas · 7 torpedo · 8 láser · 9 flak · Espacio detonar · R repetir · +/- tamaño · D casco · F tiro · C color · E Effekseer")
	_texto.text = "\n".join(lineas)


func _camara_orbita() -> void:
	var foco := Vector3(_borde + DISTANCIAS_CASCO[_i_casco] * 0.5, 0.0, 0.0)
	var dir := Vector3(sin(_yaw) * cos(_pitch), -sin(_pitch), cos(_yaw) * cos(_pitch))
	_camara.global_position = foco + dir * _dist_cam
	_camara.look_at(foco, Vector3.UP)


func _esperar(segundos: float) -> void:
	await get_tree().create_timer(segundos).timeout


func _captura(carpeta: String, nombre: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(carpeta.path_join(nombre + ".png"))


## La implosión paso a paso: índigo entrando, negro detrás, lleno, colapso, punto, estallido, nieve y copos.
## Una detonación por foto, porque guardar cada una tarda más que el efecto.
func _capturas_implosion(carpeta: String) -> void:
	var pasos := {"a": 0.1, "b": 0.3, "c": 0.55, "d": 0.72, "e": 0.82, "f": 0.95, "g": 1.25, "h": 2.2}
	for letra: String in pasos:
		_detonar()
		await _esperar(pasos[letra])
		await _captura(carpeta, "09_flak_%s_%.2fs" % [letra, pasos[letra]])
		await _esperar(5.0)
	# Lo que encoge con la distancia de tiro, tragando y reventado.
	for i in [0, 2, 3]:
		_i_tiro = i
		for t: float in [0.2, 1.0]:
			_detonar()
			await _esperar(t)
			await _captura(carpeta, "09_flak_tiro_%03dm_%.1fs" % [DISTANCIAS_TIRO[i], t])
			await _esperar(5.0)
	_i_tiro = 0


## El láser de la Forja (arriba) y el flak de Hadal (abajo) en vuelo, de lado.
func _capturas_proyectiles(carpeta: String) -> void:
	set_process(false)
	var centro := Vector3(0.0, 400.0, 0.0)
	_camara.global_position = centro + Vector3(0.0, 0.0, 70.0)
	_camara.look_at(centro, Vector3.UP)
	var pareja := [
		[preload("res://datos/armas/forja/torreta_doble.tres"), COLORES[0][1], 10.0],
		[preload("res://datos/armas/hadal/flak_doble.tres"), COLORES[2][1], -10.0],
	]
	# La primera salva calienta los sombreadores; la foto es de la segunda.
	for salva in 2:
		for p: Array in pareja:
			var d := DisparoArma.new()
			d.arma = p[0]
			d.color = p[1]
			d.direccion = Vector3.RIGHT
			add_child(d)
			d.global_position = centro + Vector3(-60.0, p[2], 0.0)
		await _esperar(0.22)
		if salva == 1:
			await _captura(carpeta, "13_proyectiles")
		await _esperar(6.0)


## Un Tenebrario tira al Martillo de costado: toda la salva estalla a la vez por delante
## del casco. Una salva por foto, porque guardarla tarda más que el efecto.
func _capturas_salva(carpeta: String) -> void:
	_blanco.escarcha = 0.0
	_camara.global_position = Vector3(90.0, 50.0, 130.0)
	_camara.look_at(Vector3(10.0, 0.0, 0.0), Vector3.UP)
	var diseno: DisenoNave = preload("res://datos/cascos/hadal/diseno_tenebrario.tres")
	var n: Node3D = diseno.casco.modelo.instantiate()
	add_child(n)
	n.global_position = Vector3(400.0, 0.0, 0.0)
	var arca := ArmamentoNave.montar(n, diseno, 0)
	arca.objetivo = _blanco.nave
	arca.fuego_libre = true
	for t: float in [0.2, 0.8]:
		var limite := Time.get_ticks_msec() + 12000
		while not get_children().any(func(h: Node) -> bool: return h is ImplosionHelada) and Time.get_ticks_msec() < limite:
			await get_tree().process_frame
		await _esperar(t)
		await _captura(carpeta, "14_salva_%.1fs" % t)
		await _esperar(2.0)


## Cada receta a su momento más vistoso; luego la mina de lejos.
func _capturas(carpeta: String) -> void:
	DirAccess.make_dir_recursive_absolute(carpeta)
	$Interfaz.visible = false
	# Calentar: la primera vez cada shader se compila y el salto de tiempo
	# se come el principio del efecto. Se detona todo lejos de la cámara.
	for r in RECETAS:
		GeneradorExplosiones.detonar(self, Vector3(0.0, -3000.0, 0.0), r)
	await _esperar(8.0)
	var nombres := ["golpe_directo", "contacto", "proximidad", "mina", "secundaria", "derribo", "torpedo", "laser", "flak"]
	var momentos := [0.25, 0.35, 0.35, 0.9, 1.4, 0.2, 0.35, 0.2, 0.0]
	var distancias := [0, 0, 2, 3, 0, 3, 0, 0, 0]
	for i in nombres.size():
		_i = i
		_i_casco = distancias[i]
		_i_color = 2 if nombres[i] == "flak" else 0
		_dist_cam = clampf(_receta().radio * 7.0, 60.0, 400.0)
		if nombres[i] == "flak":
			_dist_cam = 170.0
		_camara_orbita()
		if nombres[i] == "flak":
			await _capturas_implosion(carpeta)
			continue
		_detonar()
		await _esperar(momentos[i])
		await _captura(carpeta, "%02d_%s" % [i + 1, nombres[i]])
		await _esperar(9.0)
	_i_color = 0
	# Tamaños: la misma mina a 0,5 y a 2.
	_i = 3
	_i_casco = 3
	_dist_cam = 420.0
	for e in [0.5, 2.0]:
		_escala = e
		_camara_orbita()
		_detonar()
		await _esperar(0.6)
		await _captura(carpeta, "09_mina_x%.1f" % e)
		await _esperar(5.0)
	# Fogonazo de un cañón grande disparando hacia la cámara de lado, y un
	# impacto contra la roca (sin metal). Antes, que se vayan las burbujas y
	# el humo de la mina grande.
	await _esperar(12.0)
	_escala = 1.0
	_i_casco = 0
	_dist_cam = 60.0
	_camara_orbita()
	var foco := Vector3(_borde, 0.0, 0.0)
	EfectosArmas.fogonazo(self, foco + Vector3(10.0, 0.0, 0.0), 4.0, Color(1.0, 0.55, 0.25), 40.0, 0.12, 3.0, Vector3(0.0, 0.0, 1.0))
	await _esperar(0.06)
	await _captura(carpeta, "10_fogonazo")
	await _esperar(6.0)
	EfectosArmas.impacto(self, foco + Vector3(10.0, 0.0, 0.0), 3.0, Color(1.0, 0.45, 0.2), 30.0, 0.8, Vector3.UP, true)
	await _esperar(0.2)
	await _captura(carpeta, "11_contra_roca")
	await _esperar(3.0)
	# El Martillo cubierto de escarcha, alumbrado por un fogonazo.
	_blanco.escarcha = 1.0
	_dist_cam = 90.0
	_camara_orbita()
	EfectosArmas.fogonazo(self, foco + Vector3(25.0, 15.0, 0.0), 4.0, Color(0.8, 0.85, 1.0), 90.0, 0.5, 3.0, Vector3(0.0, 0.0, 1.0))
	await _esperar(0.1)
	await _captura(carpeta, "12_escarcha")
	await _capturas_proyectiles(carpeta)
	await _capturas_salva(carpeta)
	get_tree().quit()
