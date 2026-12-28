## Las capturas y medidas de prueba_ia.gd (las lanza con --capturas=<carpeta>).
extends RefCounted

const Escena := preload("res://escenas/prueba_ia.gd")

var e: Escena


func _init(escena: Escena) -> void:
	e = escena


func hacer(carpeta: String) -> void:
	e._automatico = true
	Capturas.preparar(e, carpeta)
	await e._esperar(0.5)
	e.crear_flota(10)
	for i in [2, 0]:
		e.reiniciar_con_dificultad(i)
		print("--- ", AjustesBatalla.PERFILES[i].nombre)
		# 1. Tu flota quieta y callada: en Línea no deben saber nada de ti.
		await e._esperar(8.0)
		print("Localizadas con tu flota quieta: ", e.oidos.rastros().size())
		e._vista(e.centro_flota().lerp(e.ias[0].centro(), 0.5), 1800.0, -60.0)
		await e._esperar(0.5)
		await e._foto(carpeta, "%d_1_en_su_puesto" % i)
		# 2. Avanzas a toda máquina: te oyen, vienen y disparan.
		e.ordenar(e.centro_flota().lerp(e.ias[0].centro(), 0.5), NAN, false, GrupoFlota.TODA)
		var t := 0.0
		while t < 60.0 and e.ias[0].estado != IaFlota.Estado.ATACA:
			await e._esperar(0.5)
			t += 0.5
		print("Empieza a atacar a los %.1f s" % t)
		await e._esperar(12.0)
		e._vista(e.centro_flota().lerp(e.ias[0].centro(), 0.5), 1300.0, -55.0)
		await e._esperar(0.5)
		await e._foto(carpeta, "%d_2_atacan" % i)
		var disparos := 0
		for n in e.enemigos():
			if n != e.arca.nave:
				disparos += ArmamentoNave.de(n).disparos_hechos
		var dano := 0.0
		for m in e.motores:
			dano += ArmamentoNave.de(m.nave).dano_recibido
		print("Disparos enemigos: %d · daño a tu flota: %.0f · FPS: %d" % [disparos, dano, Engine.get_frames_per_second()])
		# 3. Sigue la batalla: se hunden naves de los dos bandos.
		await e._esperar(60.0)
		e._vista(e.centro_flota().lerp(e.ias[0].centro(), 0.5), 1300.0, -55.0)
		await e._esperar(0.5)
		await e._foto(carpeta, "%d_3_un_minuto_despues" % i)
		print("Un minuto después: %d naves tuyas y %d enemigas a flote, %d pecios" % [e.motores.size(), e.enemigos().size(), e.get_tree().get_nodes_in_group(Hundimiento.GRUPO).size()])
	e.get_tree().quit()
