## Los trazos de las órdenes de movimiento sobre el agua: el camino de cada nave,
## la sombra en forma de flecha de donde quedará y el aro de las elegidas. Se
## vuelve a dibujar en cada fotograma:
##   dibujo.camino(grupo, elegidas)
##   dibujo.sombra(centro, rumbo, motor, 0.35)
##   dibujo.volcar()
class_name DibujoOrdenes
extends MeshInstance3D

const COLOR_SELECCION := Color(1.0, 0.45, 0.2)
const COLOR_PUESTO := Color(0.35, 0.85, 1.0)
## Camino de las naves que van a toda máquina y en sobremarcha.
const COLOR_TODA := Color(1.0, 0.7, 0.3)
const COLOR_SOBREMARCHA := Color(1.0, 0.25, 0.2)

## Altura a la que se dibuja todo (m).
var altura := 0.0

var _malla := ImmediateMesh.new()
## Su color multiplica al de cada trazo.
var _mat := material(COLOR_PUESTO)
var _lineas := PackedVector3Array()
var _colores_lineas := PackedColorArray()
var _triangulos := PackedVector3Array()
var _colores_triangulos := PackedColorArray()


func _init(altura_ := 0.0) -> void:
	altura = altura_
	mesh = _malla
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat.vertex_color_use_as_albedo = true
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED


## Material plano que se ve a través de todo, para marcas sobre el agua.
static func material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.no_depth_test = true
	return m


## Aro plano alrededor de una nave (`radio` interior y `grosor` en metros).
static func aro(radio: float, grosor: float, material_: Material) -> MeshInstance3D:
	var toro := TorusMesh.new()
	toro.inner_radius = radio
	toro.outer_radius = radio + grosor
	toro.rings = 48
	var a := MeshInstance3D.new()
	a.mesh = toro
	a.material_override = material_
	a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return a


func linea(a: Vector3, b: Vector3, col: Color) -> void:
	_lineas.append(Vector3(a.x, altura, a.z))
	_lineas.append(Vector3(b.x, altura, b.z))
	_colores_lineas.append(col)
	_colores_lineas.append(col)


## Punta de flecha sobre una nave de `radio` metros: su rumbo se lee desde lejos.
func flecha(p: Vector3, proa: Vector3, radio: float, col: Color) -> void:
	var tam := maxf(radio, 22.0)
	var lado := proa.cross(Vector3.UP) * tam * 0.6
	var cola := p - proa * tam * 0.6
	for ala: Vector3 in [cola + lado, cola - lado]:
		linea(p + proa * tam, ala, col)
		linea(p - proa * tam * 0.3, ala, col)


func circulo(centro: Vector3, r: float, col: Color) -> void:
	var lados := 24
	for i in lados:
		var a := TAU * i / lados
		var b := TAU * (i + 1) / lados
		linea(centro + Vector3(cos(a), 0, sin(a)) * r, centro + Vector3(cos(b), 0, sin(b)) * r, col)


## Franja rellena con sus dos bordes, de `desde` a `hasta`. `medio_desde` y
## `medio_hasta`: la mitad de su ancho en cada punta (m).
func banda(desde: Vector3, hasta: Vector3, medio_desde: float, medio_hasta: float, col: Color) -> void:
	var lado := (hasta - desde).normalized().cross(Vector3.UP)
	var a := desde + lado * medio_desde
	var b := hasta + lado * medio_hasta
	var c := hasta - lado * medio_hasta
	var d := desde - lado * medio_desde
	for p: Vector3 in [a, b, c, a, c, d]:
		_triangulos.append(Vector3(p.x, altura, p.z))
		_colores_triangulos.append(Color(col, col.a * 0.2))
	linea(a, b, col)
	linea(d, c, col)


