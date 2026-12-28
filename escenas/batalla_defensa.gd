## Batalla de defensa: la IA ataca y tú defiendes. El mismo mapa y la misma
## interfaz que prueba_ui_batalla.gd, pero aquí el enemigo no espera: su armada
## entera (1 Crisol, 2 Martillos y 4 Ascuas) sale del este en formación y viene
## a por la posición de tu flota (1 Crisol, 3 Martillos y 6 Ascuas).
##
## La lleva la IA estándar (nucleo/ia/), sin trampas: sabe dónde está la posición
## que defiendes (la salida de tu flota) y va hacia ella, pero a tus naves solo
## las persigue si las oye o las ve. Si no encuentra a nadie, patrulla alrededor.
## El Crisol enemigo viaja y pelea con los demás.
##
## Final: el de siempre. Victoria al hundir el Crisol enemigo, derrota al
## quedarte sin naves (biblia/juego/batallas.md#final-de-la-batalla).
##
## Teclas y botones, los de prueba_ui_batalla.gd. X para a la armada o la pone en
## marcha otra vez.
##
## Capturas: godot --path . res://escenas/batalla_defensa.tscn -- --capturas=<carpeta>
extends "res://escenas/prueba_ui_batalla.gd"

## De dónde sale la armada: aguas abiertas al otro lado de la meseta central. El
## Crisol tarda unos minutos en llegar, tiempo para preparar la defensa.
const SALIDA_ARMADA := Vector3(200, 0, -1250)
## Lo que recorre mientras no sabe dónde estás: la posición y sus alrededores.
const RONDA_ATAQUE: Array[Vector3] = [SALIDA, SALIDA + Vector3(0, 0, 350), SALIDA + Vector3(0, 0, -350), SALIDA + Vector3(400, 0, 0)]


func _ready() -> void:
	tamano_inicial = 10
	super()
	_avisar_ataque()


func reiniciar_con_dificultad(i: int) -> void:
	super(i)
	_avisar_ataque()


func _avisar_ataque() -> void:
	_avisar("Una armada enemiga viene del este hacia tu posición: defiéndela.", 8.0)


# --- Armada enemiga -------------------------------------------------------------------

func pos_arca() -> Vector3:
	return SALIDA_ARMADA


## Las naves que acompañan al Crisol enemigo.
func _disenos_armada() -> Array[DisenoNave]:
	return [MARTILLO, MARTILLO, ASCUA, ASCUA, ASCUA, ASCUA]


## Por dónde te busca.
func _ronda_ataque() -> Array[Vector3]:
	return RONDA_ATAQUE.duplicate()


## El Crisol enemigo, con el motor en marcha: aquí navega con su flota.
func _crear_arca() -> void:
	super()
	var m := MotorNave.de(arca.nave)
	m.mapa = relieve()
	m.process_mode = Node.PROCESS_MODE_INHERIT
	arca.giro_grados_s = m.giro_grados_s


func _crear_enemigas() -> void:
	_crear_oidos()
	# Al reiniciar, el Crisol que sigue a flote vuelve a la salida.
	var crisol := MotorNave.de(arca.nave)
	crisol.parar()
	crisol.velocidad = 0.0
	crisol.nave.global_position = pos_arca() + Vector3(0, PLANO, 0)
	crisol.nave.rotation.y = PI * 0.5
	var armada := _crear_ia("Armada", _disenos_armada(),
			[pos_arca()] as Array[Vector3], FormacionFlota.Tipo.ESCOLTA, 160.0, [crisol] as Array[MotorNave])
	armada.puntos = _ronda_ataque()


func _texto_victoria() -> String:
	return "Ataque rechazado: Crisol enemigo destruido"


# --- Capturas ------------------------------------------------------------------------

func _guion_capturas() -> String:
	return "res://escenas/capturas/defensa.gd"
