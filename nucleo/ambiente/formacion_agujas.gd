## Grupo de agujas: columnas de roca altas y estrechas. Dejan pasar las naves
## pequeñas entre ellas y estorban a las grandes; buen sitio para emboscadas.
@tool
@icon("res://nucleo/ambiente/iconos/formacion_agujas.svg")
class_name FormacionAgujas
extends Formacion

## Radio del área donde se reparten las agujas.
@export_range(20.0, 2000.0, 1.0, "suffix:m") var radio_grupo: float = 220.0:
	set(v):
		radio_grupo = v
		_avisar()
@export_range(1, 60, 1) var cantidad: int = 7:
	set(v):
		cantidad = v
		_avisar()
## Radio de cada aguja (mínimo y máximo).
@export var radio_aguja: Vector2 = Vector2(30, 90):
	set(v):
		radio_aguja = v
		_avisar()
## Altura de cada aguja (mínima y máxima).
@export var altura_aguja: Vector2 = Vector2(120, 340):
	set(v):
		altura_aguja = v
		_avisar()


func tallar(gen: GeneradorRelieve, al_mapa: Transform3D) -> void:
	var cg := _centro_y_giro(al_mapa)
	var centro: Vector2 = cg[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	for k in cantidad:
		# Más densas hacia el centro.
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * radio_grupo
		var p := centro + Vector2(cos(a), sin(a)) * d
		var r := rng.randf_range(radio_aguja.x, radio_aguja.y)
		var h := rng.randf_range(altura_aguja.x, altura_aguja.y) * (1.0 - 0.35 * d / maxf(radio_grupo, 1.0))
		gen.estampar_roca_radial(p, radios_organicos(semilla * 31 + k, r, 0.35, rng.randf_range(1.0, 1.8), rng.randf() * TAU, 24), h, r * 0.5)
