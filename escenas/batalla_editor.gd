## La batalla del editor de naves: las que se colocaron en editor.tscn, cada una en
## su sitio y con su rumbo (AjustesEditor). Las enemigas se quedan quietas y no
## atacan: solo su antiproximidad tira a los torpedos. Tus naves salen sueltas, sin
## formación, y se mandan como en prueba_ui_batalla.gd. Se gana al hundir todas las
## enemigas; desde la pausa y desde el final se vuelve al editor.
##
## Capturas: godot --path . res://escenas/batalla_editor.tscn -- --capturas=<carpeta>
extends "res://escenas/prueba_ui_batalla.gd"

var _propias := AjustesEditor.de_bando(0)
var _rivales := AjustesEditor.de_bando(1)
var _objetivos: Array[ArmamentoNave] = []


func _init() -> void:
	pantalla_previa = "res://escenas/editor.tscn"
	texto_previa = "Volver al editor"
	nombre_objetivo = "Flota enemiga"


func _ready() -> void:
	super()
	if not _automatico and _nivel != AjustesEditor.dificultad:
		reiniciar_con_dificultad(AjustesEditor.dificultad)


func reiniciar_con_dificultad(i: int) -> void:
	AjustesEditor.dificultad = i
	super(i)


func objetivos() -> Array[ArmamentoNave]:
	return _objetivos


func _objetivo_cumplido() -> bool:
	return enemigos().is_empty()


func _texto_victoria() -> String:
	return "Flota enemiga destruida"


# --- Naves -----------------------------------------------------------------------------

## Tus naves, con los módulos de su clase en el astillero; en las capturas, de fábrica.
func _disenos_flota(_n: int) -> Array[DisenoNave]:
	var lista: Array[DisenoNave] = []
	for c in _propias:
		lista.append(c.diseno)
	return FlotaJugador.equipar(lista, _argumento("--capturas") != "")


func crear_flota(n: int) -> void:
	super(n)
	# Sin grupo: con él, irían a su puesto de la formación.
	GrupoFlota.sacar(motores, grupos)
	for i in motores.size():
		var nave := motores[i].nave
		nave.position = Vector3(_propias[i].posicion.x, nave.position.y, _propias[i].posicion.z)
		nave.rotation.y = _propias[i].rumbo
		motores[i].parar()
	_pivote.position = _centro_flota() * Vector3(1, 0, 1)


## El Arca de las demás batallas es aquí la primera enemiga, sea de la clase que sea.
func _crear_arca() -> void:
	arca = _crear_rival(0)


func _crear_rival(i: int) -> ArmamentoNave:
	var c := _rivales[i]
	return _crear_quieta(c.diseno, "%s rival %d" % [c.diseno.casco.nombre, i + 1], c.posicion + Vector3(0, PLANO, 0), c.rumbo)


func _crear_enemigas() -> void:
	_objetivos = [arca]
	for i in range(1, _rivales.size()):
		var arm := _crear_rival(i)
		_objetivos.append(arm)
		enemigas.append(MotorNave.de(arm.nave))


# --- Capturas --------------------------------------------------------------------------

## Las naves donde se pusieron, sin niebla; luego tu flota ataca y se comprueba que las
## enemigas ni se mueven ni disparan.
func _capturar(carpeta: String) -> void:
	_automatico = true
	DirAccess.make_dir_recursive_absolute(carpeta)
	get_window().size = Vector2i(1920, 1080)
	await _esperar(0.5)
	reiniciar_con_dificultad(0)
	vision.activa = false
	await _esperar(1.0)
	_vista(_centro_flota().lerp(arca.nave.global_position, 0.5), 1400.0, -60.0)
	await _esperar(1.0)
	await _foto(carpeta, "01_al_empezar")
	_vista(_centro_flota(), 450.0, -40.0)
	await _esperar(1.0)
	await _foto(carpeta, "01_de_cerca")
	_vista(_centro_flota().lerp(arca.nave.global_position, 0.5), 1400.0, -60.0)
	vision.activa = true
	atacar(arca.nave, GrupoFlota.TODA)
	_automatico = false
	await _esperar(25.0)
	await _foto(carpeta, "02_atacando")
	var movidas := 0
	var disparos := 0
	for i in _rivales.size():
		if not _objetivos[i].esta_hundida:
			movidas += int(MotorNave.distancia_plana(_objetivos[i].nave.global_position, _rivales[i].posicion) > 1.0)
		disparos += _objetivos[i].disparos_hechos
	print("Enemigas movidas: %d · disparos enemigos: %d · a flote: %d de %d" % [movidas, disparos, enemigos().size(), _rivales.size()])
	hud.pausar()
	await _foto(carpeta, "03_pausa")
	get_tree().quit()
