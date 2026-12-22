## Hundimiento de una nave: revienta por dentro, se le apagan las gemas, cae al
## fondo inclinada soltando burbujas y se queda ahí como pecio. Ver
## biblia/tecnologia/naves.md#hundimiento.
##
## Lo empieza ArmamentoNave.recibir_dano cuando se acaban el escudo y el casco.
## Desde ese instante la nave ya no cuenta para nada: no se la detecta, no se la
## apunta, no choca ni para disparos, y sale de su formación. El nodo de la nave
## sigue en la escena (es el pecio), así que las referencias a ella valen;
## ArmamentoNave.viva(nave) dice si todavía pelea.
##
##   Hundimiento.hundir(armamento)      # a mano, sin esperar al daño
##   Hundimiento.limpiar(escena, 0)     # quita los pecios de un bando al reiniciar
##
## Sirve para cualquier modelo: solo usa la caja del casco, sus gemas y sus
## grupos de luces, así que no hay que rehacerlo al cambiar los modelos.
class_name Hundimiento
extends Node

## El casco ya descansa en el fondo.
signal posada

const GRUPO := &"pecios"
const DANADA := preload("res://datos/estados_gema/danada.tres")
const APAGADA := preload("res://datos/estados_gema/apagada.tres")
const COLOR_FUEGO := Color(1.0, 0.45, 0.15)
## Segundos que aguanta a flote mientras revienta, antes de empezar a caer.
const AGONIA := 1.2
## Metros por segundo de caída, de media.
const CAIDA := 4.0
const CAIDA_MIN_S := 6.0
const CAIDA_MAX_S := 30.0
## Segundos en los que pierde la inercia que llevaba.
const INERCIA := 1.5
## Segundos que tarda en apagarse del todo ya en el fondo.
const RESCOLDO := 7.0
const VIDA_BURBUJAS := 4.0
## Metros que cae si no hay mapa debajo.
const FONDO_SIN_MAPA := 60.0
const ENERGIA_FUEGO := 14.0

var nave: Node3D
var arm: ArmamentoNave

var _t := 0.0
var _caida_s := 8.0
var _desde := Vector3.ZERO
var _deriva := Vector3.ZERO
var _y_fin := 0.0
var _escala := Vector3.ONE
var _q_inicio := Quaternion.IDENTITY
var _q_picado := Quaternion.IDENTITY
var _q_fondo := Quaternion.IDENTITY
var _largo := 20.0
## Puntos de la quilla (coordenadas de la nave) que se apoyan en el suelo.
var _quilla: Array[Vector3] = []
var _toco := false
var _posada := false
var _t_posada := 0.0
## Segundo en el que se apaga cada gema.
var _apagones := {}
## Segundos de los estallidos que faltan, de menor a mayor.
var _estallidos: Array[float] = []
var _t_luces := 0.0
var _luz: OmniLight3D
var _burbujas: CPUParticles3D

static var _textura_polvo: GradientTexture2D


static func hundir(arm_: ArmamentoNave) -> Hundimiento:
	if arm_.esta_hundida:
		return null
	var h := Hundimiento.new()
	h.name = "Hundimiento"
	h.arm = arm_
	h.nave = arm_.nave
	var motor := MotorNave.de(arm_.nave)
	var velocidad := motor.proa() * motor.velocidad if motor else Vector3.ZERO
	h._sacar_del_combate(motor)
	arm_.nave.add_child(h)
	h._empezar(velocidad)
	return h


## Quita de `escena` los pecios de `bando` (-1 = todos).
static func limpiar(escena: Node, bando := -1) -> void:
	for n in escena.get_tree().get_nodes_in_group(GRUPO):
		var a := ArmamentoNave.de(n)
		if n.is_queued_for_deletion() or not escena.is_ancestor_of(n) or (bando >= 0 and a and a.bando != bando):
			continue
		# Otro nombre ya, para que una nave nueva pueda usar el suyo.
		n.name = "%s_borrada" % n.name
		n.queue_free()


func posada_en_el_fondo() -> bool:
	return _posada


