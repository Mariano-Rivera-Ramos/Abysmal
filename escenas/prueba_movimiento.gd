## Prueba de movimiento y formaciones de la flota de la Forja en el mapa de
## prueba. Sin enemigos ni niebla: solo para ver cómo se siente mover la flota.
## Las teclas, en base/mando_flota.gd.
##
## Capturas: godot --path . res://escenas/prueba_movimiento.tscn -- --capturas=<carpeta>
## Añade --solo-arcos para sacar solo los arcos de tiro: cada nave y todas.
extends "res://escenas/base/mando_flota.gd"


func _guion_capturas() -> String:
	return "res://escenas/capturas/movimiento.gd"
