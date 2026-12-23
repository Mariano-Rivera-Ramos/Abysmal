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
	m.mapa = _mapa.get_node("Relieve")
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

## Tu flota se queda quieta y se defiende sola. Imprime cuánto tarda en llegar la
## armada y cómo va la batalla.
func _capturar(carpeta: String) -> void:
	_automatico = true
	DirAccess.make_dir_recursive_absolute(carpeta)
	get_window().size = Vector2i(1920, 1080)
	await _esperar(0.5)
	crear_flota(tamano_inicial)
	reiniciar_con_dificultad(2)
	# Que disparen solas y que la batalla pueda terminar.
	_automatico = false
	_vista(_centro_flota(), 1500.0, -60.0)
	await _esperar(1.5)
	await _foto(carpeta, "01_al_empezar")
	vision.activa = false
	_vista(ias[0].centro(), 1300.0, -60.0)
	await _esperar(1.0)
	await _foto(carpeta, "02_armada_sin_niebla")
	vision.activa = true
	# La travesía, acelerada.
	Engine.time_scale = 4.0
	var t := await _hasta(func(): return ias[0].estado == IaFlota.Estado.ATACA or terminada, 420.0)
	Engine.time_scale = 1.0
	print("La armada %s a los %.0f s" % ["ataca" if ias[0].estado == IaFlota.Estado.ATACA else "NO ha atacado", t])
	for i in 4:
		await _esperar(20.0)
		if not terminada:
			_vista(_centro_flota().lerp(ias[0].centro(), 0.5), 1500.0, -60.0)
			await _esperar(0.3)
		await _foto(carpeta, "%02d_batalla" % (3 + i))
		print("%d naves tuyas · %d enemigas · daño al Crisol enemigo %.0f · FPS %d" % [motores.size(), enemigos().size(), arca.dano_recibido, Engine.get_frames_per_second()])
		if terminada:
			break
	Engine.time_scale = 4.0
	await _hasta(func(): return terminada, 300.0)
	Engine.time_scale = 1.0
	print("Resultado: ", "sin terminar" if not terminada else ("victoria" if _objetivo_cumplido() else "derrota"))
	await _esperar(1.0)
	await _foto(carpeta, "07_final")
	get_tree().quit()
