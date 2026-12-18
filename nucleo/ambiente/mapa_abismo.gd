## Mapa de batalla del Abismo. Empieza como roca maciza; sus hijos TallaTrinchera
## y TallaLlanura abren el espacio navegable. El tablero es plano (altura 0) y las
## paredes, repisas y chasmos dan la variedad táctica: pasillos, cuellos de
## botella y roca que tapa la línea de visión.
##
## Uso en el editor: añade un MapaAbismo, dale hijos TallaTrinchera (dibuja su
## curva desde la vista superior) y TallaLlanura (muévela y cambia su radio). El
## relieve se regenera solo al cambiar algo.
@tool
@icon("res://nucleo/ambiente/iconos/mapa_abismo.svg")
class_name MapaAbismo
extends Node3D

const MATERIAL_ROCA := preload("res://nucleo/ambiente/roca_abismo.tres")
const PUNTOS_POR_TROZO := 64

@export_tool_button("Regenerar relieve", "Reload") var _boton_regenerar := regenerar

## Tamaño del tablero en metros (X, Z). Referencia: la escucha pasiva llega a
## ~1.500 m y un ping se oye a 2.200 m (biblia/juego/sonar-y-vision.md).
@export var tamano: Vector2 = Vector2(3000, 3000):
	set(v):
		tamano = v
		pedir_regeneracion()
## Metros entre puntos del relieve. Menos = más detalle y más lento.
@export_range(2.0, 50.0, 0.5, "suffix:m") var resolucion: float = 10.0:
	set(v):
		resolucion = v
		pedir_regeneracion()
@export var semilla: int = 0:
	set(v):
		semilla = v
		pedir_regeneracion()
## Regenera solo al tocar las tallas en el editor.
@export var auto_regenerar: bool = true

@export_group("Paredes")
@export_range(0.0, 2000.0, 1.0, "suffix:m") var altura_borde: float = 90.0:
	set(v):
		altura_borde = v
		pedir_regeneracion()
@export_range(0.0, 3000.0, 1.0, "suffix:m") var altura_max: float = 220.0:
	set(v):
		altura_max = v
		pedir_regeneracion()
## Metros que tarda la pared en subir. Cerca de la resolución = vertical.
@export_range(1.0, 200.0, 0.5, "suffix:m") var ancho_acantilado: float = 15.0:
	set(v):
		ancho_acantilado = v
		pedir_regeneracion()
@export_range(10.0, 3000.0, 1.0, "suffix:m") var fondo_repisas: float = 300.0:
	set(v):
		fondo_repisas = v
		pedir_regeneracion()
@export_range(0, 12, 1) var repisas: int = 3:
	set(v):
		repisas = v
		pedir_regeneracion()
@export_range(0.0, 200.0, 0.5, "suffix:m") var rugosidad_borde: float = 18.0:
	set(v):
		rugosidad_borde = v
		pedir_regeneracion()
@export_range(0.0, 200.0, 0.5, "suffix:m") var rugosidad_roca: float = 14.0:
	set(v):
		rugosidad_roca = v
		pedir_regeneracion()

@export_group("Suelo")
@export_range(0.0, 20.0, 0.1, "suffix:m") var relieve_suelo: float = 1.5:
	set(v):
		relieve_suelo = v
		pedir_regeneracion()
@export_range(0.0, 60.0, 0.5, "suffix:m") var altura_talud: float = 6.0:
	set(v):
		altura_talud = v
		pedir_regeneracion()
@export_range(0.0, 300.0, 1.0, "suffix:m") var ancho_talud: float = 25.0:
	set(v):
		ancho_talud = v
		pedir_regeneracion()

@export_group("Salida")
@export var material_roca: Material = MATERIAL_ROCA:
	set(v):
		material_roca = v
		pedir_regeneracion()
## Crea colisión (HeightMapShape3D) para las naves y los rayos de visión.
@export var crear_colision: bool = true
## Las paredes tapan la línea de visión (dificultad Comandante). Capa física.
@export_flags_3d_physics var capa_colision: int = 1

## Resultado de la última generación (navegabilidad, alturas, distancias).
var relieve: GeneradorRelieve
## Milisegundos que tardó la última generación.
var ultima_duracion_ms: int = 0

signal regenerado

var _contenedor: Node3D
var _pendiente := false
var _espera := 0.0


func _ready() -> void:
	regenerar()


func _process(delta: float) -> void:
	if not _pendiente:
		return
	_espera -= delta
	if _espera <= 0.0:
		_pendiente = false
		regenerar()


## Pide regenerar dentro de un momento (agrupa muchos cambios seguidos).
func pedir_regeneracion() -> void:
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not auto_regenerar:
		return
	_pendiente = true
	_espera = 0.35


## Talla todo de nuevo y reconstruye la malla y la colisión.
func regenerar() -> void:
	var t0 := Time.get_ticks_msec()
	relieve = generar_relieve()
	_construir()
	ultima_duracion_ms = Time.get_ticks_msec() - t0
	regenerado.emit()


