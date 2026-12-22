## IA estándar de un grupo de naves: la que pelea en las guarniciones y en las
## flotas sin almirante. Sin personalidad: hace lo razonable y ya está. Ver
## biblia/juego/batallas.md#ia-estándar.
##
## Es una máquina de estados que solo conoce lo que oye y ve su bando
## (OidosBando) y da las mismas órdenes que el jugador (GrupoFlota):
##
##   PUESTO     sin noticias: patrulla sus puntos, o espera en su sitio
##   INVESTIGA  sabe de alguien pero no lo tiene a tiro: va hacia allí
##   ATACA      lo tiene a tiro: se planta a distancia de combate y dispara
##   BUSCA      perdió el rastro: mira donde lo oyó por última vez y alrededor
##
## Una guarnición (`radio_defensa` > 0) solo sale a por lo que se acerca a su
## puesto, y vuelve a él. Una flota persigue sin límite.
##
## Uso:
##   var ia := IaFlota.new()
##   ia.grupo = grupo                      # GrupoFlota ya formado
##   ia.oidos = oidos                      # OidosBando de su bando
##   ia.puntos = [a, b, c]                 # patrulla; uno solo = su puesto
##   ia.radio_defensa = 700.0              # solo guarniciones
##   ia.armas_fijas = [arca]               # naves quietas que disparan con ellas
##   add_child(ia)
class_name IaFlota
extends Node

signal estado_cambiado(estado: Estado)

enum Estado { PUESTO, INVESTIGA, ATACA, BUSCA }
const NOMBRES := ["en su puesto", "investiga", "ataca", "busca"]

## Segundos entre decisiones.
const REVISION := 0.5
## Distancia de combate, en fracción del alcance.
const ACERCARSE := 0.7
## Segundos que busca antes de rendirse.
const TIEMPO_BUSQUEDA := 45.0
## Separación de los puntos que mira alrededor del último rastro (m).
const RADIO_BUSQUEDA := 300.0
## Segundos mínimos entre dos órdenes de acercarse si el blanco no se ha movido.
const ESPERA_ORDEN := 4.0
## Una orden que tarda más que esto se da por terminada (una nave atascada no
## para a todo el grupo).
const TOPE_ORDEN := 120.0
## Lanza torpedos a menos de esta fracción de su alcance: de más lejos se
## esquivan.
const ALCANCE_TORPEDO := 0.8

var grupo: GrupoFlota
var oidos: OidosBando
var puntos: Array[Vector3] = []
## Metros alrededor de su puesto (`puntos[0]`) que defiende. 0 = sin límite.
var radio_defensa := 0.0
var armas_fijas: Array[ArmamentoNave] = []
## Apagada: ni se mueve ni dispara.
var activa := true:
	set(v):
		activa = v
		_t = 0.0  # al encenderla decide ya
		if not v:
			_alto_el_fuego()

var estado := Estado.PUESTO

var _naves: Array[MotorNave] = []
var _t := 0.0
var _punto := 0
var _en_camino := false
var _id_objetivo := 0
var _ultima_pos := Vector3.ZERO
var _ultima_vel := Vector3.ZERO
var _orden_pos := Vector3.INF
var _plantada := false
var _t_orden := 0.0
var _t_busqueda := 0.0
var _por_mirar: Array[Vector3] = []


func _ready() -> void:
	_naves.assign(grupo.motores)
	# Los grupos no piensan todos en el mismo fotograma.
	_t = randf() * REVISION


func _physics_process(delta: float) -> void:
	paso(delta)


## Un paso de simulación (las pruebas lo llaman a mano).
func paso(delta: float) -> void:
	if not activa:
		return
	_t_orden += delta
	_t_busqueda += delta
	_t -= delta
	if _t <= 0.0:
		_t = REVISION
		pensar()


## Una decisión.
func pensar() -> void:
	_naves.assign(_naves.filter(func(m): return is_instance_valid(m) and is_instance_valid(m.nave)))
	armas_fijas.assign(armas_fijas.filter(func(a): return is_instance_valid(a) and not a.esta_hundida))
	if not _naves.is_empty():
		var r := _elegir_rastro()
		if r:
			_perseguir(r)
		elif estado == Estado.INVESTIGA or estado == Estado.ATACA:
			_empezar_busqueda()
		elif estado == Estado.BUSCA:
			_buscar()
		else:
			_patrullar()
	_repartir_fuego()


func centro() -> Vector3:
	var c := Vector3.ZERO
	var n := 0
	for m in _naves:
		# Puede quedar una recién hundida hasta la próxima decisión.
		if is_instance_valid(m):
			c += m.nave.global_position
			n += 1
	return c / maxf(n, 1.0)


