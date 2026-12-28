## La superarma de proa de un Arca, el Aliento de Batis o la Apagavelas: la carga, con sus
## luces, el disparo y la espera. En qué paso está lo guarda ArmamentoNave.estado_aliento.
class_name SuperarmaNave
extends MontajeArma

## Adónde se quiso disparar. El disparo va recto por la proa hasta topar con algo.
var punto := Vector3.ZERO
## Segundos del paso actual.
var _t := 0.0
var _carga_luz: OmniLight3D
var _carga_chispas: CPUParticles3D
## Las gemas de la nave, de la más lejana a la boca a la más cercana: así las apaga la
## Apagavelas mientras carga.
var _gemas_hacia_boca: Array[MeshInstance3D] = []


## Empieza a cargar contra `hacia`.
func cargar(hacia: Vector3) -> void:
	arm.estado_aliento = ArmamentoNave.EstadoAliento.CARGANDO
	_t = 0.0
	punto = hacia
	var color_carga := Color(1.0, 0.45, 0.15)
	if arma is ApagavelasDef:
		color_carga = arm.color()
		_gemas_hacia_boca = arm.gemas.duplicate()
		var boca := anc.global_position
		_gemas_hacia_boca.sort_custom(func(a, b): return a.global_position.distance_squared_to(boca) > b.global_position.distance_squared_to(boca))
	_carga_luz = EfectosArmas.luz(color_carga, 60.0, 0.0)
	anc.add_child(_carga_luz)
	FocoLuz.seguir(_carga_luz, 16.0, 2.5, -arm.nave.global_basis.z.normalized() * 10.0 + Vector3.UP * 25.0, 5.0, true)
	# Chispas que la boca absorbe mientras carga.
	_carga_chispas = EfectosArmas.chispas(120, 1.2, 1.0, 0.5, color_carga)
	_carga_chispas.one_shot = false
	_carga_chispas.explosiveness = 0.0
	_carga_chispas.local_coords = true
	_carga_chispas.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	_carga_chispas.emission_sphere_radius = 14.0
	_carga_chispas.radial_accel_min = -30.0
	_carga_chispas.radial_accel_max = -20.0
	_carga_chispas.initial_velocity_min = 0.0
	_carga_chispas.initial_velocity_max = 0.0
	_carga_chispas.damping_min = 0.0
	_carga_chispas.damping_max = 0.0
	anc.add_child(_carga_chispas)
	_carga_chispas.emitting = true


## Segundos que faltan del paso actual del Aliento (carga, apagón o espera).
func segundos() -> float:
	var def: AlientoDef = arma
	match arm.estado_aliento:
		ArmamentoNave.EstadoAliento.CARGANDO:
			return def.segundos_carga - _t
		ArmamentoNave.EstadoAliento.APAGON:
			return def.segundos_apagon - _t
		ArmamentoNave.EstadoAliento.ESPERA:
			return def.segundos_espera - _t
	return 0.0


func paso(delta: float) -> void:
	var def: AlientoDef = arma
	_t += delta
	match arm.estado_aliento:
		ArmamentoNave.EstadoAliento.CARGANDO:
			var k := clampf(_t / def.segundos_carga, 0.0, 1.0)
			if def is ApagavelasDef:
				_cargar_apagavelas(k)
			else:
				_cargar_batis(k)
			if _t >= def.segundos_carga:
				disparar(def)
		ArmamentoNave.EstadoAliento.APAGON:
			if _t >= def.segundos_apagon:
				arm.estado_aliento = ArmamentoNave.EstadoAliento.ESPERA
				if not arm.sin_energia():
					arm.luces_normales()
		ArmamentoNave.EstadoAliento.ESPERA:
			if _t >= def.segundos_espera:
				arm.estado_aliento = ArmamentoNave.EstadoAliento.LISTO


## Las gemas brillan cada vez más y el metal se calienta. `k`: parte de la carga.
func _cargar_batis(k: float) -> void:
	for g in arm.gemas:
		g.set_instance_shader_parameter("intensidad", lerpf(2.0, 14.0, k * k))
		g.set_instance_shader_parameter("velocidad_pulso", lerpf(0.5, 6.0, k))
	LucesNave.fijar(arm.nave, LucesNave.GRUPO_BRASAS, lerpf(0.6, 3.0, k))
	_carga_luz.light_energy = lerpf(0.5, 16.0, k * k)
	_carga_luz.omni_range = lerpf(30.0, 160.0, k)


