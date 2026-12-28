## Pone en el agua una nave de un diseño: su modelo y sus armas. Si navega, quien la
## crea le monta además un MotorNave.
class_name FabricaNaves
extends RefCounted


## La nave, hija de `padre` y con la proa a `rumbo` (rotation.y). `nombre` vacío deja el del modelo.
static func crear(padre: Node, diseno: DisenoNave, bando: int, pos := Vector3.ZERO, rumbo := 0.0, nombre := "", afinacion: Afinacion = null) -> ArmamentoNave:
	var n: Node3D = diseno.casco.modelo.instantiate()
	if nombre != "":
		n.name = nombre
	padre.add_child(n)
	n.position = pos
	n.rotation.y = rumbo
	return ArmamentoNave.montar(n, diseno, bando, afinacion)
