## Prueba de ataques contra un Arca enemiga quieta, con la niebla de guerra. El Arca de la
## Forja es el Crisol (biblia: tecnologia/naves.md#el-arca); la enemiga lleva la afinación
## zafiro. Las teclas, en base/combate.gd.
##
## Capturas: godot --path . res://escenas/prueba_ataque_arca.tscn -- --capturas=<carpeta>
## Añade --sin-circulos para hacerlas sin círculos de luz.
## Añade --solo-angulo para comparar los disparos de la flota de 20 sin y con
## naves en ángulo, con una foto de cerca de cada caso.
## Añade --solo-bengala para hacer solo la caída de la brasa de la bengala.
## Añade --solo-hundimiento para hacer solo la caída de tres naves, paso a paso.
## Añade --solo-aliento para hacer solo el disparo del Aliento, paso a paso (con
## --fixed-fps 60 los momentos salen exactos).
## Añade --solo-apagavelas para lo mismo con un Tenebrario en lugar del Crisol.
extends "res://escenas/base/combate.gd"


func _disenos_flota(n: int) -> Array[DisenoNave]:
	if "--solo-apagavelas" in OS.get_cmdline_user_args():
		return [TENEBRARIO]
	return super(n)


func _guion_capturas() -> String:
	return "res://escenas/capturas/ataque_arca.gd"
