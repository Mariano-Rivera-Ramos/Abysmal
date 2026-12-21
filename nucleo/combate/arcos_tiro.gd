## Arcos de tiro de una nave, como en Total War: por cada arma principal, todo
## el abanico al que puede apuntar (no hacia dónde apunta ahora), hasta su
## alcance máximo. Lo mismo que comprueba ArmamentoNave._en_arco.
##
##   ArcosTiro.mostrar(ArmamentoNave.de(nave), true)
##   ArcosTiro.mostrar(arm, true, false)   # solo el relleno (varias elegidas)
##
## Torretas: el borde de cada abanico (dos rectas y la curva del alcance), en
## líneas finas. El relleno es uno solo por nave (la zona que cubre alguna
## torreta), muy tenue y parejo; con stencil, los de varias naves forman una
## sola mancha sin sumarse. Tubos fijos y Aliento: una flecha por la proa hasta su alcance
## (hay que girar la nave); los tubos gemelos comparten flecha. La
## antiproximidad no sale: es defensa de cerca, no arma principal.
## Va plano bajo el casco (solo sigue el rumbo de la nave, no su balanceo) y se
## desvanece junto a ella. La roca lo tapa, igual que para los disparos.
class_name ArcosTiro
extends Node3D

const NOMBRE := &"ArcosTiro"
## Tuyas cian, enemigas ámbar (como las estelas).
const COLOR_PROPIO := Color(0.2, 0.75, 0.85)
const COLOR_ENEMIGO := Color(0.9, 0.55, 0.15)
## Grados por tramo de las curvas.
const PASO_GRADOS := 2.0
## Opacidad del relleno: un solo tono, sin sumarse entre naves (stencil). Muy baja
## para que la zona elegida no parezca alumbrada en la oscuridad del Abisal.
const ALFA_RELLENO := 0.01
const ALFA_LINEA := 0.4
const ALFA_FLECHA := 0.35

static var _material: ShaderMaterial
static var _material_relleno: ShaderMaterial

var arm: ArmamentoNave
var _relleno_malla: MeshInstance3D
var _lineas_malla: MeshInstance3D


## Enseña u oculta los arcos de la nave de `arm_`. Se construyen la primera vez.
## Sin `detalle`, solo el relleno: con varias naves elegidas, las líneas de cada
## torreta se enredan y basta con la zona que cubren entre todas.
static func mostrar(arm_: ArmamentoNave, ver: bool, detalle := true) -> void:
	if arm_ == null or not is_instance_valid(arm_.nave):
		return
	var a := arm_.nave.get_node_or_null(NodePath(NOMBRE)) as ArcosTiro
	if a == null:
		if not ver:
			return
		a = ArcosTiro.new()
		a.name = NOMBRE
		a.arm = arm_
		arm_.nave.add_child(a)
		a._construir()
	a.visible = ver
	if a._lineas_malla:
		a._lineas_malla.visible = detalle
	# Sin líneas, la flecha de los tubos tampoco; si no hay relleno, nada.
	if not detalle and a._relleno_malla == null:
		a.visible = false


static func esta_visible(arm_: ArmamentoNave) -> bool:
	if arm_ == null or not is_instance_valid(arm_.nave):
		return false
	var a := arm_.nave.get_node_or_null(NodePath(NOMBRE)) as ArcosTiro
	return a != null and a.visible


func _ready() -> void:
	top_level = true


func _process(_delta: float) -> void:
	if not visible:
		return
	global_transform = _marco_nave()
	# Misma luz en cualquier escena: se descuenta la exposición del entorno.
	var exposicion := 1.0
	var cam := get_viewport().get_camera_3d()
	var env: Environment = cam.environment if cam and cam.environment else null
	if env == null and get_world_3d():
		env = get_world_3d().environment
	if env:
		exposicion = maxf(env.tonemap_exposure, 0.05)
	_mat().set_shader_parameter("atenuacion", 1.0 / exposicion)
	_mat_relleno().set_shader_parameter("atenuacion", 1.0 / exposicion)


