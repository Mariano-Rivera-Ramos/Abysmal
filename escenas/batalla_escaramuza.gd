## Escaramuza: una batalla rápida contra la IA en un mapa generado, igual para los
## dos bandos (nucleo/ambiente/mapa_escaramuza.gd). El mapa, las flotas y la
## dificultad salen de AjustesEscaramuza, que se elige en escaramuza.tscn.
##
## Tú sales al oeste y el enemigo al este, cada uno con el Arca de su facción y sus escoltas.
## Lo demás es como en batalla_defensa.gd: la IA estándar sabe de dónde sales y
## va a por ti, pero solo persigue lo que oye o ve. Se gana al hundir el Arca
## enemiga y se pierde al quedarse sin naves.
##
## Las teclas que en las escenas de prueba cambian o destapan la batalla (quitar
## la niebla, parar a la IA, reponer naves...) aquí no hacen nada.
##
## Capturas: godot --path . res://escenas/batalla_escaramuza.tscn -- --capturas=<carpeta>
## Con --propia=hadal y --enemiga=hadal se eligen las facciones de las capturas.
extends "res://escenas/batalla_defensa.gd"

const CARMESI := preload("res://datos/afinaciones/carmesi_fuego.tres")
const TECLAS_DE_PRUEBA: Array[Key] = [KEY_J, KEY_L, KEY_N, KEY_R, KEY_T, KEY_V, KEY_X, KEY_Z]

var mapa: MapaEscaramuza
## Los torpedos o el Aliento han mordido la roca: ya no es igual para los dos.
var _roca_mordida := false
var _faccion := FlotaJugador.faccion


func _init() -> void:
	pantalla_previa = "res://escenas/escaramuza.tscn"
	texto_previa = "Cambiar mapa o flotas"
	if _argumento("--propia") != "":
		_faccion = _argumento("--propia")
	if _argumento("--enemiga") != "":
		AjustesEscaramuza.faccion_enemiga = _argumento("--enemiga")


## El mapa generado ocupa el sitio del de prueba antes de que este se prepare.
func _enter_tree() -> void:
	if mapa:
		return
	var viejo := $MapaPrueba
	remove_child(viejo)
	viejo.free()
	mapa = AjustesEscaramuza.crear_mapa()
	mapa.name = "MapaPrueba"
	add_child(mapa)
	move_child(mapa, 0)


func _ready() -> void:
	super()
	mapa.relieve.relieve_mordido.connect(func(_zona): _roca_mordida = true)
	if not _automatico and _nivel != AjustesEscaramuza.dificultad:
		reiniciar_con_dificultad(AjustesEscaramuza.dificultad)


func reiniciar_con_dificultad(i: int) -> void:
	AjustesEscaramuza.dificultad = i
	if _roca_mordida:
		mapa.relieve.regenerar()
		# La niebla relee las alturas de todo el mapa.
		mapa.relieve.relieve_mordido.emit(Rect2(-mapa.relieve.tamano * 0.5, mapa.relieve.tamano))
		_roca_mordida = false
	super(i)


func _avisar_ataque() -> void:
	_avisar("La flota enemiga sale del este. Hunde su Arca: %s." % _diseno_arca().casco.nombre, 8.0)


func _texto_victoria() -> String:
	return "%s enemigo destruido" % _diseno_arca().casco.nombre


# --- Flotas y salidas -----------------------------------------------------------------

func salida() -> Vector3:
	return mapa.salida_propia


func pos_arca() -> Vector3:
	return mapa.salida_enemiga


## Las tuyas, con los módulos de su clase en el astillero; las del enemigo salen de
## fábrica. Las capturas, siempre de fábrica.
func _disenos_flota(_n: int) -> Array[DisenoNave]:
	var lista: Array[DisenoNave] = [AjustesEscaramuza.arca(_faccion)]
	lista.append_array(AjustesEscaramuza.escoltas(_faccion, AjustesEscaramuza.propias))
	return FlotaJugador.equipar(lista, _argumento("--capturas") != "")


func _disenos_armada() -> Array[DisenoNave]:
	return AjustesEscaramuza.escoltas(AjustesEscaramuza.faccion_enemiga, AjustesEscaramuza.enemigas)


func _diseno_arca() -> DisenoNave:
	return AjustesEscaramuza.arca(AjustesEscaramuza.faccion_enemiga)


## Cada facción con su color. Si las dos son la misma, el enemigo lleva el del
## elemento contrario, para distinguir las flotas.
func _afinacion_enemiga() -> Afinacion:
	var suya := _diseno_arca().afinacion
	if AjustesEscaramuza.faccion_enemiga != _faccion:
		return suya
	return ZAFIRO if suya == CARMESI else CARMESI


func _ronda_ataque() -> Array[Vector3]:
	var s := salida()
	return [s, s + Vector3(0, 0, 350), s + Vector3(0, 0, -350), s + Vector3(400, 0, 0)]


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.keycode in TECLAS_DE_PRUEBA:
		return
	super(e)


# --- Capturas ------------------------------------------------------------------------

## El mapa entero sin niebla, las dos salidas y la batalla acelerada: tu flota va
## al centro y pelea sola.
func _capturar(carpeta: String) -> void:
	_automatico = true
	DirAccess.make_dir_recursive_absolute(carpeta)
	get_window().size = Vector2i(1920, 1080)
	await _esperar(0.5)
	reiniciar_con_dificultad(1)
	print("Mapa %d: %d rutas, relieve en %d ms, avisos %s" % [AjustesEscaramuza.semilla, mapa.rutas, mapa.relieve.ultima_duracion_ms, mapa.relieve.avisos])
	hud.visible = false
	vision.activa = false
	_luz.visible = true
	_vista(Vector3.ZERO, mapa.relieve.tamano.y * 1.25, -88.0)
	await _esperar(1.5)
	await _foto(carpeta, "01_mapa_entero")
	_vista(_centro_flota(), 1500.0, -60.0)
	await _esperar(1.0)
	await _foto(carpeta, "02_tu_salida")
	_vista(ias[0].centro(), 1500.0, -60.0)
	await _esperar(1.0)
	await _foto(carpeta, "03_salida_enemiga")
	_luz.visible = false
	vision.activa = true
	hud.visible = true
	_vista(_centro_flota(), 1500.0, -60.0)
	await _esperar(1.0)
	await _foto(carpeta, "04_al_empezar")
	ordenar(salida() + Vector3(500, 0, 0), NAN, false, GrupoFlota.TODA)
	# Que disparen solas y que la batalla pueda terminar.
	_automatico = false
	Engine.time_scale = 4.0
	var t := await _hasta(func(): return ias[0].estado == IaFlota.Estado.ATACA or terminada, 420.0)
	Engine.time_scale = 1.0
	print("La flota enemiga %s a los %.0f s" % ["ataca" if ias[0].estado == IaFlota.Estado.ATACA else "NO ha atacado", t])
	for i in 2:
		await _esperar(15.0)
		if not terminada:
			_vista(_centro_flota().lerp(ias[0].centro(), 0.5), 1500.0, -60.0)
			await _esperar(0.3)
		await _foto(carpeta, "%02d_batalla" % (5 + i))
		print("%d naves tuyas · %d enemigas · FPS %d" % [motores.size(), enemigos().size(), Engine.get_frames_per_second()])
	Engine.time_scale = 4.0
	await _hasta(func(): return terminada, 420.0)
	Engine.time_scale = 1.0
	print("Resultado: ", "sin terminar" if not terminada else ("victoria" if _objetivo_cumplido() else "derrota"))
	await _esperar(1.0)
	await _foto(carpeta, "07_final")
	get_tree().quit()
