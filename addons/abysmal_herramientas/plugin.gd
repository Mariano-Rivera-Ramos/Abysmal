@tool
extends EditorPlugin

var _importador: ImportadorAbysmal


func _enter_tree() -> void:
	_importador = ImportadorAbysmal.new()
	add_scene_post_import_plugin(_importador)


func _exit_tree() -> void:
	if _importador != null:
		remove_scene_post_import_plugin(_importador)
		_importador = null
