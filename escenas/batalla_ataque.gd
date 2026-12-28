## Ataque: tú atacas y la IA defiende su Arca. En el mapa de prueba:
##   - avanzada (1 Martillo y 2 Ascuas) al oeste de la meseta central, a unos
##     750 m de la salida de tu flota
##   - armada (el Crisol y 2 Martillos) en la llanura del este, detrás de la meseta
## Las enemigas esperan quietas, sin disparar. En cuanto disparas a una (aunque
## falles), pelea su grupo entero con la IA estándar (nucleo/ia/); el otro sigue
## esperando. El Crisol no se mueve: dispara desde su sitio. X despierta a los dos
## grupos o los vuelve a dormir. Un Ascua de la avanzada lanza un ping cada
## PING_CADA segundos: así sabes que hay alguien.
##
## Empieza con 8 naves (1 Crisol, 3 Martillos y 4 Ascuas; T cambia entre 5, 8, 10 y 20).
## Se gana al hundir el Crisol enemigo. Lo común a las batallas, en base/batalla.gd.
##
## Capturas: godot --path . res://escenas/batalla_ataque.tscn -- --capturas=<carpeta>
## Añade --solo-final para hacer solo los paneles de victoria y de derrota.
## Añade --solo-bengalas para hacer solo la puntería de bengalas en cada nivel.
## Añade --solo-apuntar-aliento para hacer solo el apuntado del Aliento con dos Arcas.
## Añade --solo-ayuda para hacer solo el glosario abierto sobre la batalla.
## Añade --solo-ping para hacer solo un ping tuyo y otro del enemigo.
## Puntería contra el Martillo de la avanzada, que en esta medición patrulla en
## círculo, sin y con tiro adelantado (añade --punteria):
## godot --path . res://escenas/batalla_ataque.tscn -- --capturas=<carpeta> --punteria
extends "res://escenas/base/batalla.gd"

## La armada: detrás de la meseta central vista desde la salida de tu flota.
const POS_ARMADA := Vector3(1250, 40, -60)
## La escolta va delante del Crisol y no se aleja de su puesto más de esto (m).
const POS_ESCOLTA := POS_ARMADA + Vector3(-150, 0, 0)
const DEFENSA_ESCOLTA := 1200.0

## Martillo de la avanzada (en las mediciones patrulla: blanco en movimiento).
var martillo_enemigo: MotorNave
## Ascua de la avanzada que busca con el sonar activo y así se delata.
var ascua_ping: MotorNave
## Segundos entre sus pings, y hasta el primero.
const PING_CADA := 12.0
const PRIMER_PING := 4.0
var _t_ping := PRIMER_PING
## Impactos que ha recibido el Martillo enemigo (para las capturas).
var impactos_martillo := 0
## Daño que recibe el Martillo enemigo (para comparar andanadas).
var dano_martillo := 0.0
## Patrulla del Martillo: círculo entre la salida de la flota y el Arca.
const PATRULLA_CENTRO := Vector3(-1100, 0, -420)
const PATRULLA_RADIO := 260.0
const PATRULLA_PUNTOS := 8
var _punto_patrulla := 0
var _patrullando := false


func _vaciar() -> void:
	super()
	impactos_martillo = 0
	dano_martillo = 0.0


func pos_arca() -> Vector3:
	return POS_ARMADA


## La avanzada y la escolta del Crisol, nuevas, en su puesto y esperando.
func _crear_enemigas() -> void:
	_patrullando = false
	_crear_oidos()
	var avanzada := _crear_ia("Avanzada", [MARTILLO, ASCUA, ASCUA], [POS_ARCA] as Array[Vector3], FormacionFlota.Tipo.LINEA, 110.0)
	martillo_enemigo = enemigas[0]
	ascua_ping = enemigas[1]
	_t_ping = PRIMER_PING
	var escolta := _crear_ia("Escolta", [MARTILLO, MARTILLO], [POS_ESCOLTA] as Array[Vector3], FormacionFlota.Tipo.LINEA, 360.0)
	escolta.radio_defensa = DEFENSA_ESCOLTA
	escolta.armas_fijas = [arca]
	_dormir(avanzada)
	_dormir(escolta)


## Pone al Martillo de la avanzada a patrullar en círculo a toda máquina, sin que
## nadie responda a los disparos (para medir).
func _patrullar_martillo() -> void:
	_patrullando = true
	_dormidas.clear()
	ias[0].grupo.quitar(martillo_enemigo)
	martillo_enemigo.marcha = GrupoFlota.TODA
	var n := martillo_enemigo.nave
	n.global_position = _punto_de_patrulla(0)
	n.look_at(_punto_de_patrulla(1), Vector3.UP)
	_punto_patrulla = 1
	martillo_enemigo.ir_a(_punto_de_patrulla(1))


func _punto_de_patrulla(i: int) -> Vector3:
	var a := TAU * float(i % PATRULLA_PUNTOS) / PATRULLA_PUNTOS
	return PATRULLA_CENTRO + Vector3(cos(a), 0.0, sin(a)) * PATRULLA_RADIO + Vector3(0, PLANO, 0)


func _process(delta: float) -> void:
	super(delta)
	if _patrullando and is_instance_valid(martillo_enemigo) and martillo_enemigo.falta() < 80.0:
		_punto_patrulla += 1
		martillo_enemigo.ir_a(_punto_de_patrulla(_punto_patrulla))
	_t_ping -= delta
	if _t_ping <= 0.0:
		_t_ping = PING_CADA
		if is_instance_valid(ascua_ping):
			PingSonar.lanzar(ascua_ping.nave)


func _al_impacto(blanco: Node3D, dano: float, distancia: float, arma: String, tirador: String) -> void:
	if is_instance_valid(martillo_enemigo) and blanco == martillo_enemigo.nave:
		impactos_martillo += 1
		dano_martillo += dano
	super(blanco, dano, distancia, arma, tirador)


func _guion_capturas() -> String:
	return "res://escenas/capturas/batalla_ataque.gd"
