## Un componente montable en un anclaje. Cada módulo lleva su propia gema.
@tool
class_name ModuloDef
extends Resource

@export var nombre: String = "Módulo"
@export var tipo: Tipos.TipoModulo = Tipos.TipoModulo.MOTOR
@export var anclaje_compatible: Tipos.TipoAnclaje = Tipos.TipoAnclaje.MOTOR
@export_range(1, 5) var tamano: int = 1
## Grado mínimo de gema que necesita para funcionar.
@export var grado_gema_minimo: Tipos.GradoGema = Tipos.GradoGema.ESQUIRLA
## Ruido propio del mecanismo, aparte de su gema.
@export_range(0.0, 1000.0, 0.1) var ruido_mecanico: float = 0.0
## Luz propia del mecanismo, aparte de su gema.
@export_range(0.0, 1000.0, 0.1) var luz_mecanica: float = 0.0
## Cuánto amortigua la vibración y el eco de su gema (0 = nada, 1 = todo).
@export_range(0.0, 1.0, 0.01) var amortiguacion: float = 0.0
@export var modelo: PackedScene
@export_multiline var lore: String = ""


func acepta_gema(gema: GemaDef) -> bool:
	return gema != null and gema.grado >= grado_gema_minimo


func acepta_anclaje(anclaje: Anclaje) -> bool:
	return anclaje != null and anclaje.tipo == anclaje_compatible and tamano <= anclaje.tamano_maximo