# --- Decidir ------------------------------------------------------------------

## El rastro que persigue el grupo: el más cercano, con preferencia por el que
## ya perseguía (para no cambiar de idea a cada momento) y por los que sabe
## dónde están ahora.
func _elegir_rastro() -> OidosBando.Rastro:
	var en := centro()
	var mejor: OidosBando.Rastro = null
	var mejor_d := INF
	for r in oidos.rastros():
		if radio_defensa > 0.0 and not puntos.is_empty() and MotorNave.distancia_plana(r.posicion, puntos[0]) > radio_defensa:
			continue
		var d := MotorNave.distancia_plana(en, r.posicion)
		if r.id == _id_objetivo:
			d *= 0.7
		if not oidos.fijo(r):
			d *= 1.5
		if d < mejor_d:
			mejor_d = d
			mejor = r
	return mejor


func _perseguir(r: OidosBando.Rastro) -> void:
	_id_objetivo = r.id
	_ultima_pos = r.posicion
	_ultima_vel = r.velocidad
	var cerca := _naves.any(func(m: MotorNave) -> bool:
		return MotorNave.distancia_plana(m.nave.global_position, r.posicion) <= _alcance_de(m))
	_cambiar(Estado.ATACA if cerca and oidos.fijo(r) else Estado.INVESTIGA)
	_acercarse(r.posicion)


## Lleva al grupo a distancia de combate de `pos`, con línea libre de roca. Si
## ya la tiene, se planta mirándolo (cada nave se coloca luego en su ángulo de tiro).
func _acercarse(pos: Vector3) -> void:
	var alcance := INF
	var lejos := 0.0
	for m in _naves:
		alcance = minf(alcance, _alcance_de(m))
		lejos = maxf(lejos, MotorNave.distancia_plana(m.nave.global_position, pos))
	var en := centro()
	var hacia := pos - en
	hacia.y = 0.0
	if hacia.length() < 1.0:
		hacia = Vector3.FORWARD
	var rumbo := MotorNave.rumbo_de(hacia)
	var se_movio := MotorNave.distancia_plana(_orden_pos, pos)
	if lejos <= alcance * 0.9 and RocaBatalla.libre(en, pos, 0.0, 20.0, 10.0):
		if not _plantada or absf(wrapf(rumbo - grupo.rumbo_final, -PI, PI)) > deg_to_rad(35.0):
			_plantada = true
			_orden_pos = pos
			_mover(grupo.centro, rumbo)
		return
	if not _plantada and se_movio <= alcance * 0.15 and (grupo.ocupado() or _t_orden < ESPERA_ORDEN):
		return
	_plantada = false
	_orden_pos = pos
	var dir := hacia.normalized()
	var destino := pos
	for f in [ACERCARSE, ACERCARSE * 0.5]:
		var p: Vector3 = pos - dir * alcance * f
		if not RocaBatalla.es_roca(p) and RocaBatalla.libre(p, pos, 0.0, 20.0, 10.0):
			destino = p
			break
	_mover(destino, rumbo)


func _empezar_busqueda() -> void:
	_cambiar(Estado.BUSCA)
	_t_busqueda = 0.0
	# Hacia donde iba: unos segundos más de su última velocidad.
	var base := _ultima_pos + (_ultima_vel * 6.0).limit_length(250.0)
	var lado := base - centro()
	lado.y = 0.0
	lado = lado.normalized() if lado.length() > 1.0 else Vector3.FORWARD
	_por_mirar = [base]
	for grados in [60.0, -60.0]:
		_por_mirar.append(base + lado.rotated(Vector3.UP, deg_to_rad(grados)) * RADIO_BUSQUEDA)
	if radio_defensa > 0.0 and not puntos.is_empty():
		for i in _por_mirar.size():
			var d := _por_mirar[i] - puntos[0]
			d.y = 0.0
			_por_mirar[i] = puntos[0] + d.limit_length(radio_defensa)
	_mover(_por_mirar.pop_front())


func _buscar() -> void:
	if _t_busqueda < TIEMPO_BUSQUEDA:
		if grupo.ocupado():
			return
		if not _por_mirar.is_empty():
			_mover(_por_mirar.pop_front())
			return
	_id_objetivo = 0
	_en_camino = false
	_cambiar(Estado.PUESTO)
	_patrullar()


