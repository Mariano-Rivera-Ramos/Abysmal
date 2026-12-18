## Cresta: una muralla de roca que sigue una curva. Con `pasos` deja huecos por
## donde se puede cruzar: cuellos de botella naturales.
@tool
@icon("res://nucleo/ambiente/iconos/formacion_cresta.svg")
class_name FormacionCresta
extends Path3D

@export_range(20.0, 2000.0, 1.0, "suffix:m") var ancho: float = 160.0:
	set(v):
		ancho = v
		_avisar()
@export_range(10.0, 1500.0, 1.0, "suffix:m") var altura: float = 150.0:
	set(v):
		altura = v
		_avisar()
## Cuánto varían el ancho y la altura a lo largo (picos y collados).
@export_range(0.0, 0.9, 0.01) var irregularidad: float = 0.4:
	set(v):
		irregularidad = v
		_avisar()
## 0 = muralla continua; 1 = muchos huecos para cruzar.
@export_range(0.0, 1.0, 0.01) var pasos: float = 0.3:
	set(v):
		pasos = v
		_avisar()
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


func tallar(gen: GeneradorRelieve, al_mapa: Transform3D) -> void:
	if curve == null or curve.point_count < 2:
		return
	# Solo si cambia: asignarlo avisa de un cambio en la curva, el mapa se
	# regenera y vuelve a tallar sin fin (tirones de más de 1 s).
	var intervalo := maxf(gen.resolucion, 2.0)
	if not is_equal_approx(curve.bake_interval, intervalo):
		curve.bake_interval = intervalo
	var pts := curve.get_baked_points()
	var ruido := FastNoiseLite.new()
	ruido.seed = semilla
	ruido.frequency = 1.0 / maxf(ancho * 3.0, 80.0)
	ruido.fractal_octaves = 3
	var huecos := FastNoiseLite.new()
	huecos.seed = semilla + 7
	huecos.frequency = 1.0 / maxf(ancho * 2.5, 150.0)
	var t := global_transform if is_inside_tree() else transform
	# Primera pasada: posición, recorrido, radio, altura y si es hueco.
	var ps: Array[Vector2] = []
	var dist := PackedFloat32Array()
	var radios := PackedFloat32Array()
	var alturas := PackedFloat32Array()
	var huecos_en := PackedFloat32Array()
	var recorrido := 0.0
	for k in pts.size():
		var l := al_mapa * (t * pts[k])
		var p := Vector2(l.x, l.z)
		if k > 0:
			recorrido += p.distance_to(ps[k - 1])
		ps.append(p)
		dist.append(recorrido)
		var v := ruido.get_noise_1d(recorrido)
		radios.append(maxf(0.5 * ancho * (1.0 + v * irregularidad), gen.resolucion))
		alturas.append(maxf(altura * (1.0 + ruido.get_noise_1d(recorrido + 999.0) * irregularidad), 10.0))
		# Un hueco donde el ruido baja de un umbral que depende de `pasos`.
		if huecos.get_noise_1d(recorrido) < lerpf(-0.6, 0.3, pasos):
			huecos_en.append(recorrido)
	# Segunda pasada: un disco no se pone si cae cerca de un hueco, para que el
	# paso quede abierto de verdad (el disco se extiende su radio a los lados).
	for k in range(1, ps.size()):
		var cerca := false
		for d in huecos_en:
			if absf(d - dist[k]) < radios[k] * 1.1 or absf(d - dist[k - 1]) < radios[k - 1] * 1.1:
				cerca = true
				break
		if not cerca:
			gen.estampar_roca_tramo(ps[k - 1], ps[k], radios[k - 1], radios[k], alturas[k - 1], alturas[k], radios[k] * 0.8)


func _avisar() -> void:
	var padre := get_parent()
	if padre and padre.has_method(&"pedir_regeneracion"):
		padre.pedir_regeneracion()
