## Genera escenas/mapas/mapa_prueba.tscn: un mapa de batalla de ejemplo, un trozo
## de fondo abisal de 5 × 5 km con formaciones, hecho con las herramientas de ambiente. Después se edita a mano en el editor.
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
	mapa.modo = MapaAbismo.Modo.FONDO_ABISAL
	mapa.tamano = Vector2(5000, 5000)
	mapa.resolucion = 10.0
	mapa.paredes = MapaAbismo.Paredes.NORTE_Y_SUR
	mapa.despliegues = PackedVector2Array([Vector2(-2000, 0), Vector2(2000, 0)])
	_agregar(mapa, _raiz)

	# Un trozo del fondo de una trinchera gigantesca, con las paredes al norte y al
	# sur. Los bandos despliegan al oeste y al este.
	# En el centro, una gran meseta parte el mapa en una ruta norte y una sur.
	_meseta(mapa, "MesetaCentral", Vector3(0, 0, 150), 700.0, 280.0, 2.1, deg_to_rad(90), 11)
	# Un chasmo atraviesa la meseta: el atajo estrecho y peligroso por el medio.
	_trinchera(mapa, "ChasmoDelCentro", TallaTrinchera.Tipo.CHASMO, 70.0, [
		Vector3(-900, 0, 260), Vector3(-200, 0, 120), Vector3(250, 0, 210), Vector3(900, 0, 60)], null, 3)
	# Flanco oeste: una cresta con pasos que obliga a buscar los huecos.
	_cresta(mapa, "CrestaOeste", [Vector3(-1350, 0, -2000), Vector3(-1000, 0, -1150), Vector3(-1150, 0, -250)], 240.0, 170.0, 0.45, 21)
	# Ruta sur: un bosque de agujas junto a la fumarola. Emboscadas para naves pequeñas.
	_agujas(mapa, "AgujasDelSur", Vector3(850, 0, -1000), 420.0, 16, 31)
	# Ruta norte: dos mesetas menores y otro grupo de agujas.
	_meseta(mapa, "MesetaNoreste", Vector3(1250, 0, 1100), 480.0, 190.0, 1.5, deg_to_rad(30), 41)
	_meseta(mapa, "MesetaNoroeste", Vector3(-1150, 0, 1050), 520.0, 230.0, 1.8, deg_to_rad(-20), 51)
	_agujas(mapa, "AgujasDelNorte", Vector3(-250, 0, 1550), 320.0, 12, 61)
	_meseta(mapa, "MesetaSuroeste", Vector3(-450, 0, -1450), 400.0, 160.0, 2.0, deg_to_rad(60), 71)

	_meseta(mapa, "MesetaSureste", Vector3(1750, 0, -1750), 380.0, 200.0, 1.7, deg_to_rad(-35), 81)
	_cresta(mapa, "CrestaEste", [Vector3(1500, 0, 450), Vector3(1700, 0, 900), Vector3(2100, 0, 1350)], 200.0, 150.0, 0.4, 91)

	_zona("ZonaFumarolaViva", "fumarola_viva", Vector3(250, 0, -1650), 300.0, 300.0)
	_zona("ZonaMuerta", "zona_muerta", Vector3(-1750, 0, 1550), 300.0, 300.0)
	_zona("ZonaSima", "sima", Vector3(450, 0, 1700), 320.0, 300.0)
	_zona("ZonaChasmo", "chasmo", Vector3(0, 0, 160), 160.0, 160.0)

	_fumarola_provisional(Vector3(250, 0, -1650))
	_gemas_titan_provisionales(Vector3(450, 0, 1700))
	_luces("TapetesDeVida", mapa, LucesAmbiente.Tipo.TAPETE_DE_VIDA, Vector3(250, 0, -1650), 26, 330.0, 45.0, 80.0, 5)
	_luces("GemasDeLaSima", mapa, LucesAmbiente.Tipo.GEMAS_EN_BRUTO, Vector3(450, 0, 1700), 12, 260.0, 50.0, 60.0, 6)
	# El lado oscuro: casi nada, pero ese casi se nota.
	_luces("VidaDeRocaOeste", mapa, LucesAmbiente.Tipo.VIDA_DE_ROCA, Vector3(-800, 0, 300), 9, 420.0, 25.0, 55.0, 7)
	_luces("VidaDeRocaChasmo", mapa, LucesAmbiente.Tipo.VIDA_DE_ROCA, Vector3(0, 0, 160), 8, 320.0, 25.0, 45.0, 8)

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
	t.curve = _curva_suave(puntos)
	_agregar(t, mapa)


func _meseta(mapa: Node, nombre: String, pos: Vector3, radio: float, altura: float, alargamiento: float, giro: float, semilla: int) -> void:
	var m := FormacionMeseta.new()
	m.name = nombre
	m.position = pos
	m.rotation.y = giro
	m.radio = radio
	m.altura = altura
	m.alargamiento = alargamiento
	m.semilla = semilla
	_agregar(m, mapa)


func _agujas(mapa: Node, nombre: String, pos: Vector3, radio: float, cantidad: int, semilla: int) -> void:
	var a := FormacionAgujas.new()
	a.name = nombre
	a.position = pos
	a.radio_grupo = radio
	a.cantidad = cantidad
	a.semilla = semilla
	_agregar(a, mapa)


func _cresta(mapa: Node, nombre: String, puntos: Array, ancho: float, altura: float, pasos: float, semilla: int) -> void:
	var c := FormacionCresta.new()
	c.name = nombre
	c.ancho = ancho
	c.altura = altura
	c.pasos = pasos
	c.semilla = semilla
	c.curve = _curva_suave(puntos)
	_agregar(c, mapa)


func _curva_suave(puntos: Array) -> Curve3D:
	var c := Curve3D.new()
	for k in puntos.size():
		# Tangentes suaves: un sexto de la distancia entre vecinos.
		var prev: Vector3 = puntos[maxi(k - 1, 0)]
		var next: Vector3 = puntos[mini(k + 1, puntos.size() - 1)]
		var tan := (next - prev) / 6.0
		c.add_point(puntos[k], -tan, tan)
	return c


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


func _luces(nombre: String, mapa: MapaAbismo, tipo: LucesAmbiente.Tipo, pos: Vector3, cantidad: int, radio: float, energia: float, alcance: float, semilla: int) -> void:
	var l := LucesAmbiente.new()
	l.name = nombre
	l.position = pos
	l.mapa = mapa
	l.tipo = tipo
	l.cantidad = cantidad
	l.radio = radio
	l.energia = energia
	l.alcance = alcance
	l.semilla = semilla
	_agregar(l, _raiz)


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
