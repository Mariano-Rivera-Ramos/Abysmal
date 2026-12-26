## La prueba de ataque al Arca con las naves de cualquier facción en los dos bandos,
## para los medidores (medidor_batalla.gd la monta y le pone `naves`).
extends "res://escenas/prueba_ataque_arca.gd"

## Arca, nave de línea y nave ligera, en el orden de FLOTAS. Se pone antes de entrar al árbol.
var naves: Array[DisenoNave] = []


func _disenos_flota(n: int) -> Array[DisenoNave]:
	var disenos: Array[DisenoNave] = []
	for i in naves.size():
		for k in FLOTAS[n][i]:
			disenos.append(naves[i])
	return disenos


func _crear_arca() -> void:
	arca = _crear_quieta(naves[0], "Arca enemiga", pos_arca(), PI * 0.5 + 0.5)
