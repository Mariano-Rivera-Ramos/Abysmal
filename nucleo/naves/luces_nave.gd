## Controla el brillo de las piezas emisivas de una nave que no son gemas:
##   grupo "luces"   (luz_)    ojos de buey y luces de casco
##   grupo "brasas"  (brasa_)  juntas que brillan como brasas (calor)
##   grupo "toberas" (tobera_) brillo de los motores (empuje)
## Cada pieza recibe su propia copia del material la primera vez, así dos
## naves con el mismo modelo pueden brillar distinto.
class_name LucesNave
extends RefCounted

const GRUPO_LUCES := &"luces"
const GRUPO_BRASAS := &"brasas"
const GRUPO_TOBERAS := &"toberas"
const _META_BASE := &"abysmal_emision_base"


## Pone el brillo de un grupo a `factor` veces su valor original (0 = apagado).
static func fijar(raiz: Node, grupo: StringName, factor: float) -> int:
	var n := 0
	for nodo in buscar(raiz, grupo):
		for mat in _materiales_propios(nodo):
			mat.emission_energy_multiplier = float(mat.get_meta(_META_BASE)) * maxf(factor, 0.0)
		n += 1
	return n


## Todas las mallas del grupo bajo `raiz`.
static func buscar(raiz: Node, grupo: StringName) -> Array[MeshInstance3D]:
	var resultado: Array[MeshInstance3D] = []
	if raiz is MeshInstance3D and raiz.is_in_group(grupo):
		resultado.append(raiz)
	for hijo in raiz.get_children():
		resultado.append_array(buscar(hijo, grupo))
	return resultado


static func _materiales_propios(malla: MeshInstance3D) -> Array[StandardMaterial3D]:
	var lista: Array[StandardMaterial3D] = []
	if malla.mesh == null:
		return lista
	for i in malla.mesh.get_surface_count():
		var mat := malla.get_surface_override_material(i)
		if mat == null or not mat.has_meta(_META_BASE):
			var original := malla.mesh.surface_get_material(i)
			if not original is StandardMaterial3D:
				continue
			mat = original.duplicate()
			mat.set_meta(_META_BASE, (original as StandardMaterial3D).emission_energy_multiplier)
			malla.set_surface_override_material(i, mat)
		lista.append(mat)
	return lista
