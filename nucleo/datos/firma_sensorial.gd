## Cómo se percibe algo: ruido, luz, eco al sonar y silueta.
@tool
class_name FirmaSensorial
extends Resource

## Ruido en reposo, sin contar gemas.
@export_range(0.0, 1000.0, 0.1) var ruido_base: float = 5.0
## Ruido extra según la velocidad (eje X: 0 = quieto, 1 = velocidad máxima).
@export var ruido_por_velocidad: Curve
## Luz en reposo, sin contar gemas.
@export_range(0.0, 1000.0, 0.1) var luz_base: float = 0.0
## Eco propio del cuerpo ante un ping (las gemas suman el suyo).
@export_range(0.0, 100.0, 0.01) var eco_base: float = 1.0
## Etiquetas que se van revelando al identificar el contacto.
@export var huella: PackedStringArray = PackedStringArray()
## Tamaño aproximado de la silueta, en metros.
@export_range(1.0, 1000.0, 0.5) var tamano_silueta: float = 20.0


func ruido_por_movimiento(velocidad_normalizada: float) -> float:
	if ruido_por_velocidad == null:
		return 0.0
	return ruido_por_velocidad.sample(clampf(velocidad_normalizada, 0.0, 1.0))
