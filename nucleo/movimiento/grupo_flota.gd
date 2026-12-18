## Un grupo de naves que se mueve en formación.
##
## La formación tiene un centro que avanza a la velocidad de la nave más lenta
## (un poco menos, para que todas puedan seguirla) y gira como un todo. Cada
## nave sigue su puesto. Si alguna se ha quedado lejos de su puesto, el centro
## espera: primero se forma y después se marcha.
##
## Uso:
##   var g := GrupoFlota.new()
##   add_child(g)
##   g.formar(motores, FormacionFlota.Tipo.ESCOLTA, 160.0)
##   g.mover_a(punto)            # rumbo final = dirección de la marcha
##   g.mover_a(punto, rumbo)     # rumbo final elegido (radianes, como rotation.y)
class_name GrupoFlota
extends Node

## Fracción de la velocidad de la más lenta a la que marcha la formación.
const MARCHA := 0.85
## Fracción del giro que se permite al centro, para que las de fuera lleguen.
const HOLGURA_GIRO := 0.7

## Naves del grupo, de la más grande a la más chica (puesto 1, 2, 3…).
var motores: Array[MotorNave] = []
var tipo := FormacionFlota.Tipo.ESCOLTA
var separacion := 160.0
## true: marchan juntas en formación. false: cada una va a su puesto final por
## su cuenta y a su velocidad (las rápidas llegan antes).
var en_formacion := true

var centro := Vector3.ZERO
## rotation.y de la formación.
var rumbo := 0.0
var velocidad := 0.0
var destino := Vector3.ZERO
var rumbo_final := 0.0
var moviendo := false

var _locales: Array[Vector3] = []
var _vel_max := 10.0
var _acel := 1.0
var _giro_max := 0.5
var _giro_actual := 0.0
## Segundos esperando a naves que no llegan a su puesto (por ejemplo, tapado por roca).
var _esperando := 0.0


static func ordenar_por_tamano(lista: Array[MotorNave]) -> Array[MotorNave]:
	var copia := lista.duplicate()
	copia.sort_custom(func(a: MotorNave, b: MotorNave) -> bool: return a.tamano > b.tamano)
	return copia


## Forma las naves donde están, mirando hacia donde mira la más grande.
func formar(lista: Array[MotorNave], tipo_: FormacionFlota.Tipo, separacion_: float) -> void:
	motores = ordenar_por_tamano(lista)
	tipo = tipo_
	separacion = separacion_
	_recalcular()
	if motores.is_empty():
		return
	rumbo = motores[0].nave.rotation.y
	centro = _centro_que_encaja(rumbo)
	destino = centro
	rumbo_final = rumbo
	velocidad = 0.0
	moviendo = false


## Cambia de formación sin moverse del sitio.
func cambiar(tipo_: FormacionFlota.Tipo, separacion_: float) -> void:
	tipo = tipo_
	separacion = separacion_
	_recalcular()
	if not en_formacion:
		_mandar_libres()


func mover_a(punto: Vector3, rumbo_ := NAN) -> void:
	var marcha := punto - centro
	marcha.y = 0.0
	if is_nan(rumbo_):
		rumbo_ = MotorNave.rumbo_de(marcha) if marcha.length() > 1.0 else rumbo
	destino = Vector3(punto.x, centro.y, punto.z)
	rumbo_final = rumbo_
	moviendo = true
	if not en_formacion:
		_mandar_libres()


## Puesto de cada nave en el mundo, por orden (puesto 1 primero).
func puestos_mundo(en := centro, rumbo_ := rumbo) -> Array[Vector3]:
	var lista: Array[Vector3] = []
	var b := Basis(Vector3.UP, rumbo_)
	for i in motores.size():
		var p := en + b * _locales[i]
		p.y = motores[i].nave.global_position.y
		lista.append(p)
	return lista


## Cuánto se ha alejado de su puesto la nave más desordenada (m).
func desorden() -> float:
	var peor := 0.0
	var puestos := puestos_mundo()
	for i in motores.size():
		var d := motores[i].nave.global_position - puestos[i]
		d.y = 0.0
		peor = maxf(peor, d.length())
	return peor


