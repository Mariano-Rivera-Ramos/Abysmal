## Cómo cambia una gema en cada estado (apagada, funcionando, sobrecargada, dañada).
@tool
class_name EstadoGemaDef
extends Resource

@export var estado: Tipos.EstadoGema = Tipos.EstadoGema.FUNCIONANDO
@export_group("Juego")
@export_range(0.0, 5.0, 0.01) var mult_potencia: float = 1.0
@export_range(0.0, 10.0, 0.01) var mult_ruido: float = 1.0
@export_range(0.0, 10.0, 0.01) var mult_luz: float = 1.0
@export_group("Shader")
## Intensidad de la emisión del material de gema.
@export_range(0.0, 20.0, 0.01) var intensidad_emision: float = 2.0
## Pulsos por segundo.
@export_range(0.0, 20.0, 0.01) var velocidad_pulso: float = 0.5
## 0 = pulso suave, 1 = parpadeo irregular.
@export_range(0.0, 1.0, 0.01) var parpadeo: float = 0.0
## 0 = cristal sano, 1 = muy fracturado.
@export_range(0.0, 1.0, 0.01) var grietas: float = 0.0
