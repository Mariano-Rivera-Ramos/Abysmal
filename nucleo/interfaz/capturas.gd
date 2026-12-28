## Lo común de las capturas automáticas (`-- --capturas=<carpeta>`): leer la orden,
## preparar la carpeta y la ventana, y guardar cada foto. Qué se fotografía lo decide
## cada escena.
class_name Capturas
extends RefCounted

## Tamaño de la ventana, para que las fotos de todas las escenas se puedan comparar.
const VENTANA := Vector2i(1920, 1080)


## Valor de `nombre=valor` en la línea de órdenes ("" si no está).
static func argumento(nombre: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(nombre + "="):
			return a.trim_prefix(nombre + "=")
	return ""


## Crea la carpeta y pone la ventana de `nodo` a VENTANA.
static func preparar(nodo: Node, carpeta: String) -> void:
	DirAccess.make_dir_recursive_absolute(carpeta)
	nodo.get_window().size = VENTANA


## Guarda lo que se ve como `nombre`.png, tras esperar `espera` segundos.
static func foto(nodo: Node, carpeta: String, nombre: String, espera := 0.0) -> void:
	if espera > 0.0:
		await nodo.get_tree().create_timer(espera).timeout
	await RenderingServer.frame_post_draw
	nodo.get_viewport().get_texture().get_image().save_png(carpeta.path_join(nombre + ".png"))
	print("Captura: ", nombre)
