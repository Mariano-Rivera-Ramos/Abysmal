## Torpedo: sale recto de un tubo fijo de proa. No lleva luz; se le ve solo
## por su estela de burbujas cuando algo la ilumina, y se le oye.
## La antiproximidad del blanco puede derribarlo a medio camino.
##
## Los guiados (ProyectilDef.guiado = POR_SONIDO) giran hacia la nave enemiga que
## suene más cerca por delante. Si calla, siguen hasta donde la oyeron por última
## vez y desde ahí van rectos.
class_name Torpedo
extends Node3D

signal impacto(nave: Node3D, punto: Vector3, distancia: float)
## Detonó contra la roca del mapa en `punto`.
signal contra_roca(punto: Vector3, distancia: float)

const GRUPO := &"torpedos"
## Torpedo guiado: grados por segundo que gira, metros a los que oye, medio
## ángulo del cono en que escucha y segundos entre una escucha y la siguiente.
const GIRO_GUIADO := 25.0
const ESCUCHA_GUIADO := 400.0
const CONO_GUIADO := 60.0
const CADA_GUIADO := 0.25

var arma: ArmaDef
var direccion := Vector3.FORWARD
var color := Color(1.0, 0.45, 0.15)
var bando := 0
var tirador: Node3D
## Antiproximidades que ya han tirado contra este torpedo.
var tiradas := {}

var _recorrido := 0.0
var _derribo_nave: Node3D
var _derribo_distancia := -1.0
var _estela: CPUParticles3D
var _helice: Node3D
var _acabado := false
## Último sitio donde oyó al blanco (Vector3.INF = no oye a nadie).
var _rastro := Vector3.INF
var _t_guiado := 0.0


func _ready() -> void:
	add_to_group(GRUPO)
	RejillaEspacial.entrar(self, RejillaEspacial.Capa.TORPEDO, 2.0)
	look_at(global_position + direccion, Vector3.UP)
	var p := arma.proyectil
	var cuerpo := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = p.grosor * 0.5
	c.height = p.grosor * 9.0
	cuerpo.mesh = c
	cuerpo.rotation_degrees.x = -90.0
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.13, 0.1, 0.08)
	metal.metallic = 0.85
	metal.roughness = 0.45
	cuerpo.material_override = metal
	add_child(cuerpo)
	# Hélice de bronce en la cola.
	_helice = Node3D.new()
	_helice.position.z = p.grosor * 4.6
	add_child(_helice)
	var bronce := StandardMaterial3D.new()
	bronce.albedo_color = Color(0.45, 0.28, 0.12)
	bronce.metallic = 1.0
	bronce.roughness = 0.35
	for k in 3:
		var pala := MeshInstance3D.new()
		var caja := BoxMesh.new()
		caja.size = Vector3(p.grosor * 0.18, p.grosor * 1.1, p.grosor * 0.12)
		pala.mesh = caja
		pala.material_override = bronce
		pala.rotation.z = k * TAU / 3.0
		pala.position = Vector3(0, p.grosor * 0.45, 0).rotated(Vector3.BACK, k * TAU / 3.0)
		_helice.add_child(pala)
	# Estela fría: no brilla.
	var vida := 4.0
	# Agua teñida del color de bando: solo se nota si algo la alumbra.
	_estela = EfectosArmas.burbujas(int(p.burbujas_por_metro * p.velocidad * vida), vida, p.grosor * 0.8, Color.BLACK, bando)
	_estela.position.z = p.grosor * 5.0
	_estela.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_estela.emission_sphere_radius = p.grosor * 0.4
	_estela.direction = Vector3.BACK
	_estela.spread = 25.0
	_estela.initial_velocity_min = p.grosor * 2.0
	_estela.initial_velocity_max = p.grosor * 6.0
	add_child(_estela)
	_estela.emitting = true