## Sombra de destino al estilo Total War: una flecha del largo y el ancho de la
## nave, donde quedará y mirando hacia donde mirará.
func sombra(centro: Vector3, rumbo: float, m: MotorNave, alfa: float) -> void:
	var proa := MotorNave.dir_de(rumbo)
	var lado := proa.cross(Vector3.UP)
	var largo := maxf(m.largo, 24.0)
	var ancho := maxf(m.ancho * 1.3, 10.0)
	var c := Vector3(centro.x, altura, centro.z)
	var punta := c + proa * largo * 0.5
	var cuello := c + proa * (largo * 0.5 - minf(largo * 0.35, ancho * 1.4))
	var cola := c - proa * largo * 0.5
	var cuerpo := ancho * 0.5
	var ala := ancho * 0.85
	var pts: Array[Vector3] = [punta, cuello + lado * ala, cuello + lado * cuerpo, cola + lado * cuerpo,
		cola - lado * cuerpo, cuello - lado * cuerpo, cuello - lado * ala]
	# Punta y cuerpo, en triángulos.
	for k: int in [0, 1, 6, 2, 3, 4, 2, 4, 5]:
		_triangulos.append(pts[k])
		_colores_triangulos.append(Color(COLOR_PUESTO, alfa))
	for i in pts.size():
		linea(pts[i], pts[(i + 1) % pts.size()], Color(COLOR_PUESTO, minf(alfa * 2.5, 0.9)))


## Lo que pide un arrastre (FormacionFlota.frente, más sus `motores` en orden de
## puesto): la sombra de cada nave y una flecha hacia donde mirarán.
func arrastre(vista: Dictionary) -> void:
	var rumbo: float = vista.rumbo
	for i in vista.motores.size():
		sombra(vista.puestos[i], rumbo, vista.motores[i], 0.35)
	var desde: Vector3 = vista.centro
	var hasta := desde + MotorNave.dir_de(rumbo) * maxf(vista.ancho * 0.5, 80.0)
	var lado := MotorNave.dir_de(rumbo + PI * 0.5) * 25.0
	var atras := MotorNave.dir_de(rumbo) * -35.0
	linea(desde, hasta, COLOR_SELECCION)
	linea(hasta, hasta + atras + lado, COLOR_SELECCION)
	linea(hasta, hasta + atras - lado, COLOR_SELECCION)


## Camino y sombras de llegada de las naves de `g` que están en `elegidas`, con
## sus recodos y las órdenes en cola (más tenues). Nada si el grupo está quieto.
func camino(g: GrupoFlota, elegidas: Array[MotorNave]) -> void:
	if not g.motores.any(func(m): return m in elegidas):
		return
	if not (g.ocupado() or not g.cola.is_empty() or g.motores.any(func(m): return m.falta() > MotorNave.LLEGADA * 2)):
		return
	var finales := g.puestos_finales()
	var trazos := g.trazos()
	var col := Color(COLOR_SOBREMARCHA if g.sobremarcha else COLOR_TODA if g.marcha >= GrupoFlota.TODA else COLOR_PUESTO, 0.55)
	for i in g.motores.size():
		var m := g.motores[i]
		if not m in elegidas:
			continue
		sombra(finales[i], g.rumbo_final, m, 0.22)
		for orden in g.cola:
			if orden.puestos.size() == g.motores.size():
				sombra(orden.puestos[i], orden.rumbo, m, 0.12)
		var r := trazos[i]
		for k in range(1, r.size()):
			linea(r[k - 1], r[k], col)
		# Un punto en cada recodo, para leer por dónde gira.
		for k in range(1, r.size() - 1):
			circulo(r[k], 4.0, col)


## Pasa a la malla lo dibujado desde la última vez y empieza de cero.
func volcar() -> void:
	_malla.clear_surfaces()
	_superficie(Mesh.PRIMITIVE_TRIANGLES, _triangulos, _colores_triangulos)
	_superficie(Mesh.PRIMITIVE_LINES, _lineas, _colores_lineas)
	_triangulos.clear()
	_colores_triangulos.clear()
	_lineas.clear()
	_colores_lineas.clear()


func _superficie(tipo: Mesh.PrimitiveType, puntos: PackedVector3Array, colores: PackedColorArray) -> void:
	if puntos.is_empty():
		return
	_malla.surface_begin(tipo, _mat)
	for i in puntos.size():
		_malla.surface_set_color(colores[i])
		_malla.surface_add_vertex(puntos[i])
	_malla.surface_end()
