## Pasa los archivos `pruebas_*.gd`, uno por sistema. Uso:
## godot --headless --fixed-fps 60 --path . -s res://pruebas/ejecutar_pruebas.gd [-- --solo=movimiento,ping]
## Con --solo pasa esas funciones, sin su `_prueba_`. Cuáles pide cada cambio: herramientas/probador/plan.ps1
extends SceneTree

const BasePruebas := preload("res://pruebas/base_pruebas.gd")

## Sale al final si algo falla: quien lo lea debe buscar la causa, no callar la prueba.
const ARREGLAR_LA_RAIZ := """
CÓMO ARREGLARLO: busca la causa, no la tapes.
  1. Explica por qué falla antes de cambiar nada: qué valor sale, cuál se esperaba y quién lo calcula.
  2. Corrige ahí. Si el mismo error puede salir por otro camino, corrige la función común.
  3. No vale subir el margen, alargar la espera, quitar la comprobación ni recortar el efecto o la cantidad.
  4. Si lo que cambió es la regla del juego (biblia), cambia la prueba y dilo en el pull request."""


func _initialize() -> void:
	# Esperar un fotograma: antes, los nodos añadidos a root no están en el árbol.
	await process_frame
	# La flota guardada de quien pasa las pruebas no se lee ni se toca.
	FlotaJugador.ruta = "user://prueba_flota.json"
	AjustesBatalla.ruta = "user://prueba_ajustes.cfg"
	BasePruebas._borrar_flota_de_prueba()
	var solo := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--solo="):
			solo = a.get_slice("=", 1).split(",", false)
	var fallos := 0
	var total := 0
	var faltan := Array(solo)
	for archivo in DirAccess.get_files_at("res://pruebas"):
		if not (archivo.begins_with("pruebas_") and archivo.ends_with(".gd")):
			continue
		var guion := load("res://pruebas/" + archivo) as GDScript
		# Un archivo que no compila es un fallo, no unas pruebas menos.
		if guion == null or not guion.can_instantiate():
			print("  FALLA no se puede leer %s" % archivo)
			fallos += 1
			total += 1
			continue
		var pruebas: BasePruebas = guion.new()
		pruebas.arbol = self
		if solo.is_empty():
			await pruebas.todas()
		for nombre in solo:
			var prueba := "_prueba_" + nombre
			if not pruebas.has_method(prueba):
				continue
			faltan.erase(nombre)
			var desde := Time.get_ticks_msec()
			await pruebas.call(prueba)
			print("  %.1f s en %s" % [(Time.get_ticks_msec() - desde) / 1000.0, nombre])
		fallos += pruebas.fallos
		total += pruebas.total
	for nombre in faltan:
		print("  FALLA no existe _prueba_%s" % nombre)
		fallos += 1
		total += 1
	if total == 0:
		print("  FALLA no hay ninguna prueba en res://pruebas")
		fallos += 1
		total += 1
	BasePruebas._borrar_flota_de_prueba()
	if fallos > 0:
		print(ARREGLAR_LA_RAIZ)
	print("\n%d de %d comprobaciones pasaron." % [total - fallos, total])
	quit(1 if fallos > 0 else 0)
