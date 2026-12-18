## Lo que sale de un arma.
@tool
class_name ProyectilDef
extends Resource

@export var nombre: String = "Proyectil"
@export_range(0.1, 500.0, 0.1) var velocidad: float = 40.0
@export var guiado: Tipos.Guiado = Tipos.Guiado.NINGUNO
## Los torpedos no iluminan su trayectoria; los proyectiles de cañón sí.
@export var estela_luminosa: bool = true
@export_range(0.0, 1000.0, 0.1) var ruido_en_vuelo: float = 5.0
@export_range(0.0, 10000.0, 1.0) var dano: float = 50.0
## Radio iluminado por el impacto a distancia mínima, en metros.
@export_range(0.0, 500.0, 0.5) var radio_luz_impacto: float = 30.0
## Segundos que dura la luz del impacto a distancia mínima.
@export_range(0.0, 30.0, 0.05) var duracion_luz_impacto: float = 1.5
## Una bengala ilumina sin hacer daño.
@export var es_bengala: bool = false
