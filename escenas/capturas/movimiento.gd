## Las capturas y medidas de prueba_movimiento.gd (las lanza con --capturas=<carpeta>).
extends RefCounted

const Escena := preload("res://escenas/prueba_movimiento.gd")

var e: Escena


func _init(escena: Escena) -> void:
	e = escena


func hacer(carpeta: String) -> void:
	e._automatico = true
	DirAccess.make_dir_recursive_absolute(carpeta)
	e._texto.visible = false
	var g := e.grupos[0]
	await e._esperar(1.0)
	if "--solo-arcos" in OS.get_cmdline_user_args():
		# Arcos de tiro: cada nave sola y todas a la vez.
		for i in e.motores.size() + 1:
			e.seleccion.assign(e.motores.slice(i, i + 1) if i < e.motores.size() else e.motores)
			e._vista(g.centro, 2200.0, -80.0)
			await e._esperar(0.3)
			await e._foto(carpeta, "arcos_%d" % (i + 1))
		e.get_tree().quit()
		return
	e._vista(g.centro, 900.0, -55.0)
	await e._esperar(0.5)
	await e._foto(carpeta, "01_escolta_quieta")
	# Marcha al este 900 m, en Escolta.
	e.seleccion = e.motores.duplicate()
	e.ordenar(g.centro + Vector3(900, 0, 0))
	await e._esperar(6.0)
	await e._foto(carpeta, "02_escolta_en_marcha")
	var r := await e._hasta_llegar(g, 240.0)
	print("Escolta 900 m al este: %.1f s, peor desorden en marcha %.0f m" % [r.x, r.y])
	await e._foto(carpeta, "03_escolta_llega")
	# Media vuelta: vuelve al oeste.
	e.ordenar(g.centro + Vector3(-600, 0, 0))
	await e._esperar(8.0)
	await e._foto(carpeta, "04_escolta_media_vuelta")
	r = await e._hasta_llegar(g, 240.0)
	print("Escolta media vuelta y 600 m: %.1f s, peor desorden %.0f m" % [r.x, r.y])
	# Cada formación, quieta y de arriba.
	var nombres := ["escolta", "cuna", "linea", "columna", "despliegue"]
	for t in 5:
		e.poner_formacion(t as FormacionFlota.Tipo)
		r = await e._hasta_llegar(g, 120.0)
		print("Cambio a %s: %.1f s" % [nombres[t], r.x])
		e._vista(g.centro, 1000.0, -80.0)
		await e._esperar(0.3)
		await e._foto(carpeta, "%02d_%s" % [5 + t, nombres[t]])
	# Cuña en marcha hacia el noreste, girando 45°.
	e.poner_formacion(FormacionFlota.Tipo.CUNA)
	await e._hasta_llegar(g, 120.0)
	e.ordenar(g.centro + Vector3(600, 0, -600))
	await e._esperar(10.0)
	e._vista(g.centro, 1000.0, -60.0)
	await e._foto(carpeta, "10_cuna_girando")
	r = await e._hasta_llegar(g, 240.0)
	print("Cuña 850 m al noreste: %.1f s, peor desorden %.0f m" % [r.x, r.y])
	# Por su cuenta: las rápidas llegan antes.
	e.en_formacion = false
	e.ordenar(g.centro + Vector3(0, 0, 700))
	await e._esperar(8.0)
	e._vista(g.centro.lerp(g.destino, 0.5), 1100.0, -60.0)
	await e._foto(carpeta, "11_libre_cada_una_por_su_cuenta")
	r = await e._hasta_llegar(g, 240.0, false)
	print("Libre 700 m al sur: %.1f s" % r.x)
	e.en_formacion = true
	# Flota de 20 en Escolta.
	e.crear_flota(20)
	g = e.grupos[0]
	e.poner_formacion(FormacionFlota.Tipo.ESCOLTA)
	await e._hasta_llegar(g, 120.0)
	e._vista(g.centro, 1500.0, -60.0)
	await e._esperar(0.3)
	await e._foto(carpeta, "12_flota_20_escolta")
	e.ordenar(g.centro + Vector3(800, 0, 300))
	await e._esperar(12.0)
	e._vista(g.centro, 1500.0, -60.0)
	await e._foto(carpeta, "13_flota_20_en_marcha")
	r = await e._hasta_llegar(g, 300.0)
	print("Flota de 20, 850 m: %.1f s, peor desorden %.0f m" % [r.x, r.y])
	# Órdenes en cola con la flota de 5: el camino de cada nave y las sombras.
	e.crear_flota(5)
	g = e.grupos[0]
	var c0 := g.centro
	e.ordenar(c0 + Vector3(700, 0, 0))
	e.ordenar(c0 + Vector3(900, 0, 600), NAN, true)
	e.ordenar(c0 + Vector3(300, 0, 900), NAN, true)
	await e._esperar(3.0)
	e._vista(c0 + Vector3(500, 0, 400), 1900.0, -75.0)
	await e._foto(carpeta, "14_cola_caminos_elegidas")
	e.seleccion.clear()
	await e._esperar(0.2)
	await e._foto(carpeta, "15_cola_sin_elegir")
	e.seleccion = e.motores.duplicate()
	r = await e._hasta_llegar(g, 400.0, false)
	print("Tres órdenes en cola: cola vacía %s, %.1f s" % [g.cola.is_empty(), r.x])
	e.get_tree().quit()
