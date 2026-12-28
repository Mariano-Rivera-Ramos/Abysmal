## Las capturas y medidas de batalla_defensa.gd (las lanza con --capturas=<carpeta>).
extends RefCounted

const Escena := preload("res://escenas/batalla_defensa.gd")

var e: Escena


func _init(escena: Escena) -> void:
	e = escena


## Tu flota se queda quieta y se defiende sola. Imprime cuánto tarda en llegar la
## armada y cómo va la batalla.
func hacer(carpeta: String) -> void:
	e._automatico = true
	Capturas.preparar(e, carpeta)
	await e._esperar(0.5)
	e.crear_flota(e.tamano_inicial)
	e.reiniciar_con_dificultad(2)
	# Que disparen solas y que la batalla pueda terminar.
	e._automatico = false
	e._vista(e.centro_flota(), 1500.0, -60.0)
	await e._esperar(1.5)
	await e._foto(carpeta, "01_al_empezar")
	e.vision.activa = false
	e._vista(e.ias[0].centro(), 1300.0, -60.0)
	await e._esperar(1.0)
	await e._foto(carpeta, "02_armada_sin_niebla")
	e.vision.activa = true
	# La travesía, acelerada.
	Engine.time_scale = 4.0
	var t := await e._hasta(func(): return e.ias[0].estado == IaFlota.Estado.ATACA or e.terminada, 420.0)
	Engine.time_scale = 1.0
	print("La armada %s a los %.0f s" % ["ataca" if e.ias[0].estado == IaFlota.Estado.ATACA else "NO ha atacado", t])
	for i in 4:
		await e._esperar(20.0)
		if not e.terminada:
			e._vista(e.centro_flota().lerp(e.ias[0].centro(), 0.5), 1500.0, -60.0)
			await e._esperar(0.3)
		await e._foto(carpeta, "%02d_batalla" % (3 + i))
		print("%d naves tuyas · %d enemigas · daño al Crisol enemigo %.0f · FPS %d" % [e.motores.size(), e.enemigos().size(), e.arca.dano_recibido, Engine.get_frames_per_second()])
		if e.terminada:
			break
	Engine.time_scale = 4.0
	await e._hasta(func(): return e.terminada, 300.0)
	Engine.time_scale = 1.0
	print("Resultado: ", "sin terminar" if not e.terminada else ("victoria" if e._objetivo_cumplido() else "derrota"))
	await e._esperar(1.0)
	await e._foto(carpeta, "07_final")
	e.get_tree().quit()
