## Un módulo que dispara. Su efecto cae con la distancia; su fogonazo no.
@tool
class_name ArmaDef
extends ModuloDef

@export_group("Arma")
@export var montaje: Tipos.Montaje = Tipos.Montaje.TORRETA_GIRATORIA
@export_range(0.0, 360.0, 1.0) var arco_grados: float = 180.0
@export_range(1.0, 10000.0, 1.0) var alcance_max: float = 800.0
## Disparos por minuto.
@export_range(0.1, 600.0, 0.1) var cadencia: float = 6.0
@export var proyectil: ProyectilDef
@export_range(0.0, 1000.0, 0.1) var ruido_disparo: float = 40.0
## Luz del fogonazo en el lugar de disparo. Siempre igual de grande.
@export_range(0.0, 1000.0, 0.1) var luz_fogonazo: float = 30.0
@export_group("Caída con la distancia")
## Eje X: 0 = al lado, 1 = alcance máximo. Eje Y: multiplicador.
@export var caida_dano: Curve
@export var caida_radio_luz: Curve
@export var caida_duracion_luz: Curve


func _init() -> void:
	tipo = Tipos.TipoModulo.ARMA
	anclaje_compatible = Tipos.TipoAnclaje.TORRETA


func distancia_normalizada(distancia: float) -> float:
	return clampf(distancia / alcance_max, 0.0, 1.0)


func dano_a_distancia(distancia: float) -> float:
	if proyectil == null or distancia > alcance_max:
		return 0.0
	return proyectil.dano * _muestra(caida_dano, distancia)


func radio_luz_a_distancia(distancia: float) -> float:
	if proyectil == null:
		return 0.0
	return proyectil.radio_luz_impacto * _muestra(caida_radio_luz, distancia)


func duracion_luz_a_distancia(distancia: float) -> float:
	if proyectil == null:
		return 0.0
	return proyectil.duracion_luz_impacto * _muestra(caida_duracion_luz, distancia)


func _muestra(curva: Curve, distancia: float) -> float:
	if curva == null:
		return 1.0
	return curva.sample(distancia_normalizada(distancia))