func quitar(m: MotorNave) -> void:
	if m in motores:
		motores.erase(m)
		_recalcular()


func _recalcular() -> void:
	motores.assign(motores.filter(func(m): return is_instance_valid(m)))
	var largos := motores.map(func(m: MotorNave) -> float: return m.largo)
	_locales = FormacionFlota.puestos(tipo, motores.size(), separacion, largos)
	_vel_max = INF
	_acel = INF
	_giro_max = INF
	for i in motores.size():
		var m := motores[i]
		_vel_max = minf(_vel_max, m.velocidad_max * MARCHA)
		_acel = minf(_acel, m.aceleracion)
		_giro_max = minf(_giro_max, deg_to_rad(m.giro_grados_s) * HOLGURA_GIRO)
		var r := Vector2(_locales[i].x, _locales[i].z).length()
		if r > 1.0:
			# Al girar la formación, las de fuera recorren más: que les alcance.
			_giro_max = minf(_giro_max, m.velocidad_max * HOLGURA_GIRO / r)
	if motores.is_empty():
		_vel_max = 0.0


## El centro que deja a cada nave lo más cerca posible de su puesto.
func _centro_que_encaja(rumbo_: float) -> Vector3:
	var b := Basis(Vector3.UP, rumbo_)
	var suma := Vector3.ZERO
	for i in motores.size():
		suma += motores[i].nave.global_position - b * _locales[i]
	suma /= maxf(motores.size(), 1)
	suma.y = 0.0
	return suma


func _mandar_libres() -> void:
	var finales := puestos_mundo(destino, rumbo_final)
	for i in motores.size():
		motores[i].ir_a(finales[i], rumbo_final)
	centro = destino
	rumbo = rumbo_final
	velocidad = 0.0
	moviendo = false


func _physics_process(delta: float) -> void:
	paso(delta)


func paso(delta: float) -> void:
	if motores.is_empty() or not en_formacion:
		return
	if motores.any(func(m): return not is_instance_valid(m)):
		_recalcular()
	var hacia := destino - centro
	hacia.y = 0.0
	var d := hacia.length()
	# Rumbo que busca la formación: el de la marcha mientras falta camino, el
	# final al llegar.
	var buscado := rumbo_final
	if moviendo and d > separacion * 0.5:
		buscado = MotorNave.rumbo_de(hacia)
	var error := wrapf(buscado - rumbo, -PI, PI)
	_giro_actual = clampf(error / maxf(delta, 0.001), -_giro_max, _giro_max)
	rumbo = wrapf(rumbo + _giro_actual * delta, -PI, PI)
	# Velocidad: esperar a las que no han llegado a su puesto, frenar al llegar
	# y no avanzar de lado mientras la formación gira hacia la marcha.
	var objetivo := 0.0
	if moviendo:
		var espera := clampf(1.0 - (desorden() - separacion * 0.3) / separacion, 0.0, 1.0)
		# Si una no puede llegar (roca en medio), a los 6 s se marcha sin ella.
		_esperando = _esperando + delta if espera < 0.3 else 0.0
		if _esperando > 6.0:
			espera = 1.0
		var de_frente := clampf(cos(error), 0.0, 1.0) if d > separacion * 0.5 else 1.0
		objetivo = minf(_vel_max, sqrt(2.0 * _acel * d)) * espera * de_frente
	velocidad = move_toward(velocidad, objetivo, _acel * delta)
	if moviendo:
		if d > 0.01:
			centro += hacia / d * minf(velocidad * delta, d)
		if d < 0.5:
			centro = destino
			velocidad = 0.0
			moviendo = false
	var vel_centro := hacia.normalized() * velocidad if d > 0.01 else Vector3.ZERO
	var b := Basis(Vector3.UP, rumbo)
	for i in motores.size():
		var r := b * _locales[i]
		var p := centro + r
		p.y = motores[i].nave.global_position.y
		# Velocidad del puesto: la del centro más la del giro (ω × r).
		var v := vel_centro + Vector3(_giro_actual * r.z, 0.0, -_giro_actual * r.x)
		motores[i].seguir(p, v, rumbo)
