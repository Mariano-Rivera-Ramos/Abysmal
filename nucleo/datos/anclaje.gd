## Un punto de montaje en un casco o cuerpo. Se crea al importar el modelo.
@tool
class_name Anclaje
extends Resource

## Nombre del nodo en el modelo, por ejemplo "anc_torreta_01".
@export var id: String = ""
@export var tipo: Tipos.TipoAnclaje = Tipos.TipoAnclaje.TORRETA
@export var posicion: Vector3 = Vector3.ZERO
@export var rotacion: Vector3 = Vector3.ZERO
## Arco de giro o de fuego en grados (360 = giro completo).
@export_range(0.0, 360.0, 1.0) var arco_grados: float = 180.0
## Tamaño máximo de módulo que acepta (1 = pequeño).
@export_range(1, 5) var tamano_maximo: int = 1
## Zona de impacto donde está montado ("proa", "babor"...). Vacía si el
## modelo no tiene zonas. Se calcula al leer el modelo.
@export var zona: String = ""
