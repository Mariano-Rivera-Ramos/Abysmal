## Meseta: un bloque de roca de cima plana y paredes casi verticales, con
## repisas. Tapa el sonar y la vista y parte el tablero en rutas.
@tool
@icon("res://nucleo/ambiente/iconos/formacion_meseta.svg")
class_name FormacionMeseta
extends Formacion

@export_range(20.0, 3000.0, 1.0, "suffix:m") var radio: float = 400.0:
	set(v):
		radio = v
		_avisar()
## Altura de la cima sobre el tablero.
@export_range(10.0, 1500.0, 1.0, "suffix:m") var altura: float = 180.0:
	set(v):
		altura = v
		_avisar()
## 1 = redonda; 3 = tres veces más larga que ancha (a lo largo de su eje X).
@export_range(1.0, 6.0, 0.05) var alargamiento: float = 1.6:
	set(v):
		alargamiento = v
		_avisar()
@export_range(0.0, 1.0, 0.01) var irregularidad: float = 0.45:
	set(v):
		irregularidad = v
		_avisar()


func tallar(gen: GeneradorRelieve, al_mapa: Transform3D) -> void:
	var cg := _centro_y_giro(al_mapa)
	var esc: Vector3 = cg[2]
	var r := radio * maxf(esc.x, esc.z)
	gen.estampar_roca_radial(cg[0], radios_organicos(semilla, r, irregularidad, alargamiento, cg[1]), altura, r * 0.7)
