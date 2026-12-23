## Un tema del glosario. El índice entero es un tema con subtemas
## (datos/glosario/glosario.tres): para añadir uno se crea su .tres y se apunta en
## los `subtemas` de su padre, sin tocar código. Un tema sin texto ni subtemas
## sale en el índice como pendiente.
@tool
class_name TemaGlosario
extends Resource

@export var titulo: String = ""
## Con BBCode. Va antes de los dibujos de las fichas; `texto_final`, después.
@export_multiline var texto: String = ""
@export var fichas: Array[FichaGlosario] = []
@export_multiline var texto_final: String = ""
@export var subtemas: Array[TemaGlosario] = []


func pendiente() -> bool:
	return texto == "" and subtemas.is_empty()


## Este tema o, si no tiene texto, el primero de sus subtemas que lo tenga.
func primero_con_texto() -> TemaGlosario:
	if texto != "":
		return self
	for s in subtemas:
		var t := s.primero_con_texto()
		if t:
			return t
	return null
