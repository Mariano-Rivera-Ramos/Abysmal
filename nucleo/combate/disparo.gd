## Un proyectil rápido: pulso de láser de una torreta o metralla de la
## antiproximidad. Viaja en parábola (o en línea recta si su proyectil no
## tiene `arco_grados`), deja su trazo de burbujas y, si cruza el casco de una
## nave, estalla y avisa con `impacto`. La roca del mapa lo para (RocaBatalla)
## y avisa con `contra_roca`. Si falla, sigue cayendo hasta el suelo, estalla
## allí y lo alumbra (también avisa con `contra_roca`).
class_name DisparoArma
extends Node3D

signal impacto(nave: Node3D, punto: Vector3, distancia: float)
## Chocó contra la roca del mapa en `punto`.
signal contra_roca(punto: Vector3, distancia: float)
## Le saltó la espoleta en mitad del agua, en `punto`.
signal a_tiempo(punto: Vector3, distancia: float)

var arma: ArmaDef
var direccion := Vector3.FORWARD
var color := Color(1.0, 0.3, 0.1)
var bando := 0
var tirador: Node3D
## Solo se ve (metralla contra torpedos): no busca cascos.
var solo_visual := false
## Segundos de vuelo a los que estalla solo. INF = sin espoleta.
var espoleta := INF

## Sin mapa (polígono de tiro) no hay suelo: el disparo que falla se apaga al
## caer estos metros por debajo de la boca.
const CAIDA_SIN_SUELO := 80.0
## Por si acaso: el disparo nunca recorre más de este múltiplo de su alcance.
const RECORRIDO_MAX := 3.0

var _origen := Vector3.ZERO
var _velocidad := Vector3.ZERO
var _gravedad := 0.0
## Ya ha estado por encima del suelo (una boca que nace bajo el relieve no
## estalla en el sitio).
var _sobre_suelo := false
## La boca se guarda en el primer fotograma de física: quien lanza el disparo
## lo coloca después de añadirlo al árbol, así que en _ready aún no está allí.
var _origen_listo := false

var _recorrido := 0.0
var _t := 0.0
var _burbujas: GPUParticles3D
var _trazo: MeshInstance3D
var _luz: OmniLight3D
var _acabado := false


func _ready() -> void:
	var p := arma.proyectil
	_gravedad = arma.gravedad()
	_velocidad = direccion * p.velocidad
	look_at(global_position + direccion, Vector3.UP if absf(direccion.y) < 0.99 else Vector3.RIGHT)
	if p.largo_trazo > 0.0 and p.estela_luminosa:
		var c := CapsuleMesh.new()
		c.radius = p.grosor * 0.5
		c.height = p.largo_trazo
		c.radial_segments = 8
		c.rings = 2
		_trazo = EfectosArmas.malla_sin_sombra(c, EfectosArmas.material_aditivo(color.lerp(Color.WHITE, 0.25), 3.5))
		_trazo.rotation_degrees.x = -90.0
		_trazo.position.z = p.largo_trazo * 0.5
		add_child(_trazo)
		if not solo_visual:
			_luz = EfectosArmas.luz(color, p.largo_trazo * 1.2, 1.5)
			add_child(_luz)
	if p.burbujas_por_metro > 0.0:
		# El láser hierve el agua: burbujas calientes que se enfrían y suben.
		# Duran algo más que antes y se enfrían al color de bando: la línea de
		# burbujas lleva hasta el tirador y dice de qué bando es.
		var vida := 3.6
		var b := EfectosArmas.burbujas(int(p.burbujas_por_metro * p.velocidad * vida), vida, maxf(p.grosor * 1.8, 0.8), color * 0.9, bando)
		b.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		b.emission_box_extents = Vector3(p.grosor * 0.3, p.grosor * 0.3, p.largo_trazo * 0.5)
		b.position.z = p.largo_trazo * 0.5
		b.spread = 180.0
		b.initial_velocity_max = p.grosor * 1.5
		# La estela queda detrás (+Z); de ancho, lo que se curva la parábola.
		var largo := p.velocidad * vida + 40.0
		_burbujas = EfectosArmas.a_gpu(b, AABB(Vector3(-120, -120, -20), Vector3(240, 240, largo)))
		add_child(_burbujas)
		_burbujas.emitting = true


