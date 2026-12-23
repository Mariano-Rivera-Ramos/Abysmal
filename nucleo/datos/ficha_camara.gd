## Ficha del glosario sobre un control de la cámara. Se dibuja el control
## (DibujoCamara) y se practica con las naves de la ficha repartidas por el agua.
@tool
class_name FichaCamara
extends FichaGlosario

enum Gesto { TECLAS, ARRASTRE, RUEDA, GIRO, IR_A_LA_NAVE }

@export var gesto: Gesto = Gesto.TECLAS
