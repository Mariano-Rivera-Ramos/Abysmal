## Arcos de tiro de una nave, como en Total War: por cada arma principal, todo
## el abanico al que puede apuntar (no hacia dónde apunta ahora), hasta su
## alcance máximo. Lo mismo que comprueba ArmamentoNave._en_arco.
##
##   ArcosTiro.mostrar(ArmamentoNave.de(nave), true)
##
## Torretas: abanico desde su anclaje, con el borde marcado. Tubos fijos y
## Aliento: una flecha por la proa hasta su alcance (hay que girar la nave).
## La antiproximidad no sale: es defensa de cerca, no arma principal.
## Va plano (solo sigue el rumbo de la nave, no su balanceo) y no lo tapa la
## niebla del agua; la roca sí, igual que para los disparos.
class_name ArcosTiro
extends Node3D

const NOMBRE := &"ArcosTiro"
## Tuyas cian, enemigas ámbar (como las estelas).
const COLOR_PROPIO := Color(0.3, 0.9, 1.0)
const COLOR_ENEMIGO := Color(1.0, 0.62, 0.18)
## Grados por tramo del borde curvo.
const PASO_GRADOS := 2.0
## Opacidad del relleno junto a la nave y en el borde, y de las líneas.
const ALFA_CENTRO := 0.02
const ALFA_BORDE := 0.09
const ALFA_LINEA := 0.55

static var _material: StandardMaterial3D

var arm: ArmamentoNave


## Enseña u oculta los arcos de la nave de `arm_`. Se construyen la primera vez.
static func mostrar(arm_: ArmamentoNave, ver: bool) -> void:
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


static func esta_visible(arm_: ArmamentoNave) -> bool:
	if arm_ == null or not is_instance_valid(arm_.nave):
		return false
	var a := arm_.nave.get_node_or_null(NodePath(NOMBRE)) as ArcosTiro
	return a != null and a.visible


func _ready() -> void:
	top_level = true


func _process(_delta: float) -> void:
	if visible:
		global_transform = _marco_nave()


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
	var color := COLOR_PROPIO if arm.bando == 0 else COLOR_ENEMIGO
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hay := false
	for t in arm.torretas:
		_abanico(st, inv, t.anc, t.arco, t.arma.alcance_max, color)
		hay = true
	var fijas: Array[Dictionary] = arm.tubos.duplicate()
	if not arm._aliento.is_empty():
		fijas.append(arm._aliento)
	for t in fijas:
		_flecha(st, inv, t.anc, t.arma.alcance_max, color.lerp(Color.WHITE, 0.35))
		hay = true
	if not hay:
		return
	var malla := MeshInstance3D.new()
	malla.name = "Malla"
	malla.mesh = st.commit()
	malla.material_override = _mat()
	malla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	malla.extra_cull_margin = 16384.0
	add_child(malla)


static func _mat() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.vertex_color_use_as_albedo = true
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_material.disable_fog = true
		_material.disable_receive_shadows = true
		_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return _material


## Punto y frente (plano) del anclaje en el marco de los arcos.
static func _origen(inv: Transform3D, anc: Node3D) -> Array:
	var p: Vector3 = inv * anc.global_position
	var f: Vector3 = inv.basis * -anc.global_basis.z
	f.y = 0.0
	f = f.normalized() if f.length() > 0.001 else Vector3.FORWARD
	return [p, f]


static func _ancho_linea(alcance: float) -> float:
	return maxf(alcance * 0.005, 2.5)


func _abanico(st: SurfaceTool, inv: Transform3D, anc: Node3D, arco: float, alcance: float, color: Color) -> void:
	var o := _origen(inv, anc)
	var c: Vector3 = o[0]
	var frente: Vector3 = o[1]
	var arco_r := deg_to_rad(clampf(arco, 0.0, 360.0))
	var completo := arco >= 359.0
	var tramos := maxi(int(ceil(rad_to_deg(arco_r) / PASO_GRADOS)), 1)
	var ancho := _ancho_linea(alcance)
	var dentro := alcance - ancho
	var col_c := Color(color, ALFA_CENTRO)
	var col_b := Color(color, ALFA_BORDE)
	var col_l := Color(color, ALFA_LINEA)
	for i in tramos:
		var a0 := -arco_r * 0.5 + arco_r * i / tramos
		var a1 := -arco_r * 0.5 + arco_r * (i + 1) / tramos
		var d0 := frente.rotated(Vector3.UP, a0)
		var d1 := frente.rotated(Vector3.UP, a1)
		# Relleno, más tenue junto a la nave.
		_tri(st, c, col_c, c + d0 * dentro, col_b, c + d1 * dentro, col_b)
		# Borde curvo al alcance máximo.
		_quad(st, c + d0 * dentro, c + d1 * dentro, c + d1 * alcance, c + d0 * alcance, col_l)
	if completo:
		return
	# Los dos bordes rectos: hasta dónde llega a girar.
	for lado in [-1.0, 1.0]:
		var d := frente.rotated(Vector3.UP, arco_r * 0.5 * lado)
		var normal := d.cross(Vector3.UP).normalized() * ancho * 0.5
		_quad(st, c - normal, c + normal, c + d * dentro + normal, c + d * dentro - normal, col_l)


## Arma fija: una flecha por su frente hasta el alcance.
func _flecha(st: SurfaceTool, inv: Transform3D, anc: Node3D, alcance: float, color: Color) -> void:
	var o := _origen(inv, anc)
	var c: Vector3 = o[0]
	var d: Vector3 = o[1]
	var ancho := _ancho_linea(alcance)
	var lado := d.cross(Vector3.UP).normalized()
	var col := Color(color, ALFA_LINEA * 0.8)
	var punta := c + d * alcance
	var base := punta - d * ancho * 6.0
	_quad(st, c - lado * ancho * 0.4, c + lado * ancho * 0.4, base + lado * ancho * 0.4, base - lado * ancho * 0.4, col)
	_tri(st, base - lado * ancho * 2.5, col, base + lado * ancho * 2.5, col, punta, col)


static func _tri(st: SurfaceTool, a: Vector3, ca: Color, b: Vector3, cb: Color, c: Vector3, cc: Color) -> void:
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(st, a, col, b, col, c, col)
	_tri(st, a, col, c, col, d, col)