func _physics_process(delta: float) -> void:
	if _acabado:
		return
	if not _origen_listo:
		_origen = global_position
		_origen_listo = true
	# El último paso acaba justo donde salta la espoleta.
	delta = minf(delta, espoleta - _t)
	_t += delta
	var a := global_position
	# Parábola: el agua hunde el pulso. Sin gravedad, línea recta.
	var b := a + _velocidad * delta + Vector3.DOWN * (0.5 * _gravedad * delta * delta)
	_velocidad.y -= _gravedad * delta
	var paso := a.distance_to(b)
	if not solo_visual:
		var golpe := ArmamentoNave.choque_segmento(get_tree(), a, b, tirador if is_instance_valid(tirador) else null, bando)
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
	if _gravedad > 0.0 and RocaBatalla.hay_mapa():
		# El que falla cae hasta el suelo y lo alumbra al estallar.
		var en_suelo = RocaBatalla.corte_suelo(a, b) if _sobre_suelo else null
		if not _sobre_suelo:
			var h := RocaBatalla.altura_suelo(b)
			_sobre_suelo = is_nan(h) or b.y > h
		if en_suelo != null:
			global_position = en_suelo
			_recorrido += a.distance_to(en_suelo)
			_contra_roca(en_suelo, Vector3.UP)
			return
	global_position = b
	_recorrido += paso
	if _t >= espoleta:
		_estallar(b, -direccion, 0.0)
		a_tiempo.emit(b, _distancia())
		_terminar()
		return
	if _gravedad > 0.0:
		direccion = _velocidad.normalized()
		look_at(b + direccion, Vector3.UP if absf(direccion.y) < 0.99 else Vector3.RIGHT)
		var sin_suelo := not RocaBatalla.hay_mapa() and b.y < _origen.y - CAIDA_SIN_SUELO
		if sin_suelo or _recorrido >= arma.alcance_max * RECORRIDO_MAX:
			_terminar()
	elif _recorrido >= arma.alcance_max:
		_terminar()


## Distancia de tiro para la caída del daño y de la luz: de la boca al punto,
## en recto (la parábola es algo más larga que el alcance).
func _distancia() -> float:
	return _origen.distance_to(global_position)


## Estallido en `punto`, más flojo cuanto más lejos. `separacion` lo aparta de la
## superficie, en radios de la explosión, para que no se hunda en ella.
func _estallar(punto: Vector3, normal: Vector3, separacion: float, en_roca := false) -> void:
	var d := _distancia()
	var p := arma.proyectil
	if arma.dano_en_borde > 0.0:
		var receta := GeneradorExplosiones.receta_arma(arma, ExplosionDef.Detonacion.FLAK)
		GeneradorExplosiones.detonar(get_parent(), punto, receta, GeneradorExplosiones.escala_a_distancia(arma, d), color, normal)
		return
	Sonidos.tocar(self, punto, p.sonido)
	var radio_luz := arma.radio_luz_a_distancia(d)
	EfectosArmas.impacto(get_parent(), punto + normal * p.radio_explosion * separacion,
		p.radio_explosion * radio_luz / maxf(p.radio_luz_impacto, 0.001), color, radio_luz, arma.duracion_luz_a_distancia(d), normal, en_roca)


func _impactar(nave: Node3D, punto: Vector3, normal: Vector3) -> void:
	_estallar(punto, normal, 0.08)
	impacto.emit(nave, punto, _distancia())
	_terminar()


## Choca contra la roca (o el suelo, con `normal` hacia arriba): chispazo,
## vapor y luz, sin daño. La metralla de la antiproximidad solo se apaga.
func _contra_roca(punto: Vector3, normal := Vector3.ZERO) -> void:
	if normal == Vector3.ZERO:
		normal = -direccion
	if not solo_visual:
		_estallar(punto, normal, 0.3, true)
		RocaBatalla.morder(punto, arma)
	contra_roca.emit(punto, _distancia())
	_terminar()


## El pulso se apaga; sus burbujas se quedan en el agua hasta deshacerse.
func _terminar() -> void:
	_acabado = true
	if _burbujas:
		var mundo := get_parent()
		_burbujas.reparent(mundo)
		EfectosArmas.soltar_y_borrar(_burbujas, _burbujas.lifetime + 0.2)
	queue_free()
