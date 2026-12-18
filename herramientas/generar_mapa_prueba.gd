## Genera escenas/mapas/mapa_prueba.tscn: un mapa de batalla de ejemplo hecho
## con las herramientas de ambiente. Después se edita a mano en el editor.
## Uso: godot --headless --path . -s res://herramientas/generar_mapa_prueba.gd
extends SceneTree

const RUTA := "res://escenas/mapas/mapa_prueba.tscn"

var _raiz: Node3D


func _init() -> void:
	_raiz = Node3D.new()
	_raiz.name = "MapaPrueba"

	var atm := Atmosfera.new()
	atm.name = "Atmosfera"
	atm.perfil_base = load("res://datos/atmosferas/trinchera.tres")
	_agregar(atm, _raiz)

	var mapa := MapaAbismo.new()
	mapa.name = "Relieve"
	mapa.tamano = Vector2(3000, 3000)
	mapa.resolucion = 10.0
	_agregar(mapa, _raiz)

	# Trinchera principal en S, con un cuello de botella en el centro.
	var cuello := Curve.new()
	cuello.add_point(Vector2(0.0, 1.0))
	cuello.add_point(Vector2(0.4, 1.0))
	cuello.add_point(Vector2(0.52, 0.45))
	cuello.add_point(Vector2(0.64, 1.0))
	cuello.add_point(Vector2(1.0, 1.15))
	_trinchera(mapa, "TrincheraMayor", TallaTrinchera.Tipo.TRINCHERA, 320.0, [
		Vector3(-1450, 0, -1000), Vector3(-700, 0, -350), Vector3(0, 0, -150),
		Vector3(550, 0, 250), Vector3(1000, 0, 850)], cuello, 1)
	# Trinchera secundaria que baja desde la zona muerta.
	_trinchera(mapa, "TrincheraVieja", TallaTrinchera.Tipo.TRINCHERA, 220.0, [
		Vector3(-950, 0, 1100), Vector3(-600, 0, 600), Vector3(-150, 0, 300), Vector3(150, 0, 80)], null, 2)
	# Chasmo estrecho hacia la fumarola: la ruta corta y peligrosa.
	_trinchera(mapa, "ChasmoDeCobre", TallaTrinchera.Tipo.CHASMO, 90.0, [
		Vector3(-450, 0, -260), Vector3(-150, 0, -650), Vector3(250, 0, -800), Vector3(520, 0, -950)], null, 3)
	# Rama de trinchera que rodea hasta la fumarola: la ruta larga.
	_trinchera(mapa, "RamaFumarola", TallaTrinchera.Tipo.TRINCHERA, 200.0, [
		Vector3(450, 0, 150), Vector3(1050, 0, -200), Vector3(1100, 0, -700), Vector3(850, 0, -1000)], null, 4)

	_llanura(mapa, "CuencaFumarola", Vector3(700, 0, -1050), 360.0, 5)
	_llanura(mapa, "CuencaMuerta", Vector3(-950, 0, 1150), 300.0, 6)
	_llanura(mapa, "FondoSima", Vector3(1000, 0, 900), 380.0, 7)

	_zona("ZonaFumarolaViva", "fumarola_viva", Vector3(700, 0, -1050), 300.0, 300.0)
	_zona("ZonaMuerta", "zona_muerta", Vector3(-950, 0, 1150), 260.0, 280.0)
	_zona("ZonaSima", "sima", Vector3(1000, 0, 900), 320.0, 300.0)
	_zona("ZonaChasmo", "chasmo", Vector3(50, 0, -720), 120.0, 160.0)

	_fumarola_provisional(Vector3(700, 0, -1050))
	_gemas_titan_provisionales(Vector3(1000, 0, 900))

	var escena := PackedScene.new()
	var err := escena.pack(_raiz)
	if err == OK:
		err = ResourceSaver.save(escena, RUTA)
	print("Mapa de prueba generado." if err == OK else "Error %d al guardar el mapa." % err)
	_raiz.free()
	quit(0 if err == OK else 1)


