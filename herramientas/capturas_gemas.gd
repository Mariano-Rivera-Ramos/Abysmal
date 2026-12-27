## Capturas para juzgar el tamaño y el brillo de las gemas en el juego: las seis naves
## enemigas en el mapa de batalla, a la distancia de la cámara estratégica y de cerca.
## Uso (con ventana): godot --path . res://herramientas/capturas_gemas.tscn -- --capturas=<carpeta>
##   oscuridad_*  en Línea, sin verlas: solo los puntos de luz de sus gemas
##   vistas_*     las mismas naves sin niebla de guerra
##   carga_*      los dos Alientos a punto de disparar
extends "res://escenas/prueba_ataque_arca.gd"

const HADAL := "res://datos/cascos/hadal/diseno_%s.tres"
const CARMESI := preload("res://datos/afinaciones/carmesi_fuego.tres")
const INDIGO := preload("res://datos/afinaciones/indigo_hadal.tres")

var _afinacion := CARMESI


func salida() -> Vector3:
	return POS_ARCA + Vector3(-420, 0, 0)


func _nivel_inicial() -> int:
	return 2


func _afinacion_enemiga() -> Afinacion:
	return _afinacion


func _capturar(carpeta: String) -> void:
	_automatico = true
	disparo_automatico = false
	arcos_visibles = false
	_lineas.visible = false
	DirAccess.make_dir_recursive_absolute(carpeta)
	_texto.visible = false
	for a: Node3D in _anillos.values():
		a.visible = false
	get_window().size = Vector2i(1920, 1080)
	arca.nave.position = POS_ARCA + Vector3(0, 0, -100)
	arca.nave.rotation.y = PI * 0.75
	var naves := {"crisol": arca}
	var fila := [["martillo", MARTILLO, CARMESI, Vector3(130, 0, -100)], ["ascua", ASCUA, CARMESI, Vector3(210, 0, -100)],
			["tenebrario", TENEBRARIO, INDIGO, Vector3(0, 0, 110)], ["sepulcro", load(HADAL % "sepulcro"), INDIGO, Vector3(130, 0, 110)],
			["vigilia", load(HADAL % "vigilia"), INDIGO, Vector3(210, 0, 110)]]
	arca.afinacion = CARMESI
	AplicadorGemas.aplicar_a_todas(arca.nave, CARMESI, load("res://datos/estados_gema/funcionando.tres"))
	for f in fila:
		_afinacion = f[2]
		naves[f[0]] = _crear_quieta(f[1], f[0], POS_ARCA + f[3], PI * 0.75)
	await _esperar(2.5)
	var centro := POS_ARCA + Vector3(90, 0, 5)
	for modo in ["oscuridad", "vistas"]:
		vision.activa = modo == "oscuridad"
		await _esperar(1.5)
		await _foto_parada(carpeta, modo + "_estrategica", centro, 1100.0, -60.0)
		await _foto_parada(carpeta, modo + "_normal", centro, 520.0, -45.0)
		for n in ["crisol", "tenebrario"]:
			await _foto_parada(carpeta, "%s_%s" % [modo, n], naves[n].nave.global_position, 260.0, -30.0)
		for n in ["martillo", "sepulcro"]:
			await _foto_parada(carpeta, "%s_%s" % [modo, n], naves[n].nave.global_position + Vector3(35, 0, 0), 130.0, -30.0)
	for n in ["crisol", "tenebrario"]:
		naves[n].cargar_aliento(naves[n].nave.global_position - naves[n].nave.global_basis.z * 600.0)
	await _esperar(7.5)
	for n in ["crisol", "tenebrario"]:
		await _foto_parada(carpeta, "carga_" + n, naves[n].nave.global_position, 330.0, -30.0)
	get_tree().quit()


## Sin parar el juego: el tamaño de los puntos de luz depende de la cámara y se calcula en cada fotograma.
func _foto_parada(carpeta: String, nombre: String, punto: Vector3, distancia: float, grados: float) -> void:
	_vista(punto, distancia, grados)
	for k in 20:
		await get_tree().process_frame
	await _foto(carpeta, nombre)