func _physics_process(delta: float) -> void:
	if _acabado:
		return
	_helice.rotate_z(delta * 30.0)
	if arma.proyectil.guiado == Tipos.Guiado.POR_SONIDO:
		_guiar(delta)
	var paso := arma.proyectil.velocidad * delta
	var a := global_position
	var b := a + direccion * paso
	var golpe := ArmamentoNave.choque_segmento(get_tree(), a, b, tirador if is_instance_valid(tirador) else null, bando)
	if not golpe.is_empty():
		global_position = golpe.punto
		_recorrido += a.distance_to(golpe.punto)
		_detonar(ExplosionDef.Detonacion.CONTACTO, golpe.punto, golpe.get("normal", -direccion))
		impacto.emit(golpe.nave, golpe.punto, _recorrido)
		_terminar()
		return
	# Contra la roca detona por contacto: la explosión se ve y se oye igual.
	var en_roca = RocaBatalla.corte_proyectil(a, b, _recorrido)
	if en_roca != null:
		global_position = en_roca
		_recorrido += a.distance_to(en_roca)
		_detonar(ExplosionDef.Detonacion.CONTACTO, en_roca, -direccion)
		RocaBatalla.morder(en_roca, arma)
		contra_roca.emit(en_roca, _recorrido)
		_terminar()
		return
	global_position = b
	_recorrido += paso
	if _derribo_nave and is_instance_valid(_derribo_nave):
		if global_position.distance_to(_derribo_nave.global_position) <= _derribo_distancia:
			_detonar(ExplosionDef.Detonacion.DERRIBO, global_position, Vector3.UP, 1000.0)
			var defensor := ArmamentoNave.de(_derribo_nave)
			if defensor:
				defensor.torpedos_derribados += 1
			_terminar()
			return
	if _recorrido >= arma.alcance_max:
		# Sin combustible: se apaga y la estela se deshace.
		_terminar()


func _guiar(delta: float) -> void:
	_t_guiado -= delta
	if _t_guiado <= 0.0:
		_t_guiado = CADA_GUIADO
		_escuchar()
	if _rastro == Vector3.INF:
		return
	var hacia := _rastro - global_position
	hacia.y = 0.0
	if hacia.length() < 5.0 or direccion.dot(hacia) <= 0.0:
		_rastro = Vector3.INF
		return
	var paso := deg_to_rad(GIRO_GUIADO) * delta
	direccion = direccion.rotated(Vector3.UP, clampf(direccion.signed_angle_to(hacia, Vector3.UP), -paso, paso)).normalized()
	look_at(global_position + direccion, Vector3.UP)


func _escuchar() -> void:
	var mejor_d := INF
	for n in RejillaEspacial.cerca(global_position, ESCUCHA_GUIADO, RejillaEspacial.Capa.NAVE):
		var arm := ArmamentoNave.de(n)
		if arm == null or arm.bando == bando or arm.esta_hundida or not Percepcion.suena(arm.nave):
			continue
		var centro := arm.centro_global()
		var hacia := centro - global_position
		hacia.y = 0.0
		if hacia.length() < mejor_d and rad_to_deg(direccion.angle_to(hacia)) <= CONO_GUIADO:
			mejor_d = hacia.length()
			_rastro = centro


## La antiproximidad acertó: estallará al llegar a `distancia` de `nave`.
func programar_derribo(nave: Node3D, distancia: float) -> void:
	if _derribo_distancia < 0.0 or distancia > _derribo_distancia:
		_derribo_nave = nave
		_derribo_distancia = distancia


## Una Apagavelas lo deja sin motor: se pierde sin estallar.
func apagar() -> void:
	if not _acabado:
		_terminar()


func velocidad() -> Vector3:
	return direccion * arma.proyectil.velocidad


func _detonar(tipo: ExplosionDef.Detonacion, punto: Vector3, normal: Vector3, distancia_casco := -1.0) -> void:
	GeneradorExplosiones.detonar(get_parent(), punto, GeneradorExplosiones.receta_arma(arma, tipo), 1.0, color, normal, distancia_casco)


func _terminar() -> void:
	_acabado = true
	remove_from_group(GRUPO)
	_estela.reparent(get_parent())
	EfectosArmas.soltar_y_borrar(_estela, _estela.lifetime + 0.2)
	queue_free()
