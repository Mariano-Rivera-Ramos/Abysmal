## Base de los medidores (medir_*.gd): la ventana sin límites de FPS, la prueba de
## ataque al Arca con la flota de 20, las explosiones de prueba y las cuentas.
## Todos aceptan --faccion=forja (de serie) o --faccion=hadal: esa facción lleva los
## dos bandos, y las explosiones de prueba son las de sus armas.
extends Node

const FUEGO := Color(1.0, 0.45, 0.2)
const TUBO := preload("res://datos/armas/forja/tubo_torpedos.tres")
## Naves en el orden de batalla_medida.gd, y la torreta doble cuyo impacto se suelta.
const FACCIONES := {
	"forja": {
		"naves": [preload("res://datos/cascos/forja/diseno_crisol.tres"), preload("res://datos/cascos/forja/diseno_martillo.tres"), preload("res://datos/cascos/forja/diseno_ascua.tres")],
		"torreta": preload("res://datos/armas/forja/torreta_doble.tres"),
		"color": FUEGO,
	},
	"hadal": {
		"naves": [preload("res://datos/cascos/hadal/diseno_tenebrario.tres"), preload("res://datos/cascos/hadal/diseno_sepulcro.tres"), preload("res://datos/cascos/hadal/diseno_vigilia.tres")],
		"torreta": preload("res://datos/armas/hadal/flak_doble.tres"),
		"color": Color(0.2, 0.13, 1.0),
	},
}
## Desde el centro del Arca; la antiproximidad cubre 112 m desde cada pieza.
const DISTANCIA_TORPEDOS := 170.0

var _e: Node
var _torreta: ArmaDef
var _color := FUEGO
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
	var nombre := "forja"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--faccion="):
			nombre = a.get_slice("=", 1)
	var faccion: Dictionary = FACCIONES[nombre]
	_torreta = faccion.torreta
	_color = faccion.color
	print("Facción: %s" % nombre)
	_e = load("res://herramientas/batalla_medida.tscn").instantiate()
	_e.naves.assign(faccion.naves)
	add_child(_e)
	ReglasPartida.actual.naves_hundibles = false  # que no se vacíe la escena a media medida
	await _espera(1.0)
	_e.crear_flota(20)
	_e.ordenes.disparo_automatico = false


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
	t.color = _color
	t.bando = 0
	_e.partida.add_child(t)
	t.global_position = ArmamentoNave.centro_global_de(_e.arca.nave) + fuera * DISTANCIA_TORPEDOS


func _cerca_del_arca(azar: RandomNumberGenerator) -> Vector3:
	return _e.POS_ARCA + Vector3(azar.randf_range(-130, 130), azar.randf_range(-15, 45), azar.randf_range(-130, 130))


## Como un torpedo (`grande`) o como el impacto de un disparo de la facción, con el
## tamaño que tengan en la versión que se mide.
func _estallido(p: Vector3, grande: bool) -> void:
	if grande:
		EfectosArmas.explosion(_e.partida, p, TUBO.proyectil.radio_explosion, _color, 120.0, 2.5)
	elif _torreta.dano_en_borde > 0.0:  # flak, como DisparoArma._estallar
		GeneradorExplosiones.detonar(_e.partida, p, GeneradorExplosiones.receta_arma(_torreta, ExplosionDef.Detonacion.FLAK), 1.0, _color)
	else:
		EfectosArmas.impacto(_e.partida, p, _torreta.proyectil.radio_explosion, _color, 60.0, 0.9)


func _p95(a: Array) -> float:
	return _percentil(a, 0.95)


func _percentil(a: Array, p: float) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	return b[int((b.size() - 1) * p)]
