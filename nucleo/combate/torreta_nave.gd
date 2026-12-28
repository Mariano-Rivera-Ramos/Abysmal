## Una torreta: apunta al objetivo de su nave y tira andanadas escalonadas, si lo tiene en
## su arco, a su alcance y sin roca ni naves propias en medio. Las de espoleta esperan a
## tirar juntas (ArmamentoNave._tirar_en_bateria).
class_name TorretaNave
extends MontajeArma

## Con espoleta: sin blanco a tiro, aún cargando o apuntando, o lista.
enum Bateria { FUERA, PREPARANDO, LISTA }

## Grados por segundo a los que gira.
const GIRO := 70.0
## Colocarse en ángulo: grados que el blanco queda por dentro del arco.
const MARGEN_ARCO := 6.0
## Parte del radio de la explosión a la que salta la espoleta por delante del casco.
const ANTES_DEL_CASCO := 0.25

## Segundos que calla por la purga.
var purga := 0.0
## Disparos que le quedan a la andanada, y segundos hasta el siguiente.
var pendientes := 0
var _siguiente := 0.0
var bateria := Bateria.FUERA
## Lo que tardaría en llegar el disparo (con espoleta).
var vuelo := 0.0
## Punto del blanco al que tira, en el mundo.
var punto := Vector3.ZERO
var _punto_local := Vector3.ZERO
var _blanco_punto: Node3D
var _vel_blanco := Vector3.ZERO
var _brillo := 0.0
var _gemas: Array[MeshInstance3D] = []
## El anclaje en coordenadas de la nave.
var local := Transform3D()
var _t_linea := 0.0
var _objetivo_linea: Node3D
var _linea_libre := false
var _t_aliados := 0.0
var _objetivo_aliados: Node3D
var _aliados_libre := false

## Punta de los cañones de cada malla de torreta: x del cañón de fuera, y, z.
static var _puntas := {}


func _init(arm_: ArmamentoNave, arma_: ArmaDef, anc_: Node3D, pieza_: Node3D, arco_: float) -> void:
	super(arm_, arma_, anc_, pieza_, arco_)
	local = arm.nave.global_transform.affine_inverse() * anc.global_transform
	if pieza:
		_gemas = AplicadorGemas.buscar_gemas(pieza)


func paso(delta: float, a_oscuras: bool) -> void:
	espera = maxf(espera - delta, 0.0)
	_brillo = maxf(_brillo - delta * 3.0, 0.0)
	bateria = Bateria.FUERA
	if a_oscuras:
		# Se queda como estaba, con sus gemas apagadas.
		purga = maxf(purga - delta, 0.0)
		pendientes = 0
		return
	for g in _gemas:
		g.set_instance_shader_parameter("intensidad", 2.0 + _brillo * 6.0)
	if purga > 0.0:
		purga -= delta
		apuntar(null, GIRO, delta)
		return
	var en_tiro := false
	if arm.objetivo and arm.fuego_libre and pieza:
		var c := ArmamentoNave.centro_global_de(arm.objetivo)
		var d := pieza.global_position.distance_to(c)
		en_tiro = d <= arma.alcance_max and en_arco(c)
		# Con roca en medio no abren fuego solas (con forzar_fuego, sí).
		if en_tiro and not arm.forzar_fuego:
			en_tiro = _linea(pieza.global_position, c, delta)
		# Con una nave propia en la trayectoria no disparan, ni con la orden a
		# mano. En todas las dificultades, haya fuego amigo o no.
		if en_tiro:
			en_tiro = _sin_aliados(pieza.global_position, c, delta)
	if not en_tiro:
		pendientes = 0
		apuntar(null, GIRO, delta)
		return
	# El punto del casco se elige al empezar cada andanada y se guarda en
	# coordenadas del blanco: así sigue al blanco si se mueve o gira. Mientras la
	# batería espera no se cambia, o las torretas no acabarían de apuntar.
	if (pendientes == 0 and espera <= 0.0 and not arm.bateria_espera) or _blanco_punto != arm.objetivo:
		var arm_obj := ArmamentoNave.de(arm.objetivo)
		var p := arm_obj.punto_en_casco() if arm_obj else arm.objetivo.global_position
		if arma.espoleta and arm_obj:
			var antes := arma.radio_explosion_a(pieza.global_position.distance_to(p)) * ANTES_DEL_CASCO
			p = arm_obj.delante_del_casco(p, pieza.global_position, antes)
		_punto_local = arm.objetivo.global_transform.affine_inverse() * p
		_blanco_punto = arm.objetivo
	_vel_blanco = ArmamentoNave.velocidad_de(arm.objetivo)
	punto = arm.objetivo.global_transform * _punto_local
	# Apunta a donde estará el blanco cuando llegue el disparo.
	var adelantado := arma.punto_adelantado(pieza.global_position, punto, _vel_blanco)
	# En parábola el cañón se eleva: apunta por encima del blanco.
	var mira := pieza.global_position + arma.direccion_tiro(pieza.global_position, adelantado) * pieza.global_position.distance_to(adelantado)
	var alineada := apuntar(mira, GIRO, delta) < 2.0
	var lista: bool = pendientes == 0 and espera <= 0.0 and alineada
	if arma.espoleta:
		bateria = Bateria.LISTA if lista else Bateria.PREPARANDO
		vuelo = arma.segundos_de_vuelo(pieza.global_position, adelantado)
	elif lista:
		empezar_andanada(0.0)
	# La andanada sale por partes: un cañón cada `segundos_entre_disparos` (0 = todos a la vez).
	if pendientes > 0:
		_siguiente -= delta
		while pendientes > 0 and _siguiente <= 0.0:
			_siguiente += arma.segundos_entre_disparos
			var hecho: int = arma.disparos_por_andanada() - pendientes
			pendientes -= 1
			_disparar(hecho % arma.canones)


