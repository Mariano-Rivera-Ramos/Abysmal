## Los módulos que una facción puede montar en el astillero.
@tool
class_name CatalogoModulos
extends Resource

@export var faccion: String = ""
@export var modulos: Array[ModuloDef] = []


## Módulos de un hueco, de menor a mayor nivel.
func de_hueco(hueco: int) -> Array[ModuloDef]:
	var lista: Array[ModuloDef] = []
	for m in modulos:
		if m and m.hueco() == hueco:
			lista.append(m)
	lista.sort_custom(func(a, b): return a.nivel < b.nivel)
	return lista
