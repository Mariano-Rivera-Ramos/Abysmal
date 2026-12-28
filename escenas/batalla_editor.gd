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


func _nivel_inicial() -> int:
	return AjustesEditor.dificultad


func _guardar_dificultad(i: int) -> void:
	AjustesEditor.dificultad = i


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
	return FlotaJugador.equipar(lista, Capturas.argumento("--capturas") != "")


func crear_flota(n: int) -> void:
	super(n)
	# Sin grupo: con él, irían a su puesto de la formación.
	GrupoFlota.sacar(motores, grupos)
	for i in motores.size():
		var nave := motores[i].nave
		nave.position = Vector3(_propias[i].posicion.x, nave.position.y, _propias[i].posicion.z)
		nave.rotation.y = _propias[i].rumbo
		motores[i].parar()
	_pivote.position = centro_flota() * Vector3(1, 0, 1)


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

func _guion_capturas() -> String:
	return "res://escenas/capturas/editor.gd"
