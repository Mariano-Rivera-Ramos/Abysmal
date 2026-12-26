## La Apagavelas: superarma fija de proa del Tenebrario. Un pulso en forma de
## anillo que se ensancha al avanzar y deja sin energía a las naves que atraviesa,
## sin dañarlas. Solo lo para la roca. Como todo ataque pierde fuerza de lejos:
## el apagón dura menos (`caida_dano`).
@tool
class_name ApagavelasDef
extends AlientoDef

@export_group("Apagavelas")
## Segundos sin energía de una nave alcanzada junto a la boca.
@export_range(0.0, 30.0, 0.5, "suffix:s") var segundos_apagado: float = 5.0
## Radio del anillo al salir y al llegar a `alcance_max`.
@export_range(1.0, 500.0, 1.0, "suffix:m") var radio_inicial: float = 20.0
@export_range(1.0, 500.0, 1.0, "suffix:m") var radio_final: float = 120.0


func _init() -> void:
	super()
	nombre_corto = "Apagavelas"
	# No vacía su propio núcleo: bebe la energía de los demás.
	segundos_apagon = 0.0
	dano_en_borde = 0.0


func radio_a(distancia: float) -> float:
	return lerpf(radio_inicial, radio_final, distancia_normalizada(distancia))


func segundos_apagado_a(distancia: float) -> float:
	return segundos_apagado * _muestra(caida_dano, distancia)
