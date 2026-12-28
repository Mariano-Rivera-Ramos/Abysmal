## Las capturas y medidas de batalla_escaramuza.gd (las lanza con --capturas=<carpeta>).
extends RefCounted

const Escena := preload("res://escenas/batalla_escaramuza.gd")

var e: Escena


func _init(escena: Escena) -> void:
	e = escena


## El mapa entero sin niebla, las dos salidas y la batalla acelerada: tu flota va
## al centro y pelea sola.
func hacer(carpeta: String) -> void:
	e._automatico = true
	Capturas.preparar(e, carpeta)
	await e._esperar(0.5)
	e.reiniciar_con_dificultad(1)
	print("Mapa %d: %d rutas, relieve en %d ms, avisos %s" % [AjustesEscaramuza.semilla, e.mapa.rutas, e.mapa.relieve.ultima_duracion_ms, e.mapa.relieve.avisos])
	e.hud.visible = false
	e.vision.activa = false
	e._luz.visible = true
	e._vista(Vector3.ZERO, e.mapa.relieve.tamano.y * 1.25, -88.0)
	await e._esperar(1.5)
	await e._foto(carpeta, "01_mapa_entero")
	e._vista(e.centro_flota(), 1500.0, -60.0)
	await e._esperar(1.0)
	await e._foto(carpeta, "02_tu_salida")
	e._vista(e.ias[0].centro(), 1500.0, -60.0)
	await e._esperar(1.0)
	await e._foto(carpeta, "03_salida_enemiga")
	e._luz.visible = false
	e.vision.activa = true
	e.hud.visible = true
	e._vista(e.centro_flota(), 1500.0, -60.0)
	await e._esperar(1.0)
	await e._foto(carpeta, "04_al_empezar")
	e.ordenar(e.salida() + Vector3(500, 0, 0), NAN, false, GrupoFlota.TODA)
	# Que disparen solas y que la batalla pueda terminar.
	e._automatico = false
	Engine.time_scale = 4.0
	var t := await e._hasta(func(): return e.ias[0].estado == IaFlota.Estado.ATACA or e.terminada, 420.0)
	Engine.time_scale = 1.0
	print("La flota enemiga %s a los %.0f s" % ["ataca" if e.ias[0].estado == IaFlota.Estado.ATACA else "NO ha atacado", t])
	for i in 2:
		await e._esperar(15.0)
		if not e.terminada:
			e._vista(e.centro_flota().lerp(e.ias[0].centro(), 0.5), 1500.0, -60.0)
			await e._esperar(0.3)
		await e._foto(carpeta, "%02d_batalla" % (5 + i))
		print("%d naves tuyas · %d enemigas · FPS %d" % [e.motores.size(), e.enemigos().size(), Engine.get_frames_per_second()])
	Engine.time_scale = 4.0
	await e._hasta(func(): return e.terminada, 420.0)
	Engine.time_scale = 1.0
	print("Resultado: ", "sin terminar" if not e.terminada else ("victoria" if e._objetivo_cumplido() else "derrota"))
	await e._esperar(1.0)
	await e._foto(carpeta, "07_final")
	e.get_tree().quit()
