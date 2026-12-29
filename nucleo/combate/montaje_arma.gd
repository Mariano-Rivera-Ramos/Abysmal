## Un arma puesta en su anclaje: qué arma es, dónde va y la pieza del modelo que gira.
## Los tubos de torpedos son esto tal cual; lo demás lo añaden TorretaNave,
## AntiproximidadNave y SuperarmaNave.
class_name MontajeArma
extends RefCounted

var arm: ArmamentoNave
var arma: ArmaDef
var anc: Node3D
## La pieza mov_ del modelo (null si no gira) y cómo está en reposo.
var pieza: Node3D
var reposo := Basis()
var arco := 360.0
## Segundos hasta que pueda volver a disparar.
var espera := 0.0


func _init(arm_: ArmamentoNave, arma_: ArmaDef, anc_: Node3D, pieza_: Node3D, arco_: float) -> void:
	arm = arm_
	arma = arma_
	anc = anc_
	pieza = pieza_
	arco = arco_
	if pieza:
		reposo = pieza.transform.basis


## ¿Tiene ese punto dentro de su arco, visto desde arriba?
func en_arco(punto: Vector3) -> bool:
	if arco >= 359.0:
		return true
	var frente := -anc.global_basis.z
	var hacia := punto - anc.global_position
	frente.y = 0.0
	hacia.y = 0.0
	if hacia.length() < 0.01:
		return true
	return rad_to_deg(frente.angle_to(hacia)) <= arco * 0.5


## Gira la pieza hacia `punto` (o a su reposo si es null). `por_anclaje` corrige
## piezas cuyos cañones no miran a -Z (la antiproximidad mira al costado).
## Devuelve los grados que le faltan.
func apuntar(punto, grados_s: float, delta: float, por_anclaje := false) -> float:
	if pieza == null:
		return 0.0
	var padre := pieza.get_parent() as Node3D
	var actual := pieza.transform.basis.get_rotation_quaternion()
	var deseada: Quaternion
	if punto == null:
		deseada = reposo.get_rotation_quaternion()
	else:
		var dir: Vector3 = (punto as Vector3) - pieza.global_position
		var dir_local := padre.global_basis.inverse() * dir if padre else dir
		if dir_local.length() < 0.001:
			return 0.0
		var mirar := Basis.looking_at(dir_local.normalized(), Vector3.UP)
		if por_anclaje:
			# Los cañones apuntan al frente del anclaje cuando la pieza está en reposo.
			var giro_anc := anc.transform.basis.get_rotation_quaternion()
			mirar = mirar * Basis(reposo.get_rotation_quaternion().inverse() * giro_anc).inverse()
		deseada = mirar.get_rotation_quaternion()
	var ang := actual.angle_to(deseada)
	var paso := deg_to_rad(grados_s) * delta
	var nueva := actual.slerp(deseada, 1.0 if ang <= paso else paso / ang)
	pieza.transform.basis = Basis(nueva).scaled(pieza.transform.basis.get_scale())
	return rad_to_deg(maxf(ang - paso, 0.0))


## `dir` desviada al azar hasta `grados`.
static func dispersar(dir: Vector3, grados: float) -> Vector3:
	if grados <= 0.0:
		return dir
	var eje := dir.cross(Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT).normalized()
	dir = dir.rotated(eje, deg_to_rad(randf_range(-grados, grados)))
	return dir.rotated(Vector3.UP, deg_to_rad(randf_range(-grados, grados))).normalized()