func _agregar(nodo: Node, padre: Node) -> void:
	padre.add_child(nodo)
	nodo.owner = _raiz


func _trinchera(mapa: Node, nombre: String, tipo: TallaTrinchera.Tipo, ancho: float, puntos: Array, perfil: Curve, semilla: int) -> void:
	var t := TallaTrinchera.new()
	t.name = nombre
	t.tipo = tipo
	t.ancho = ancho
	t.perfil_ancho = perfil
	t.semilla = semilla
	var c := Curve3D.new()
	for k in puntos.size():
		# Tangentes suaves: un tercio hacia el punto anterior y el siguiente.
		var prev: Vector3 = puntos[maxi(k - 1, 0)]
		var next: Vector3 = puntos[mini(k + 1, puntos.size() - 1)]
		var tan := (next - prev) / 6.0
		c.add_point(puntos[k], -tan, tan)
	t.curve = c
	_agregar(t, mapa)


func _llanura(mapa: Node, nombre: String, pos: Vector3, radio: float, semilla: int) -> void:
	var l := TallaLlanura.new()
	l.name = nombre
	l.position = pos
	l.radio = radio
	l.semilla = semilla
	_agregar(l, mapa)


func _zona(nombre: String, perfil: String, pos: Vector3, radio: float, borde: float) -> void:
	var z := ZonaAtmosfera.new()
	z.name = nombre
	z.perfil = load("res://datos/atmosferas/%s.tres" % perfil)
	z.position = pos
	z.radio = radio
	z.borde = borde
	_agregar(z, _raiz)


## Marcador hasta que exista la pieza de bioma «fumarola»: un cono de roca y su luz.
func _fumarola_provisional(pos: Vector3) -> void:
	var n := Node3D.new()
	n.name = "FumarolaProvisional"
	n.position = pos
	_agregar(n, _raiz)
	var cono := MeshInstance3D.new()
	cono.name = "Cono"
	var m := CylinderMesh.new()
	m.top_radius = 6.0
	m.bottom_radius = 28.0
	m.height = 40.0
	cono.mesh = m
	cono.position.y = 20.0
	cono.material_override = load("res://nucleo/ambiente/roca_abismo.tres")
	_agregar(cono, n)
	var boca := MeshInstance3D.new()
	boca.name = "Boca"
	var esfera := SphereMesh.new()
	esfera.radius = 5.0
	esfera.height = 6.0
	boca.mesh = esfera
	boca.position.y = 40.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.6, 1.6, 0.5)
	boca.material_override = mat
	_agregar(boca, n)
	var luz := OmniLight3D.new()
	luz.name = "Luz"
	luz.position.y = 45.0
	luz.light_color = Color(0.45, 1.0, 0.4)
	luz.light_energy = 6.0
	luz.omni_range = 220.0
	luz.light_volumetric_fog_energy = 2.0
	_agregar(luz, n)


## Marcadores de gemas de titán (violeta) en el fondo de la sima.
func _gemas_titan_provisionales(centro: Vector3) -> void:
	var n := Node3D.new()
	n.name = "GemasTitanProvisionales"
	n.position = centro
	_agregar(n, _raiz)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.2, 0.5, 2.4)
	var prisma := PrismMesh.new()
	prisma.size = Vector3(3, 9, 3)
	for k in 9:
		var g := MeshInstance3D.new()
		g.name = "Gema%d" % k
		g.mesh = prisma
		g.material_override = mat
		var a := rng.randf() * TAU
		var r := rng.randf_range(20.0, 160.0)
		g.position = Vector3(cos(a) * r, 4.0, sin(a) * r)
		g.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))
		_agregar(g, n)
	var luz := OmniLight3D.new()
	luz.name = "Resplandor"
	luz.position.y = 20.0
	luz.light_color = Color(0.6, 0.35, 1.0)
	luz.light_energy = 3.0
	luz.omni_range = 200.0
	luz.light_volumetric_fog_energy = 1.5
	_agregar(luz, n)
