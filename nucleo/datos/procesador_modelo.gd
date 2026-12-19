## Aplica la convención de nombres de Blender a una escena de modelo.
## Lo usa el importador del editor y se puede llamar también en pruebas.
class_name ProcesadorModelo
extends RefCounted

const MATERIAL_GEMA_RUTA := "res://nucleo/gemas/gema_material.tres"
## Materiales de casco con shader propio: si un material de Blender se llama
## como un archivo de esta carpeta, se sustituye por él (casco_forja.gdshader).
const CARPETA_MATERIALES_CASCO := "res://nucleo/naves/materiales/"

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
	var informe := {"anclajes": 0, "gemas": 0, "zonas": 0, "otros": 0, "avisos": PackedStringArray()}
	var material: Material = load(MATERIAL_GEMA_RUTA)
	var horneados := {}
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
		elif nombre.begins_with("zona_"):
			if nodo is MeshInstance3D:
				_crear_zona(nodo, nombre_de_zona(nombre))
				informe.zonas += 1
			else:
				informe.avisos.append("'%s' empieza con zona_ pero no es una malla." % nodo.name)
		elif nombre.begins_with("gema_"):
			if nodo is MeshInstance3D:
				nodo.set_meta(Tipos.META_GEMA, true)
				nodo.material_override = material
				nodo.add_to_group(&"gemas", true)
				informe.gemas += 1
			else:
				informe.avisos.append("'%s' empieza con gema_ pero no es una malla." % nodo.name)
		else:
			if nodo is MeshInstance3D:
				_materiales_de_casco(nodo, horneados)
			for prefijo in GRUPOS_POR_PREFIJO:
				if nombre.begins_with(prefijo):
					nodo.add_to_group(GRUPOS_POR_PREFIJO[prefijo], true)
					informe.otros += 1
	for aviso in informe.avisos:
		push_warning("[Abysmal] " + aviso)
	return informe


## Cambia cada material de Blender que tenga versión con shader en
## CARPETA_MATERIALES_CASCO (forja_placa_blindaje, forja_acero_oscuro...).
## Los emisivos (luz_, brasa_, tobera_) no tienen versión y siguen siendo
## StandardMaterial3D, que es lo que controla LucesNave.
## Si el material trae mapa horneado (oclusión del GLB, ver kit_forja.hornear),
## se usa una copia del material de casco con ese mapa; las copias se
## comparten por textura dentro de un mismo modelo (cache).
static func _materiales_de_casco(malla: MeshInstance3D, cache := {}) -> void:
	if malla.mesh == null:
		return
	for i in malla.mesh.get_surface_count():
		var original := malla.mesh.surface_get_material(i)
		if original == null or original.resource_name.is_empty():
			continue
		var ruta := CARPETA_MATERIALES_CASCO + original.resource_name + ".tres"
		if not ResourceLoader.exists(ruta):
			continue
		var nuevo: Material = load(ruta)
		var mapa := textura_horneada(original)
		if mapa != null and nuevo is ShaderMaterial:
			var clave := "%s|%d" % [ruta, mapa.get_instance_id()]
			if not cache.has(clave):
				var copia := nuevo.duplicate() as ShaderMaterial
				copia.set_shader_parameter(&"mapa_horneado", mapa)
				copia.set_shader_parameter(&"usar_horneado", true)
				cache[clave] = copia
			nuevo = cache[clave]
		malla.set_surface_override_material(i, nuevo)


## El mapa horneado llega del GLB como textura de oclusión del material.
static func textura_horneada(material: Material) -> Texture2D:
	if material is BaseMaterial3D:
		return (material as BaseMaterial3D).ao_texture
	return null


## "zona_babor_02" -> "babor": una zona puede tener varias cajas.
static func nombre_de_zona(nombre_nodo: String) -> String:
	var z := nombre_nodo.to_lower().trim_prefix("zona_")
	var partes := z.split("_")
	if partes.size() > 1 and partes[-1].is_valid_int():
		partes.remove_at(partes.size() - 1)
	return "_".join(partes)


## Una zona_ de Blender es una caja de impacto: se oculta la malla y se le
## añade un Area3D con la misma caja. Los disparos preguntan a esa área.
static func _crear_zona(malla: MeshInstance3D, zona: String) -> void:
	malla.visible = false
	malla.set_meta(Tipos.META_ZONA, zona)
	malla.add_to_group(&"zonas", true)
	if malla.get_node_or_null("Area") != null:
		return
	var caja := malla.get_aabb() if malla.mesh else AABB()
	var area := Area3D.new()
	area.name = "Area"
	area.collision_layer = Tipos.CAPA_ZONAS
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta(Tipos.META_ZONA, zona)
	var forma := CollisionShape3D.new()
	forma.name = "Forma"
	var box := BoxShape3D.new()
	box.size = caja.size
	forma.shape = box
	forma.position = caja.get_center()
	area.add_child(forma)
	malla.add_child(area)
	var dueno := malla.owner if malla.owner else malla
	area.owner = dueno
	forma.owner = dueno
