## La dificultad del jugador, la misma para la escaramuza y los escenarios, y a dónde
## se va después de elegirla. Se elige una vez en seleccion_rango.tscn y queda guardada
## en `ruta`; se cambia con Dificultad, en el título, o en la pantalla de escaramuza.
class_name AjustesBatalla
extends RefCounted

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
		_guardar()
## -1 mientras no se haya elegido.
static var _dificultad := -1
static var _leido := false


## Si el jugador ya eligió rango, en esta partida o en otra anterior.
static func elegida() -> bool:
	if not _leido:
		_leido = true
		var f := ConfigFile.new()
		# Sin archivo, la primera vez, se queda en -1.
		f.load(ruta)
		_dificultad = clampi(f.get_value("batalla", "dificultad", -1), -1, 2)
	return _dificultad >= 0


static func _guardar() -> void:
	var f := ConfigFile.new()
	f.set_value("batalla", "dificultad", _dificultad)
	var error := f.save(ruta)
	if error != OK:
		push_warning("No se pudo guardar la dificultad en %s (%s)" % [ruta, error_string(error)])
