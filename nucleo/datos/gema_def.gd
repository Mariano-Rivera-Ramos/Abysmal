## Un tipo de gema: cuánta energía da y cuánto ruido y luz cuesta.
@tool
class_name GemaDef
extends Resource

@export var nombre: String = "Gema"
@export var grado: Tipos.GradoGema = Tipos.GradoGema.GEMA
## Energía que entrega funcionando a ritmo normal.
@export_range(0.0, 1000.0, 0.1) var potencia_base: float = 10.0
## Ruido que produce por cada unidad de potencia.
@export_range(0.0, 10.0, 0.01) var ruido_por_potencia: float = 1.0
## Luz que produce por cada unidad de potencia.
@export_range(0.0, 10.0, 0.01) var luz_por_potencia: float = 1.0
## Potencia relativa a partir de la cual se considera sobrecarga.
@export_range(1.0, 5.0, 0.05) var umbral_sobrecarga: float = 1.5
## Probabilidad por segundo de fracturarse mientras está sobrecargada.
@export_range(0.0, 1.0, 0.001) var riesgo_fractura: float = 0.01
## Color en bruto, antes de afinarla.
@export var color_natural: Color = Color(0.55, 0.25, 0.9)
## Intensidad del eco con que responde a un ping de sonar.
@export_range(0.0, 10.0, 0.01) var eco_resonancia: float = 1.0
@export_multiline var lore: String = ""