## La andanada empieza a salir dentro de `retraso` segundos.
func empezar_andanada(retraso: float) -> void:
	pendientes = arma.disparos_por_andanada()
	espera = arma.segundos_por_ciclo()
	_siguiente = retraso


## ¿Línea libre de roca de la torreta al objetivo? Se mira cuatro veces por
## segundo, no en cada fotograma.
func _linea(desde: Vector3, hasta: Vector3, delta: float) -> bool:
	_t_linea -= delta
	if _t_linea <= 0.0 or _objetivo_linea != arm.objetivo:
		_t_linea = 0.25
		_objetivo_linea = arm.objetivo
		var arm_obj := ArmamentoNave.de(arm.objetivo)
		var r := arm_obj.radio_en_planta() if arm_obj else 5.0
		_linea_libre = RocaBatalla.libre(desde, hasta, RocaBatalla.SALIDA_BOCA, r)
	return _linea_libre


## ¿Trayectoria libre de naves propias de la torreta al objetivo? Como la
## roca, se mira cuatro veces por segundo.
func _sin_aliados(desde: Vector3, hasta: Vector3, delta: float) -> bool:
	_t_aliados -= delta
	if _t_aliados <= 0.0 or _objetivo_aliados != arm.objetivo:
		_t_aliados = 0.25
		_objetivo_aliados = arm.objetivo
		_aliados_libre = arm.aliado_en_trayectoria(arma, desde, hasta) == null
	return _aliados_libre


## Hacia dónde mira su anclaje en coordenadas de la nave, visto desde arriba.
func frente() -> Vector3:
	var f := -local.basis.z
	f.y = 0.0
	return f.normalized()


## ¿Tendría `blanco` en su arco, con margen, si la nave mirara a `rumbo`?
func en_arco_a_rumbo(rumbo: float, blanco: Vector3) -> bool:
	if arco >= 359.0:
		return true
	var giro := Basis(Vector3.UP, rumbo)
	var hacia := blanco - (arm.nave.global_position + giro * local.origin)
	hacia.y = 0.0
	return rad_to_deg((giro * frente()).angle_to(hacia)) <= arco * 0.5 - MARGEN_ARCO


## Dónde acaba el cañón `c` de `canones`, en las coordenadas de la torreta. Sale de la
## malla: los cañones son lo que más se adelanta (-Z).
static func boca_local(torreta: Node3D, c: int, canones: int) -> Vector3:
	var malla := (torreta as MeshInstance3D).mesh if torreta is MeshInstance3D else null
	if malla == null:
		return Vector3(0.0, 0.0, -3.5)
	if not _puntas.has(malla):
		var morro := malla.get_aabb().position.z
		var punta := AABB()
		var primera := true
		for s in malla.get_surface_count():
			for v: Vector3 in malla.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				if v.z < morro * 0.97:
					punta = AABB(v, Vector3.ZERO) if primera else punta.expand(v)
					primera = false
		# El cañón es redondo: su radio es la mitad de lo que mide de alto.
		_puntas[malla] = Vector3(maxf(punta.end.x - punta.size.y * 0.5, 0.0), punta.get_center().y, morro)
	var p: Vector3 = _puntas[malla]
	return Vector3(lerpf(-p.x, p.x, c / (canones - 1.0)) if canones > 1 else 0.0, p.y, p.z)


## Dispara el cañón `c` de la torreta (uno de la andanada escalonada).
func _disparar(c: int) -> void:
	var r := (pieza as MeshInstance3D).get_aabb().size.x * 0.5 if pieza is MeshInstance3D else 1.0
	_brillo = 1.0
	var boca := pieza.global_transform * boca_local(pieza, c, arma.canones)
	var adelantado := arma.punto_adelantado(boca, punto, _vel_blanco)
	var dir := dispersar(arma.direccion_tiro(boca, adelantado), arma.dispersion_grados)
	arm.disparos_hechos += 1
	arm.segundos_sin_disparar = 0.0
	arm.dispara.emit(arm.objetivo)
	var d := arm.disparo(arma, boca, dir, false)
	if arma.espoleta:
		d.espoleta = maxf(arma.segundos_de_vuelo(boca, adelantado) + randf_range(-arma.error_espoleta, arma.error_espoleta), 0.0)
	EfectosArmas.fogonazo(arm.mundo(), boca, r * 0.9, arm.color().lerp(Color.WHITE, 0.3), arma.luz_fogonazo, 0.12, 3.0, dir, 6.0)
	Sonidos.tocar(arm.nave, boca, arma.proyectil.sonido_disparo)
