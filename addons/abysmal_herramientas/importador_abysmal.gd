## Lee la convención de nombres de Blender al importar un GLB/glTF:
##   anc_<tipo>_NN   punto de anclaje (Empty)  -> metadato de anclaje
##   gema_<nombre>   malla de gema             -> material de gema
##   mov_<nombre>    pieza móvil               -> grupo "moviles"
##   dmg_ / lod1_ / col_  daño, nivel de detalle, colisión -> grupos
##   brasa_ / luz_ / tobera_  juntas, luces de casco, motores -> grupos
## Tipos de anclaje válidos: torreta, tubo, motor, sensor, popa, nucleo, organo,
## antiprox, aliento, purga, escudo.
@tool
class_name ImportadorAbysmal
extends EditorScenePostImportPlugin


func _post_process(escena: Node) -> void:
	ProcesadorModelo.procesar(escena)