## Calcula el relieve sin crear nodos.
func generar_relieve() -> GeneradorRelieve:
	var g := GeneradorRelieve.new()
	g.altura_borde = altura_borde
	g.altura_max = altura_max
	g.ancho_acantilado = ancho_acantilado
	g.fondo_repisas = fondo_repisas
	g.repisas = repisas
	g.rugosidad_borde = rugosidad_borde
	g.rugosidad_roca = rugosidad_roca
	g.relieve_suelo = relieve_suelo
	g.altura_talud = altura_talud
	g.ancho_talud = ancho_talud
	g.semilla = semilla
	g.preparar(tamano, resolucion)
	var al_mapa := global_transform.affine_inverse() if is_inside_tree() else Transform3D.IDENTITY
	for hijo in get_children():
		if hijo.has_method(&"tallar"):
			hijo.tallar(g, al_mapa)
	g.calcular_distancias()
	g.calcular_alturas()
	return g


## ¿Se puede navegar en este punto del mundo?
func es_navegable(punto_mundo: Vector3) -> bool:
	if relieve == null:
		return false
	var l := global_transform.affine_inverse() * punto_mundo
	return relieve.es_navegable(Vector2(l.x, l.z))


## Altura del relieve bajo un punto del mundo.
func altura_en(punto_mundo: Vector3) -> float:
	if relieve == null:
		return 0.0
	var l := global_transform.affine_inverse() * punto_mundo
	return relieve.altura_en(Vector2(l.x, l.z)) + global_position.y


func _construir() -> void:
	if _contenedor:
		_contenedor.free()
	_contenedor = Node3D.new()
	_contenedor.name = "Relieve"
	add_child(_contenedor, false, Node.INTERNAL_MODE_BACK)
	var g := relieve
	var trozos_x := int(ceil(float(g.puntos.x - 1) / PUNTOS_POR_TROZO))
	var trozos_y := int(ceil(float(g.puntos.y - 1) / PUNTOS_POR_TROZO))
	for ty in trozos_y:
		for tx in trozos_x:
			var mi := MeshInstance3D.new()
			mi.name = "Trozo_%d_%d" % [tx, ty]
			mi.mesh = _malla_trozo(g, tx * PUNTOS_POR_TROZO, ty * PUNTOS_POR_TROZO)
			mi.material_override = material_roca
			_contenedor.add_child(mi)
	if crear_colision:
		_construir_colision(g)


func _malla_trozo(g: GeneradorRelieve, x0: int, y0: int) -> ArrayMesh:
	var x1 := mini(x0 + PUNTOS_POR_TROZO, g.puntos.x - 1)
	var y1 := mini(y0 + PUNTOS_POR_TROZO, g.puntos.y - 1)
	var w := x1 - x0 + 1
	var h := y1 - y0 + 1
	var verts := PackedVector3Array()
	var normales := PackedVector3Array()
	var colores := PackedColorArray()
	var uvs := PackedVector2Array()
	verts.resize(w * h)
	normales.resize(w * h)
	colores.resize(w * h)
	uvs.resize(w * h)
	var r := g.resolucion
	for y in h:
		for x in w:
			var gx := x0 + x
			var gy := y0 + y
			var i := y * w + x
			var gi := g.indice(gx, gy)
			verts[i] = Vector3(g.origen.x + gx * r, g.alturas[gi], g.origen.y + gy * r)
			# Normal por diferencias centrales.
			var hl := g.alturas[g.indice(maxi(gx - 1, 0), gy)]
			var hr := g.alturas[g.indice(mini(gx + 1, g.puntos.x - 1), gy)]
			var hd := g.alturas[g.indice(gx, maxi(gy - 1, 0))]
			var hu := g.alturas[g.indice(gx, mini(gy + 1, g.puntos.y - 1))]
			normales[i] = Vector3(hl - hr, 2.0 * r, hd - hu).normalized()
			colores[i] = Color(g.veta[gi], 0.0, 0.0, 1.0)
			uvs[i] = Vector2(gx, gy) * r * 0.01
	var indices := PackedInt32Array()
	for y in h - 1:
		for x in w - 1:
			var a := y * w + x
			var b := a + 1
			var c := a + w
			var d := c + 1
			indices.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normales
	arrays[Mesh.ARRAY_COLOR] = colores
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return malla


func _construir_colision(g: GeneradorRelieve) -> void:
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "Colision"
	cuerpo.collision_layer = capa_colision
	cuerpo.collision_mask = 0
	var forma := HeightMapShape3D.new()
	forma.map_width = g.puntos.x
	forma.map_depth = g.puntos.y
	forma.map_data = g.alturas
	var cs := CollisionShape3D.new()
	cs.shape = forma
	# HeightMapShape3D va centrado y con 1 m entre puntos: se escala a la resolución.
	cs.scale = Vector3(g.resolucion, 1.0, g.resolucion)
	cuerpo.add_child(cs)
	_contenedor.add_child(cuerpo)