func _patrullar() -> void:
	if puntos.is_empty():
		return
	if not _en_camino:
		# Recién llegado a este estado: al punto que tocaba.
		_en_camino = true
		if puntos.size() > 1 or MotorNave.distancia_plana(centro(), puntos[_punto]) > 80.0:
			_mover(puntos[_punto])
	elif puntos.size() > 1 and (not grupo.ocupado() or _t_orden > TOPE_ORDEN):
		_punto = (_punto + 1) % puntos.size()
		_mover(puntos[_punto])


func _cambiar(nuevo: Estado) -> void:
	if nuevo == estado:
		return
	# Al pasar de investigar a atacar sigue la misma aproximación.
	if nuevo == Estado.BUSCA or nuevo == Estado.PUESTO:
		_orden_pos = Vector3.INF
		_plantada = false
	estado = nuevo
	estado_cambiado.emit(nuevo)


func _mover(punto: Vector3, rumbo := NAN) -> void:
	_t_orden = 0.0
	# Las que se quedaron sin camino en la orden anterior vuelven a probar.
	if grupo.motores.size() < _naves.size():
		grupo.formar(_naves, grupo.tipo, grupo.separacion)
	grupo.mover_a(_agua(punto), rumbo, GrupoFlota.TODA)


## `p`, o el punto de agua libre más cercano a él yendo hacia el grupo.
func _agua(p: Vector3) -> Vector3:
	if not RocaBatalla.es_roca(p):
		return p
	var en := centro()
	for i in range(1, 20):
		var q := p.lerp(en, i / 20.0)
		if not RocaBatalla.es_roca(q):
			return q
	return en


# --- Disparar -----------------------------------------------------------------

## Cada nave dispara a quien tenga a tiro y sepa dónde está: primero al que
## persigue el grupo y, si no llega, al más cercano.
func _repartir_fuego() -> void:
	var fijos := oidos.rastros().filter(func(r): return oidos.fijo(r))
	for m in _naves:
		var arm := ArmamentoNave.de(m.nave)
		if arm:
			_disparar_a(arm, _blanco_para(arm, fijos))
			_torpedos(arm)
	for arm in armas_fijas:
		_disparar_a(arm, _blanco_para(arm, fijos))


func _blanco_para(arm: ArmamentoNave, fijos: Array) -> Node3D:
	var pos := arm.centro_global()
	var alcance := arm.alcance_principal()
	var candidatos: Array = []
	for r: OidosBando.Rastro in fijos:
		var d := MotorNave.distancia_plana(pos, r.posicion)
		if d <= alcance:
			candidatos.append([d * (0.5 if r.id == _id_objetivo else 1.0), r])
	candidatos.sort_custom(func(a, b): return a[0] < b[0])
	# Como mucho tres comprobaciones de roca por nave: son lo que cuesta.
	for c in candidatos.slice(0, 3):
		if arm.linea_libre_a(c[1].unidad):
			return c[1].unidad
	return null


func _disparar_a(arm: ArmamentoNave, blanco: Node3D) -> void:
	arm.objetivo = blanco
	arm.fuego_libre = blanco != null


## Suelta la salva si la proa ya mira al blanco, está cerca y no hay una nave
## propia por medio. No saca la nave de la formación para apuntar; las que se
## colocan en ángulo para disparar se ponen de proa solo mientras sueltan la salva.
func _torpedos(arm: ArmamentoNave) -> void:
	arm.proa_para_torpedos = false
	if arm.objetivo == null or arm.torpedos_listos() == 0:
		return
	var arma: ArmaDef = arm.tubos[0].arma
	var desde := arm.centro_global()
	var hasta := ArmamentoNave.centro_global_de(arm.objetivo)
	if MotorNave.distancia_plana(desde, hasta) > arma.alcance_max * ALCANCE_TORPEDO:
		return
	for n in RejillaEspacial.en_segmento(desde, hasta, 15.0, RejillaEspacial.Capa.NAVE):
		if n != arm.nave and n != arm.objetivo and SistemaVision.bando_de(n) == arm.bando:
			return
	if absf(arm.angulo_a_objetivo()) > 4.0:
		arm.proa_para_torpedos = true
		return
	arm.lanzar_torpedos()


func _alto_el_fuego() -> void:
	for m in _naves:
		if is_instance_valid(m) and ArmamentoNave.de(m.nave):
			_disparar_a(ArmamentoNave.de(m.nave), null)
	for arm in armas_fijas:
		if is_instance_valid(arm):
			_disparar_a(arm, null)


static func _alcance_de(m: MotorNave) -> float:
	var arm := ArmamentoNave.de(m.nave)
	var a := arm.alcance_principal() if arm else 0.0
	return a if a > 0.0 else 500.0
