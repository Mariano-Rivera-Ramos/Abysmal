## Las capturas y medidas de batalla_editor.gd (las lanza con --capturas=<carpeta>).
extends RefCounted

const Escena := preload("res://escenas/batalla_editor.gd")

var e: Escena


func _init(escena: Escena) -> void:
	e = escena


## Las naves donde se pusieron, sin niebla; luego tu flota ataca y se comprueba que las
## enemigas ni se mueven ni disparan.
func hacer(carpeta: String) -> void:
	e._automatico = true
	Capturas.preparar(e, carpeta)
	await e._esperar(0.5)
	e.reiniciar_con_dificultad(0)
	e.vision.activa = false
	await e._esperar(1.0)
	e._vista(e.centro_flota().lerp(e.arca.nave.global_position, 0.5), 1400.0, -60.0)
	await e._esperar(1.0)
	await e._foto(carpeta, "01_al_empezar")
	e._vista(e.centro_flota(), 450.0, -40.0)
	await e._esperar(1.0)
	await e._foto(carpeta, "01_de_cerca")
	e._vista(e.centro_flota().lerp(e.arca.nave.global_position, 0.5), 1400.0, -60.0)
	e.vision.activa = true
	e.ordenes.atacar(e.arca.nave, GrupoFlota.TODA)
	e._automatico = false
	await e._esperar(25.0)
	await e._foto(carpeta, "02_atacando")
	var movidas := 0
	var disparos := 0
	for i in e._rivales.size():
		if not e._objetivos[i].esta_hundida:
			movidas += int(MotorNave.distancia_plana(e._objetivos[i].nave.global_position, e._rivales[i].posicion) > 1.0)
		disparos += e._objetivos[i].disparos_hechos
	print("Enemigas movidas: %d · disparos enemigos: %d · a flote: %d de %d" % [movidas, disparos, e.enemigos().size(), e._rivales.size()])
	e.hud.pausar()
	await e._foto(carpeta, "03_pausa")
	e.get_tree().quit()