## La nave deja de existir para los demás sistemas.
func _sacar_del_combate(motor: MotorNave) -> void:
	arm.dejar_de_combatir()
	for g in [ArmamentoNave.GRUPO, SistemaVision.GRUPO_UNIDADES, MotorNave.GRUPO]:
		if nave.is_in_group(g):
			nave.remove_from_group(g)
	nave.add_to_group(GRUPO)
	RejillaEspacial.salir(nave)
	ArcosTiro.mostrar(arm, false)
	if nave.has_meta(SistemaVision.META_LUZ_LECTURA):
		var lectura = nave.get_meta(SistemaVision.META_LUZ_LECTURA)
		if is_instance_valid(lectura):
			lectura.queue_free()
		nave.remove_meta(SistemaVision.META_LUZ_LECTURA)
	# Quien la tenga en una lista la quita ahora, con el motor todavía válido.
	arm.hundida.emit(nave)
	if motor:
		for g in nave.get_tree().get_nodes_in_group(GrupoFlota.GRUPO):
			(g as GrupoFlota).quitar(motor)
		nave.remove_meta(MotorNave.META)
		motor.set_physics_process(false)
		motor.queue_free()


func _empezar(velocidad: Vector3) -> void:
	var caja := arm.caja
	_largo = maxf(caja.size.z, 5.0)
	_desde = nave.global_position
	_escala = nave.global_basis.get_scale()
	_q_inicio = nave.global_basis.get_rotation_quaternion()
	for k in 5:
		for lado in [-0.3, 0.3]:
			_quilla.append(Vector3(caja.get_center().x + caja.size.x * lado, caja.position.y, caja.position.z + caja.size.z * k / 4.0))
	_deriva = _deriva_libre(velocidad * INERCIA)
	var lado := 1.0 if randf() < 0.5 else -1.0
	# En el fondo: sigue la pendiente y queda escorada.
	var sitio := _desde + _deriva
	var escora := Quaternion(Vector3.BACK, deg_to_rad(randf_range(8.0, 20.0)) * lado)
	_q_fondo = Quaternion(Vector3.UP, _normal_suelo(sitio)) * _q_inicio * escora
	_y_fin = minf(_apoyo(_q_fondo, sitio), _desde.y - 1.0)
	var alto := _desde.y - _y_fin
	_caida_s = clampf(alto / CAIDA, CAIDA_MIN_S, CAIDA_MAX_S)
	# Mientras cae mete la proa o la popa, tanto como le deje el fondo.
	var picado := minf(asin(clampf(alto * 0.8 / (_largo * 0.5), 0.0, 1.0)), deg_to_rad(26.0))
	picado *= -1.0 if randf() < 0.65 else 1.0
	_q_picado = _q_inicio * Quaternion(Vector3.RIGHT, picado) * Quaternion(Vector3.BACK, deg_to_rad(randf_range(12.0, 28.0)) * lado)
	for g in arm._gemas:
		AplicadorGemas.aplicar(g, arm.afinacion, DANADA)
		_apagones[g] = randf_range(0.4, AGONIA + _caida_s * 0.35)
	LucesNave.fijar(nave, LucesNave.GRUPO_TOBERAS, 0.0)
	_crear_fuego()
	_estallar(arm.centro_global(), clampf(_largo * 0.24, 6.0, 34.0), true)
	for i in clampi(int(_largo / 14.0), 3, 9):
		_estallidos.append(randf_range(0.25, AGONIA + 1.8))
	_estallidos.sort()


## Lo que avanza por inercia, sin meterse en la roca.
func _deriva_libre(total: Vector3) -> Vector3:
	total.y = 0.0
	var d := total.length()
	if d < 1.0:
		return Vector3.ZERO
	var dir := total / d
	var libre := 0.0
	while libre < d and not RocaBatalla.es_roca(_desde + dir * (libre + _largo * 0.5)):
		libre += 5.0
	return dir * minf(libre, d)


func _suelo(p: Vector3) -> float:
	var h := RocaBatalla.altura_suelo(p)
	return h if not is_nan(h) else _desde.y - FONDO_SIN_MAPA