## Al revés que la Forja: los faroles se apagan uno a uno, de popa a proa, y su
## luz se junta en la boca.
func _cargar_apagavelas(k: float) -> void:
	var plena: float = ArmamentoNave.ESTADOS.funcionando.intensidad_emision
	for i in _gemas_hacia_boca.size():
		var queda := clampf(i + 1.0 - k * _gemas_hacia_boca.size(), 0.0, 1.0)
		_gemas_hacia_boca[i].set_instance_shader_parameter("intensidad", plena * queda)
	_carga_luz.light_energy = lerpf(0.2, 1.5, k * k)
	_carga_luz.omni_range = lerpf(20.0, 60.0, k)


func disparar(def: AlientoDef) -> void:
	quitar_carga(true)
	arm.segundos_sin_disparar = 0.0
	if def is ApagavelasDef:
		_lanzar_pulso(def)
	else:
		_lanzar_rayo(def)
	_t = 0.0
	arm.dejar_de_apuntar_proa()
	if def.segundos_apagon > 0.0:
		arm.estado_aliento = ArmamentoNave.EstadoAliento.APAGON
		arm.apagar_todo()
	else:
		arm.estado_aliento = ArmamentoNave.EstadoAliento.ESPERA
		arm.luces_normales()


func _lanzar_pulso(def: ApagavelasDef) -> void:
	var pulso := PulsoApagavelas.new()
	pulso.arma = def
	pulso.tirador = arm.nave
	pulso.bando = arm.bando
	pulso.color = arm.color()
	pulso.desde = anc.global_position
	pulso.direccion = -arm.nave.global_basis.z.normalized()
	pulso.alcanza.connect(_apagar_nave.bind(def))
	arm.mundo().add_child(pulso)


func _apagar_nave(blanco: Node3D, distancia: float, def: ApagavelasDef) -> void:
	var tocada := ArmamentoNave.de(blanco)
	tocada.apagar(def.segundos_apagado_a(distancia))
	arm.impacto.emit(blanco, 0.0, distancia, def.nombre)
	# La luz que se le escapa al casco.
	var c := EfectosArmas.chispas(40, 1.0, tocada.caja.size.x * 1.5, clampf(tocada.caja.size.z * 0.01, 0.2, 1.2), arm.color())
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = tocada.caja.size.x * 0.5
	RafagasParticulas.soltar(blanco, c)


func _lanzar_rayo(def: AlientoDef) -> void:
	# Hay que orientar toda la nave: el rayo va recto por la proa hasta topar con
	# algo. Él mismo mira con qué choca mientras avanza, como los proyectiles.
	var rayo := RayoAliento.new()
	rayo.arma = def
	rayo.tirador = arm.nave
	rayo.bando = arm.bando
	rayo.desde = anc.global_position
	rayo.direccion = -arm.nave.global_basis.z.normalized()
	rayo.choca.connect(_explosion_aliento.bind(def))
	arm.mundo().add_child(rayo)


## El rayo topó con algo en `donde`, a `distancia` metros de la boca.
func _explosion_aliento(donde: Vector3, distancia: float, def: AlientoDef) -> void:
	# Si estalla contra la pared, se lleva un buen bocado de roca.
	RocaBatalla.morder(donde, def)
	arm.danar_area(donde, distancia, def)


## `fundido`: al disparar, la luz de la boca se apaga poco a poco (el rayo se
## lleva la carga) en lugar de cortarse de golpe; las chispas dejan de salir y
## las que hay terminan su vida.
func quitar_carga(fundido := false) -> void:
	if is_instance_valid(_carga_luz):
		if fundido:
			var luz := _carga_luz
			var t := luz.create_tween()
			t.tween_property(luz, "light_energy", 0.0, 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			t.parallel().tween_property(luz, "omni_range", luz.omni_range * 0.6, 1.2)
			t.tween_callback(luz.queue_free)
		else:
			_carga_luz.queue_free()
	_carga_luz = null
	if is_instance_valid(_carga_chispas):
		if fundido:
			var c := _carga_chispas
			c.emitting = false
			c.get_tree().create_timer(c.lifetime + 0.1, false).timeout.connect(c.queue_free)
		else:
			_carga_chispas.queue_free()
	_carga_chispas = null
