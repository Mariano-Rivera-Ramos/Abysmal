## Base de los medidores (medir_*.gd): la ventana sin límites de FPS, la prueba de
## ataque al Arca con la flota de 20, las explosiones de prueba y las cuentas.
extends Node

const FUEGO := Color(1.0, 0.45, 0.2)
const TUBO := preload("res://datos/armas/forja/tubo_torpedos.tres")
const TORRETA := preload("res://datos/armas/forja/torreta_doble.tres")
## Dentro de los 150 m que cubre la antiproximidad.
const DISTANCIA_TORPEDOS := 170.0

var _e: Node
var _explosiones_s := 0.0
var _t_explosion := 0.0
var _torpedos_s := 0.0
var _t_torpedo := 0.0
var _lanzados := 0
var _azar := RandomNumberGenerator.new()


## 1920 x 1080 sin bordes y a todos los fotogramas que dé el equipo.
func _preparar_ventana() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	get_window().borderless = true
	get_window().size = Vector2i(1920, 1080)
	get_window().position = Vector2i.ZERO


func _montar_batalla() -> void:
	ArmamentoNave.naves_hundibles = false  # que no se vacíe la escena a media medida
	_e = load("res://escenas/prueba_ataque_arca.tscn").instantiate()
	add_child(_e)
	await _espera(1.0)
	_e.crear_flota(20)
	_e.disparo_automatico = false


func _espera(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Suelta `_explosiones_s` estallidos por segundo alrededor del Arca, mitad
## explosiones y mitad impactos.
func _lanzar_explosiones(delta: float) -> void:
	_t_explosion += delta * _explosiones_s
	while _t_explosion >= 1.0:
		_t_explosion -= 1.0
		_estallido(_cerca_del_arca(_azar), _azar.randf() < 0.5)


## Suelta `_torpedos_s` torpedos por segundo contra el Arca. La rodean para que
## tire toda su antiproximidad.
func _lanzar_torpedos(delta: float) -> void:
	_t_torpedo += delta * _torpedos_s
	while _t_torpedo >= 1.0:
		_t_torpedo -= 1.0
		_lanzar_torpedo()


## Un torpedo de la flota hacia el Arca, cada uno desde un lado distinto.
func _lanzar_torpedo() -> void:
	_lanzados += 1
	var fuera := Vector3.RIGHT.rotated(Vector3.UP, _lanzados * 2.4)
	var t := Torpedo.new()
	t.arma = TUBO
	t.direccion = -fuera
	t.color = FUEGO
	t.bando = 0
	_e.add_child(t)
	t.global_position = ArmamentoNave.centro_global_de(_e.arca.nave) + fuera * DISTANCIA_TORPEDOS


func _cerca_del_arca(azar: RandomNumberGenerator) -> Vector3:
	return _e.POS_ARCA + Vector3(azar.randf_range(-130, 130), azar.randf_range(-15, 45), azar.randf_range(-130, 130))


## Como un torpedo (`grande`) o como el impacto de un disparo, con el tamaño que
## tengan en la versión que se mide.
func _estallido(p: Vector3, grande: bool) -> void:
	if grande:
		EfectosArmas.explosion(_e, p, TUBO.proyectil.radio_explosion, FUEGO, 120.0, 2.5)
	else:
		EfectosArmas.impacto(_e, p, TORRETA.proyectil.radio_explosion, FUEGO, 60.0, 0.9)


func _p95(a: Array) -> float:
	return _percentil(a, 0.95)


func _percentil(a: Array, p: float) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	return b[int((b.size() - 1) * p)]