## Posición de la nave con solo su rumbo (sin cabeceo ni balanceo).
func _marco_nave() -> Transform3D:
	var proa := -arm.nave.global_basis.z
	proa.y = 0.0
	if proa.length() < 0.001:
		proa = Vector3.FORWARD
	return Transform3D(Basis.looking_at(proa.normalized(), Vector3.UP), arm.nave.global_position)


func _construir() -> void:
	top_level = true
	var marco := _marco_nave()
	global_transform = marco
	var inv := marco.affine_inverse()
	# Plano justo bajo el casco, para no cortar la nave por las torretas.
	var altura := arm.caja.position.y - 0.5
	var color := COLOR_PROPIO if arm.bando == 0 else COLOR_ENEMIGO
	var arcos: Array = []
	for t in arm.torretas:
		var o := _origen(inv, t.anc, altura)
		arcos.append([o[0], o[1], deg_to_rad(clampf(t.arco, 0.0, 360.0)), float(t.arma.alcance_max)])
	var fijas: Array[Dictionary] = arm.tubos.duplicate()
	if not arm._aliento.is_empty():
		fijas.append(arm._aliento)
	if arcos.is_empty() and fijas.is_empty():
		return
	if not arcos.is_empty():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_relleno(st, arcos, altura, color)
		_relleno_malla = _instancia("Relleno", st.commit(), _mat_relleno())
	var sl := SurfaceTool.new()
	sl.begin(Mesh.PRIMITIVE_LINES)
	for a in arcos:
		_borde(sl, a, Color(color, ALFA_LINEA))
	_flechas(sl, inv, fijas, altura, Color(color.lerp(Color.WHITE, 0.25), ALFA_FLECHA))
	_lineas_malla = _instancia("Lineas", sl.commit(), _mat())