func _normal_suelo(p: Vector3) -> Vector3:
	var proa := _q_inicio * Vector3.FORWARD * _largo * 0.35
	var costado := _q_inicio * Vector3.RIGHT * maxf(arm.caja.size.x * 0.5, 4.0)
	# Una pared al lado no es pendiente: cuenta como suelo llano.
	var centro := _suelo(p)
	var alturas: Array[float] = []
	for q: Vector3 in [p + proa, p - proa, p + costado, p - costado]:
		alturas.append(centro if RocaBatalla.es_roca(q) else _suelo(q))
	var a := proa * 2.0 + Vector3.UP * (alturas[0] - alturas[1])
	var b := costado * 2.0 + Vector3.UP * (alturas[2] - alturas[3])
	var n := b.cross(a).normalized()
	return n if n.y > 0.5 else Vector3.UP


## Altura del origen de la nave a la que, con el giro `q`, el casco toca el
## suelo (un poco hundido en el sedimento).
func _apoyo(q: Quaternion, sitio: Vector3) -> float:
	var y := -INF
	for p in _quilla:
		var w := q * (p * _escala)
		var s := _suelo(Vector3(sitio.x + w.x, 0.0, sitio.z + w.z))
		# La pared de roca de al lado no la sostiene.
		if s < _desde.y:
			y = maxf(y, s - w.y)
	if y == -INF:
		y = _suelo(sitio)
	return y - minf(arm.caja.size.y * 0.1, 3.0)


func _process(delta: float) -> void:
	paso(delta)


## Un paso de la animación (las pruebas lo llaman a mano).
func paso(delta: float) -> void:
	_t += delta
	while not _estallidos.is_empty() and _t >= _estallidos[0]:
		_estallidos.pop_front()
		_estallar(arm.punto_en_casco(), clampf(_largo * 0.24, 6.0, 34.0) * randf_range(0.3, 0.6), false)
	for g in _apagones.keys():
		if _t >= _apagones[g]:
			AplicadorGemas.aplicar(g, arm.afinacion, APAGADA)
			_apagones.erase(g)
	if not _posada:
		_caer()
	else:
		_t_posada += delta
	_luces(delta)
	if _posada and _t_posada >= RESCOLDO:
		_acabar()


func _caer() -> void:
	var k := clampf((_t - AGONIA) / _caida_s, 0.0, 1.0)
	var q: Quaternion
	if k < 0.6:
		q = _q_inicio.slerp(_q_picado, smoothstep(0.0, 0.6, k))
	else:
		q = _q_picado.slerp(_q_fondo, smoothstep(0.6, 1.0, k))
	var p := _desde + _deriva * (1.0 - exp(-_t / INERCIA))
	if k >= 1.0:
		p = _desde + _deriva
	# Arranca despacio y llega al fondo con peso.
	p.y = lerpf(_desde.y, _y_fin, pow(k, 1.5))
	# La punta que toca primero hace de apoyo y el resto cae después.
	var apoyo := _apoyo(q, p)
	if apoyo > p.y:
		p.y = minf(apoyo, _desde.y)
		if not _toco and k > 0.2:
			_toco = true
			_polvo(0.5)
	nave.global_transform = Transform3D(Basis(q) * Basis.from_scale(_escala), p)
	if k >= 1.0:
		_posada = true
		_burbujas.emitting = false
		_polvo(1.0)
		posada.emit()


## El fuego de dentro: alumbra mientras cae (y, como toda luz, abre la niebla)
## y se va apagando en el fondo.
func _luces(delta: float) -> void:
	var queda := 1.0 - _t_posada / RESCOLDO
	var parpadeo := 0.75 + 0.25 * sin(_t * 23.0) * sin(_t * 7.3 + 1.0)
	var caida := clampf(_t / (AGONIA + _caida_s), 0.0, 1.0)
	_luz.light_energy = ENERGIA_FUEGO * lerpf(1.0, 0.45, caida) * parpadeo * queda * queda
	_t_luces -= delta
	if _t_luces > 0.0:
		return
	_t_luces = 0.08
	LucesNave.fijar(nave, LucesNave.GRUPO_LUCES, randf_range(0.0, 1.2) if _t < AGONIA else 0.0)
	LucesNave.fijar(nave, LucesNave.GRUPO_BRASAS, lerpf(3.0, 1.2, caida) * queda)


