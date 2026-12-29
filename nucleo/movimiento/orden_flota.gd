## Una orden de movimiento en la cola de un grupo (GrupoFlota.cola), con su camino ya
## calculado para dibujarlo.
class_name OrdenFlota
extends RefCounted

var destino := Vector3.ZERO
var rumbo := 0.0
## GrupoFlota.SIGILO o TODA; NAN, la que lleve el grupo.
var marcha := NAN
## Ruta del centro de la formación, y si va de proa o de popa en cada tramo.
var ruta := PackedVector3Array()
var sentidos := PackedFloat32Array()
## Puesto de llegada y camino de cada nave, en el orden de GrupoFlota.motores.
var puestos: Array[Vector3] = []
var planes: Array[PackedVector3Array] = []


func _init(destino_: Vector3, rumbo_: float, marcha_: float) -> void:
	destino = destino_
	rumbo = rumbo_
	marcha = marcha_
