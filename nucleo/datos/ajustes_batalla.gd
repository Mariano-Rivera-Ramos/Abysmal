## Lo elegido para Atacar y Defender: qué batalla y con qué dificultad. Lo escriben
## el título y seleccion_rango.tscn, y lo lee la batalla. Dura mientras el juego
## está abierto.
class_name AjustesBatalla
extends RefCounted

static var escena := "res://escenas/prueba_ui_batalla.tscn"
## Índice de PERFILES: 0 Armchair, 1 Staff, 2 Línea.
static var dificultad := 2