## Ya no se mueve ni brilla: queda solo el casco.
func _acabar() -> void:
	LucesNave.fijar(nave, LucesNave.GRUPO_LUCES, 0.0)
	LucesNave.fijar(nave, LucesNave.GRUPO_BRASAS, 0.0)
	_luz.queue_free()
	_burbujas.queue_free()
	set_process(false)


# --- Efectos ----------------------------------------------------------------------

func _estallar(pos: Vector3, radio: float, grande: bool) -> void:
	var d := ExplosionDef.preset(ExplosionDef.Detonacion.SECUNDARIA, radio)
	d.secundarias = 0
	d.con_onda = grande
	d.duracion_luz = 2.5 if grande else 1.2
	GeneradorExplosiones.detonar(nave.get_parent(), pos, d, 1.0, arm._color(), Vector3.UP, 0.0)


func _crear_fuego() -> void:
	var caja := arm.caja
	_luz = OmniLight3D.new()
	_luz.light_color = COLOR_FUEGO
	_luz.light_energy = ENERGIA_FUEGO
	_luz.omni_range = 30.0 + _largo * 0.8
	_luz.shadow_enabled = false
	nave.add_child(_luz)
	# Por encima del casco: dentro de él no alumbraría la chapa.
	_luz.position = caja.get_center() + Vector3.UP * (caja.size.y * 0.8 + 4.0)
	SistemaVision.luz_reveladora(_luz)
	var tamano := clampf(_largo * 0.03, 0.8, 3.5)
	_burbujas = EfectosArmas.burbujas(clampi(int(_largo * 2.0), 60, 300), VIDA_BURBUJAS, tamano, COLOR_FUEGO * 0.4)
	_burbujas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_burbujas.emission_box_extents = caja.size * Vector3(0.35, 0.3, 0.4)
	_burbujas.position = caja.get_center()
	nave.add_child(_burbujas)
	_burbujas.emitting = true


## Nube de sedimento que levanta al tocar el fondo. No brilla: la alumbra el
## fuego de la nave.
func _polvo(fuerza: float) -> void:
	if _textura_polvo == null:
		var rampa := Gradient.new()
		rampa.set_color(0, Color(1, 1, 1, 1))
		rampa.set_color(1, Color(1, 1, 1, 0))
		_textura_polvo = GradientTexture2D.new()
		_textura_polvo.gradient = rampa
		_textura_polvo.fill = GradientTexture2D.FILL_RADIAL
		_textura_polvo.fill_from = Vector2(0.5, 0.5)
		_textura_polvo.fill_to = Vector2(0.5, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _textura_polvo
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.roughness = 1.0
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 3.0
	var quad := QuadMesh.new()
	quad.material = mat
	var p := CPUParticles3D.new()
	p.mesh = quad
	p.amount = maxi(int(clampf(_largo * 0.8, 24.0, 90.0) * fuerza), 8)
	p.lifetime = 7.0
	p.one_shot = true
	p.explosiveness = 0.9
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(arm.caja.size.x * 0.6, 1.0, _largo * 0.45)
	p.direction = Vector3.UP
	p.spread = 85.0
	p.gravity = Vector3.ZERO
	var v := clampf(_largo * 0.12, 4.0, 12.0)
	p.initial_velocity_min = v * 0.4
	p.initial_velocity_max = v
	p.damping_min = v * 0.35
	p.damping_max = v * 0.5
	var tamano := clampf(_largo * 0.22, 6.0, 30.0)
	p.scale_amount_min = tamano * 0.6
	p.scale_amount_max = tamano
	var rampa_color := Gradient.new()
	rampa_color.set_color(0, Color(0.42, 0.4, 0.34, 0.0))
	rampa_color.set_color(1, Color(0.3, 0.33, 0.32, 0.0))
	rampa_color.add_point(0.08, Color(0.42, 0.4, 0.34, 0.4))
	rampa_color.add_point(0.5, Color(0.34, 0.35, 0.32, 0.2))
	p.color_ramp = rampa_color
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nave.get_parent().add_child(p)
	var c := arm.centro_global()
	p.global_position = Vector3(c.x, _suelo(c) + 2.0, c.z)
	p.global_rotation.y = _q_inicio.get_euler().y
	p.emitting = true
	p.get_tree().create_timer(p.lifetime + 0.5).timeout.connect(p.queue_free)
