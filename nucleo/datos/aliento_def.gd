## El Aliento de Batis: superarma fija de proa del Crisol. Un chorro de
## lava que corre recto a `proyectil.velocidad` hasta topar con una nave o con la
## roca y estalla allí en el acto. Si no topa con nada, se estrecha y se deshace
## en burbujas al llegar a `alcance_max`. `proyectil.dano` es el daño en el
## centro de la explosión, antes de la caída con la distancia.
@tool
class_name AlientoDef
extends ArmaDef

@export_group("Aliento")
@export_range(0.0, 60.0, 0.5) var segundos_carga: float = 15.0
## Segundos sin energía tras disparar (todo menos el escudo).
@export_range(0.0, 30.0, 0.5) var segundos_apagon: float = 5.0
## Segundos desde el disparo hasta poder volver a cargar.
@export_range(0.0, 600.0, 1.0) var segundos_espera: float = 60.0
## Ancho del rayo, en metros.
@export_range(1.0, 100.0, 0.5) var ancho_haz: float = 20.0
## Radio de la explosión a distancia mínima. Cae con caida_radio_luz.
@export_range(1.0, 500.0, 1.0) var radio_explosion: float = 80.0
## Fracción del daño central que queda en el borde de la explosión.
@export_range(0.0, 1.0, 0.01) var dano_en_borde: float = 0.25


func _init() -> void:
	super()
	montaje = Tipos.Montaje.TUBO_FIJO
	anclaje_compatible = Tipos.TipoAnclaje.ALIENTO


## Daño de la explosión a `distancia_centro` de donde topó el rayo, si topó a
## `distancia_disparo` del Crisol.
func dano_explosion(distancia_disparo: float, distancia_centro: float) -> float:
	var radio := radio_explosion_a(distancia_disparo)
	if distancia_centro > radio:
		return 0.0
	var centro := dano_a_distancia(distancia_disparo)
	return centro * lerpf(1.0, dano_en_borde, distancia_centro / radio)


func radio_explosion_a(distancia_disparo: float) -> float:
	return radio_explosion * _muestra(caida_radio_luz, distancia_disparo)
