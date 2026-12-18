## Aplica la convención de nombres de Blender a una escena de modelo.
## Lo usa el importador del editor y se puede llamar también en pruebas.
class_name ProcesadorModelo
extends RefCounted

const MATERIAL_GEMA_RUTA := "res://nucleo/gemas/gema_material.tres"

const GRUPOS_POR_PREFIJO := {
	"mov_": &"moviles",
	"dmg_": &"variantes_dano",
	"lod1_": &"lod1",
	"col_": &"colision",
	"brasa_": &"brasas",
	"luz_": &"luces",
	"tobera_": &"toberas",
}


static func procesar(raiz: Node) -> Dictionary:
	var informe := {"anclajes": 0, "gemas": 0, "otros": 0, "avisos": PackedStringArray()}
	var material: Material = load(MATERIAL_GEMA_RUTA)
	for nodo in CascoDef._todos_los_nodos(raiz):
		var nombre := String(nodo.name).to_lower()
		if nombre.begins_with("anc_"):
			var partes := nombre.split("_")
			var clave := partes[1] if partes.size() > 1 else ""
			if Tipos.PREFIJOS_ANCLAJE.has(clave):
				nodo.set_meta(Tipos.META_ANCLAJE, Tipos.PREFIJOS_ANCLAJE[clave])
				nodo.add_to_group(&"anclajes", true)
				informe.anclajes += 1
			else:
				informe.avisos.append("Anclaje con tipo desconocido: %s" % nodo.name)
		elif nombre.begins_with("gema_"):
			if nodo is MeshInstance3D:
				nodo.set_meta(Tipos.META_GEMA, true)
				nodo.material_override = material
				nodo.add_to_group(&"gemas", true)
				informe.gemas += 1
			else:
				informe.avisos.append("'%s' empieza con gema_ pero no es una malla." % nodo.name)
		else:
			for prefijo in GRUPOS_POR_PREFIJO:
				if nombre.begins_with(prefijo):
					nodo.add_to_group(GRUPOS_POR_PREFIJO[prefijo], true)
					informe.otros += 1
	for aviso in informe.avisos:
		push_warning("[Abysmal] " + aviso)
	return informe
