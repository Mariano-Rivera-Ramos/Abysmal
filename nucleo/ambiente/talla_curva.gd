## Base de lo que se talla en un MapaAbismo siguiendo una curva dibujada en el
## editor (trincheras, chasmos y crestas): avisa al mapa cuando cambia algo.
@tool
class_name TallaCurva
extends Path3D

@export var semilla: int = 0:
	set(v):
		semilla = v
		_avisar()


func _ready() -> void:
	if curve == null:
		curve = Curve3D.new()
	if not curve.changed.is_connected(_avisar):
		curve.changed.connect(_avisar)


func _enter_tree() -> void:
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_avisar()


## Cada talla lo implementa. `al_mapa` pasa de mundo a coordenadas del mapa.
func tallar(_gen: GeneradorRelieve, _al_mapa: Transform3D) -> void:
	pass


func _avisar() -> void:
	Formacion.avisar_al_mapa(self)


## La curva en coordenadas del mapa (X, Z), con un punto cada `resolucion`
## metros. Vacía si no llega a ser una línea.
func _puntos_en_mapa(resolucion: float, al_mapa: Transform3D) -> PackedVector2Array:
	var puntos := PackedVector2Array()
	if curve == null or curve.point_count < 2:
		return puntos
	# Solo si cambia: asignarlo avisa de un cambio en la curva, el mapa se
	# regenera y vuelve a tallar sin fin (tirones de más de 1 s).
	var intervalo := maxf(resolucion, 2.0)
	if not is_equal_approx(curve.bake_interval, intervalo):
		curve.bake_interval = intervalo
	var t := global_transform if is_inside_tree() else transform
	for q in curve.get_baked_points():
		var l := al_mapa * (t * q)
		puntos.append(Vector2(l.x, l.z))
	return puntos
