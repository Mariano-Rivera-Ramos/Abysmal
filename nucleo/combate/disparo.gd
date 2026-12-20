## Un proyectil rápido: pulso de láser de una torreta o metralla de la
## antiproximidad. Viaja en línea recta, deja su trazo de burbujas y, si
## cruza el casco de una nave, estalla y avisa con `impacto`. La roca del
## mapa lo para (RocaBatalla) y avisa con `contra_roca`.
class_name DisparoArma
extends Node3D

signal impacto(nave: Node3D, punto: Vector3, distancia: float)
## Chocó contra la roca del mapa en `punto`.
signal contra_roca(punto: Vector3, distancia: float)

var arma: ArmaDef
var direccion := Vector3.FORWARD
var color := Color(1.0, 0.3, 0.1)
var bando := 0
var tirador: Node3D
## Solo se ve (metralla contra torpedos): no busca cascos.
var solo_visual := false

var _recorrido := 0.0
var _burbujas: CPUParticles3D
var _trazo: MeshInstance3D
var _luz: OmniLight3D
var _acabado := false


func _ready() -> void:
	var p := arma.proyectil
	look_at(global_position + direccion, Vector3.UP if absf(direccion.y) < 0.99 else Vector3.RIGHT)
	if p.largo_trazo > 0.0 and p.estela_luminosa:
		_trazo = MeshInstance3D.new()
		var c := CapsuleMesh.new()
		c.radius = p.grosor * 0.5
		c.height = p.largo_trazo
		c.radial_segments = 8
		c.rings = 2
		_trazo.mesh = c
		_trazo.material_override = EfectosArmas.material_aditivo(color.lerp(Color.WHITE, 0.25), 3.5)
		_trazo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_trazo.rotation_degrees.x = -90.0
		_trazo.position.z = p.largo_trazo * 0.5
		add_child(_trazo)
		if not solo_visual:
			_luz = OmniLight3D.new()
			_luz.light_color = color
			_luz.omni_range = p.largo_trazo * 1.2
			_luz.light_energy = 1.5
			SistemaVision.luz_reveladora(_luz)
			add_child(_luz)
	if p.burbujas_por_metro > 0.0:
		# El láser hierve el agua: burbujas calientes que se enfrían y suben.
		# Duran algo más que antes y se enfrían al color de bando: la línea de
		# burbujas lleva hasta el tirador y dice de qué bando es.
		var vida := 3.6
		_burbujas = EfectosArmas.burbujas(int(p.burbujas_por_metro * p.velocidad * vida), vida, maxf(p.grosor * 1.8, 0.8), color * 0.9, bando)
		_burbujas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_burbujas.emission_box_extents = Vector3(p.grosor * 0.3, p.grosor * 0.3, p.largo_trazo * 0.5)
		_burbujas.position.z = p.largo_trazo * 0.5
		_burbujas.spread = 180.0
		_burbujas.initial_velocity_max = p.grosor * 1.5
		add_child(_burbujas)
		_burbujas.emitting = true


func _physics_process(delta: float) -> void:
	if _acabado:
		return
	var paso := arma.proyectil.velocidad * delta
	var a := global_position
	var b := a + direccion * paso
	if not solo_visual:
		var golpe := ArmamentoNave.choque_segmento(get_tree(), a, b, tirador, bando)
		if not golpe.is_empty():
			global_position = golpe.punto
			_recorrido += a.distance_to(golpe.punto)
			_impactar(golpe.nave, golpe.punto, golpe.get("normal", -direccion))
			return
	# La roca para el disparo: estalla contra la pared (y su luz delata igual).
	var en_roca = RocaBatalla.corte_proyectil(a, b, _recorrido)
	if en_roca != null:
		global_position = en_roca
		_recorrido += a.distance_to(en_roca)
		_contra_roca(en_roca)
		return
	global_position = b
	_recorrido += paso
	if _recorrido >= arma.alcance_max:
		_terminar()


func _impactar(nave: Node3D, punto: Vector3, normal: Vector3) -> void:
	var d := _recorrido
	var p := arma.proyectil
	var factor_radio := arma.radio_luz_a_distancia(d) / maxf(p.radio_luz_impacto, 0.001)
	# Pegado al casco: apenas separado por la normal para que no se hunda en él.
	EfectosArmas.impacto(get_parent(), punto + normal * p.radio_explosion * 0.08,
		p.radio_explosion * factor_radio, color, arma.radio_luz_a_distancia(d), arma.duracion_luz_a_distancia(d), normal)
	impacto.emit(nave, punto, d)
	_terminar()


## Choca contra la roca: chispazo y vapor, sin daño. La metralla de la
## antiproximidad solo se apaga.
func _contra_roca(punto: Vector3) -> void:
	if not solo_visual:
		var d := _recorrido
		var p := arma.proyectil
		var factor_radio := arma.radio_luz_a_distancia(d) / maxf(p.radio_luz_impacto, 0.001)
		EfectosArmas.impacto(get_parent(), punto - direccion * p.radio_explosion * 0.3,
			p.radio_explosion * factor_radio, color, arma.radio_luz_a_distancia(d), arma.duracion_luz_a_distancia(d), -direccion, true)
		RocaBatalla.morder(punto, arma)
	contra_roca.emit(punto, _recorrido)
	_terminar()


## El pulso se apaga; sus burbujas se quedan en el agua hasta deshacerse.
func _terminar() -> void:
	_acabado = true
	if _burbujas:
		var mundo := get_parent()
		_burbujas.reparent(mundo)
		EfectosArmas.soltar_y_borrar(_burbujas, _burbujas.lifetime + 0.2)
	queue_free()
