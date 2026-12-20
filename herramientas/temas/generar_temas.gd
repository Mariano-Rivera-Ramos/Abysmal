## Genera los temas de ThemeGen sin abrir el editor:
##   godot --headless --script res://herramientas/temas/generar_temas.gd
## ProgrammaticTheme hereda de EditorScript, que solo existe dentro del editor;
## aquí se compila una copia que hereda de RefCounted y se ejecuta igual.
extends SceneTree

const TEMAS := ["res://herramientas/temas/tema_astillero.gd"]
const BASE := "res://addons/theme_gen/programmatic_theme.gd"
const BASE_COPIA := "user://programmatic_theme_consola.gd"


func _init() -> void:
	var fuente := FileAccess.get_file_as_string(BASE)
	fuente = fuente.replace("extends EditorScript", "extends RefCounted").replace("class_name ProgrammaticTheme", "")
	var f := FileAccess.open(BASE_COPIA, FileAccess.WRITE)
	f.store_string(fuente)
	f.close()
	for ruta in TEMAS:
		var guion := GDScript.new()
		guion.source_code = FileAccess.get_file_as_string(ruta).replace("extends ProgrammaticTheme", "extends \"%s\"" % BASE_COPIA)
		if guion.reload() != OK:
			push_error("No se pudo compilar " + ruta)
			continue
		guion.new()._run()
	quit()