func _instancia(nombre: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = nombre
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 16384.0
	m.set_instance_shader_parameter("radio_nave", arm.radio_en_planta())
	add_child(m)
	return m


static func _mat() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://nucleo/combate/arcos_tiro.gdshader")
	return _material


static func _mat_relleno() -> ShaderMaterial:
	if _material_relleno == null:
		_material_relleno = ShaderMaterial.new()
		_material_relleno.shader = preload("res://nucleo/combate/arcos_tiro_relleno.gdshader")
	return _material_relleno


## Punto (a la altura del plano) y frente plano del anclaje, en el marco.
static func _origen(inv: Transform3D, anc: Node3D, altura: float) -> Array:
	var p: Vector3 = inv * anc.global_position
	p.y = altura
	var f: Vector3 = inv.basis * -anc.global_basis.z
	f.y = 0.0
	f = f.normalized() if f.length() > 0.001 else Vector3.FORWARD
	return [p, f]


## Hasta dónde llega, desde el centro de la nave y en la dirección `d`, alguna
## torreta. 0 si ninguna cubre esa dirección.
static func _alcance_en(arcos: Array, d: Vector3) -> float:
	var mejor := 0.0
	for a in arcos:
		var p: Vector3 = a[0]
		var f: Vector3 = a[1]
		var r: float = a[3]
		var p2 := Vector2(p.x, p.z)
		var d2 := Vector2(d.x, d.z)
		# Corte del rayo desde el centro con el círculo del alcance de la torreta.
		var b := d2.dot(p2)
		var disc := b * b - (p2.length_squared() - r * r)
		if disc < 0.0:
			continue
		var t := b + sqrt(disc)
		if t <= mejor:
			continue
		# El punto del borde tiene que caer dentro del arco de la torreta.
		var hacia := d * t - Vector3(p.x, 0.0, p.z)
		hacia.y = 0.0
		if a[2] < deg_to_rad(359.0) and f.angle_to(hacia) > a[2] * 0.5:
			continue
		mejor = t
	return mejor


## Un solo relleno: la zona que cubre alguna torreta, de un tono parejo.
static func _relleno(st: SurfaceTool, arcos: Array, altura: float, color: Color) -> void:
	var tramos := int(360.0 / PASO_GRADOS)
	var c := Vector3(0.0, altura, 0.0)
	var col_c := Color(color, ALFA_RELLENO)
	var col_m := col_c
	var col_b := col_c
	# Direcciones cada PASO_GRADOS y, además, las de las esquinas de cada arco
	# (un pelo por dentro), para que el relleno llegue a los bordes rectos.
	var angulos: Array[float] = []
	for i in tramos:
		angulos.append(TAU * i / tramos)
	for a in arcos:
		if a[2] >= deg_to_rad(359.0):
			continue
		var p: Vector3 = a[0]
		for lado in [-1.0, 1.0]:
			var esquina: Vector3 = p + (a[1] as Vector3).rotated(Vector3.UP, (a[2] * 0.5 - 0.0005) * lado) * a[3]
			angulos.append(fposmod(Vector3.FORWARD.signed_angle_to(Vector3(esquina.x, 0.0, esquina.z), Vector3.UP), TAU))
	angulos.sort()
	var dirs: Array[Vector3] = []
	var radios: Array[float] = []
	for ang in angulos:
		var d := Vector3.FORWARD.rotated(Vector3.UP, ang)
		dirs.append(d)
		radios.append(_alcance_en(arcos, d))
	tramos = angulos.size()
	for i in tramos:
		var j := (i + 1) % tramos
		if radios[i] <= 0.0 or radios[j] <= 0.0:
			continue
		var p0 := c + dirs[i] * radios[i]
		var p1 := c + dirs[j] * radios[j]
		# Centro, medio y borde (un solo tono; tres triángulos por tramo).
		var m0 := c + dirs[i] * radios[i] * 0.6
		var m1 := c + dirs[j] * radios[j] * 0.6
		_tri(st, c, col_c, m0, col_m, m1, col_m)
		_tri(st, m0, col_m, p0, col_b, p1, col_b)
		_tri(st, m0, col_m, p1, col_b, m1, col_m)


## Borde de un abanico: las dos rectas (hasta dónde gira) y la curva del alcance.
static func _borde(st: SurfaceTool, a: Array, col: Color) -> void:
	var c: Vector3 = a[0]
	var frente: Vector3 = a[1]
	var arco: float = a[2]
	var r: float = a[3]
	var tramos := maxi(int(ceil(rad_to_deg(arco) / PASO_GRADOS)), 1)
	for i in tramos:
		var d0 := frente.rotated(Vector3.UP, -arco * 0.5 + arco * i / tramos)
		var d1 := frente.rotated(Vector3.UP, -arco * 0.5 + arco * (i + 1) / tramos)
		_linea(st, c + d0 * r, c + d1 * r, col)
	if arco >= deg_to_rad(359.0):
		return
	for lado in [-1.0, 1.0]:
		_linea(st, c, c + frente.rotated(Vector3.UP, arco * 0.5 * lado) * r, col)


## Armas fijas: una flecha por cada dirección y alcance (los tubos gemelos
## comparten la suya), desde el medio de sus anclajes.
static func _flechas(st: SurfaceTool, inv: Transform3D, fijas: Array[Dictionary], altura: float, col: Color) -> void:
	var grupos := {}
	for t in fijas:
		var o := _origen(inv, t.anc, altura)
		var f: Vector3 = o[1]
		var clave := "%d_%d" % [roundi(rad_to_deg(atan2(f.x, f.z)) / 5.0), roundi(t.arma.alcance_max)]
		if not grupos.has(clave):
			grupos[clave] = [Vector3.ZERO, f, float(t.arma.alcance_max), 0]
		grupos[clave][0] += o[0]
		grupos[clave][3] += 1
	for g in grupos.values():
		var c: Vector3 = g[0] / g[3]
		var d: Vector3 = g[1]
		var r: float = g[2]
		var punta := c + d * r
		var lado := d.cross(Vector3.UP).normalized()
		var tam := maxf(r * 0.03, 8.0)
		_linea(st, c, punta, col)
		_linea(st, punta, punta - d * tam + lado * tam * 0.5, col)
		_linea(st, punta, punta - d * tam - lado * tam * 0.5, col)


static func _linea(st: SurfaceTool, a: Vector3, b: Vector3, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(b)


static func _tri(st: SurfaceTool, a: Vector3, ca: Color, b: Vector3, cb: Color, c: Vector3, cc: Color) -> void:
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)
