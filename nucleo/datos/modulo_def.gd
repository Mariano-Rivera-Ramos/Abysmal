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
@export_group("Astillero")
## Nivel de la familia del módulo (I, II o III). El II pide el I investigado.
@export_range(1, 3) var nivel: int = 1
## Tonelaje más pequeño que lo puede montar.
@export var tonelaje_minimo: Tipos.Tonelaje = Tipos.Tonelaje.LIGERA
## Nodo del árbol de investigación que lo desbloquea (vacío = de serie).
@export var investigacion: String = ""
## Energía que consume cada montura, en unidades de potencia del núcleo.
@export_range(0.0, 10000.0, 0.5) var energia: float = 0.0
## Si está activo, `energia` es un % de la potencia del núcleo (motores: un
## casco más grande necesita un motor más grande).
@export var energia_relativa: bool = false
## Qué hace, en una línea, para la ficha del astillero.
@export_multiline var efecto: String = ""
@export_group("")
@export_multiline var lore: String = ""


## Energía que consume una montura en un núcleo de esta potencia.
func energia_en(potencia_nucleo: float) -> float:
	return potencia_nucleo * energia / 100.0 if energia_relativa else energia


## Hueco donde se monta, según su tipo de anclaje.
func hueco() -> int:
	return Tipos.hueco_de_anclaje(anclaje_compatible)


## Por qué no se puede montar en un casco con esta tecnología ("" = sí se puede).
func motivo_bloqueo(tonelaje: Tipos.Tonelaje, nivel_tecnologia: int) -> String:
	if tonelaje < tonelaje_minimo:
		return "Tonelaje mínimo: %s" % Tipos.NOMBRES_TONELAJE[tonelaje_minimo].to_lower()
	if nivel > nivel_tecnologia:
		return "Requiere %s" % (investigacion if investigacion != "" else "nivel %d" % nivel)
	return ""


func acepta_gema(gema: GemaDef) -> bool:
	return gema != null and gema.grado >= grado_gema_minimo


func acepta_anclaje(anclaje: Anclaje) -> bool:
	return anclaje != null and anclaje.tipo == anclaje_compatible and tamano <= anclaje.tamano_maximo
