## Lo que el jugador deja guardado: el volumen y la dificultad, la misma para la escaramuza y los escenarios, y a dónde
## se va después de elegirla. Se elige una vez en seleccion_rango.tscn y queda guardada
## en `ruta`; se cambia con Dificultad, en el título, o en la pantalla de escaramuza.
class_name AjustesBatalla
extends RefCounted

## Las tres dificultades, de la más fácil a la más difícil.
const PERFILES: Array[PerfilDificultad] = [
	preload("res://datos/dificultad/couch_general.tres"),
	preload("res://datos/dificultad/comandante.tres"),
	preload("res://datos/dificultad/abisal.tres"),
]
## La que se usa si aún no se ha elegido ninguna: Línea.
const POR_DEFECTO := 2

## La pantalla que se abre al elegir rango.
static var escena := "res://escenas/titulo.tscn"
## Dónde se guarda. Las pruebas usan otra, para no tocar la del jugador.
static var ruta := "user://ajustes.cfg":
	set(v):
		ruta = v
		_leido = false
## Índice de PERFILES: 0 Armchair, 1 Staff, 2 Línea. Al cambiarla se guarda.
static var dificultad: int:
	get:
		return _dificultad if elegida() else POR_DEFECTO
	set(v):
		if elegida() and v == _dificultad:
			return
		_dificultad = v
		guardar()
## Volumen general, de 0 (mudo) a 1. Al cambiarlo se oye ya; se guarda con `guardar`.
static var volumen: float:
	get:
		_leer()
		return _volumen
	set(v):
		_leer()
		_volumen = clampf(v, 0.0, 1.0)
		aplicar_volumen()
static var _volumen := 1.0
## -1 mientras no se haya elegido.
static var _dificultad := -1
static var _leido := false


## Si el jugador ya eligió rango, en esta partida o en otra anterior.
static func elegida() -> bool:
	_leer()
	return _dificultad >= 0


## Pone el volumen guardado en la salida de sonido.
static func aplicar_volumen() -> void:
	# Al cuadrado: la mitad del control suena a la mitad, no casi igual.
	AudioServer.set_bus_volume_linear(0, volumen * volumen)
	AudioServer.set_bus_mute(0, volumen <= 0.0)


static func _leer() -> void:
	if _leido:
		return
	_leido = true
	var f := ConfigFile.new()
	# Sin archivo, la primera vez, quedan los valores de serie.
	f.load(ruta)
	_dificultad = clampi(f.get_value("batalla", "dificultad", -1), -1, 2)
	_volumen = clampf(f.get_value("sonido", "volumen", 1.0), 0.0, 1.0)
	aplicar_volumen()


## Escribe en `ruta` la dificultad y el volumen.
static func guardar() -> void:
	_leer()
	var f := ConfigFile.new()
	f.set_value("batalla", "dificultad", _dificultad)
	f.set_value("sonido", "volumen", _volumen)
	var error := f.save(ruta)
	if error != OK:
		push_warning("No se pudieron guardar los ajustes en %s (%s)" % [ruta, error_string(error)])
