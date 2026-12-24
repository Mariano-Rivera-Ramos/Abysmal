## Una ficha del glosario: una formación que se dibuja en un botón junto a la
## práctica, se explica al pulsarla y se practica con naves de verdad. FichaCamara cambia el
## dibujo por el de un control de la cámara.
@tool
class_name FichaGlosario
extends Resource

@export var titulo: String = ""
@export_multiline var texto: String = ""
@export var formacion: FormacionFlota.Tipo = FormacionFlota.Tipo.ESCOLTA
## Naves del dibujo y de la práctica, de la más grande a la más chica (puesto 1, 2, 3…).
@export var naves: Array[DisenoNave] = []
## Metros entre naves en la práctica.
@export_range(30.0, 200.0) var separacion: float = 60.0


## Dónde va cada nave, con separación 1 (FormacionFlota.puestos).
func puestos() -> Array[Vector3]:
	return FormacionFlota.puestos(formacion, naves.size(), 1.0)
