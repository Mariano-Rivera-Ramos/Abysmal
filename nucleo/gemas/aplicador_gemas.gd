## Aplica afinación y estado a todas las gemas de una nave o criatura.
class_name AplicadorGemas
extends RefCounted

const MATERIAL_GEMA := preload("res://nucleo/gemas/gema_material.tres")


## Todas las MeshInstance3D marcadas como gema bajo `raiz`.
static func buscar_gemas(raiz: Node) -> Array[MeshInstance3D]:
	var resultado: Array[MeshInstance3D] = []
	if raiz is MeshInstance3D and raiz.has_meta(Tipos.META_GEMA):
		resultado.append(raiz)
	for hijo in raiz.get_children():
		resultado.append_array(buscar_gemas(hijo))
	return resultado


## Pone en `gema` el color de la afinación y los parámetros del estado.
static func aplicar(gema: MeshInstance3D, afinacion: Afinacion, estado: EstadoGemaDef) -> void:
	if gema.material_override == null:
		gema.material_override = MATERIAL_GEMA
	var color := afinacion.color_emision if afinacion != null else Color(0.55, 0.25, 0.9)
	var mult_pulso := afinacion.mult_pulso if afinacion != null else 1.0
	gema.set_instance_shader_parameter("color_gema", color)
	gema.set_instance_shader_parameter("intensidad", estado.intensidad_emision)
	gema.set_instance_shader_parameter("velocidad_pulso", estado.velocidad_pulso * mult_pulso)
	gema.set_instance_shader_parameter("parpadeo", estado.parpadeo)
	gema.set_instance_shader_parameter("grietas", estado.grietas)
	gema.set_instance_shader_parameter("fase", float(gema.name.hash() % 1000) / 137.0)


static func aplicar_a_todas(raiz: Node, afinacion: Afinacion, estado: EstadoGemaDef) -> void:
	for gema in buscar_gemas(raiz):
		aplicar(gema, afinacion, estado)
