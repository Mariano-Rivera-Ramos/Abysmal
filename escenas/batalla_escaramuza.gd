## Escaramuza: una batalla rápida contra la IA en un mapa generado, igual para los
## dos bandos (nucleo/ambiente/mapa_escaramuza.gd). El mapa y las flotas salen de
## AjustesEscaramuza, que se elige en escaramuza.tscn; la dificultad, de AjustesBatalla.
##
## Tú sales al oeste y el enemigo al este, cada uno con el Arca de su facción y sus escoltas.
## Lo demás es como en batalla_defensa.gd: la IA estándar sabe de dónde sales y
## va a por ti, pero solo persigue lo que oye o ve. Se gana al hundir el Arca
## enemiga y se pierde al quedarse sin naves.
##
## Las teclas que en las escenas de prueba cambian o destapan la batalla (quitar
## la niebla, parar a la IA, reponer naves...) aquí no hacen nada.
##
## Capturas: godot --path . res://escenas/batalla_escaramuza.tscn -- --capturas=<carpeta>
## Con --propia=hadal y --enemiga=hadal se eligen las facciones de las capturas.
extends "res://escenas/batalla_defensa.gd"

const CARMESI := preload("res://datos/afinaciones/carmesi_fuego.tres")
const TECLAS_DE_PRUEBA: Array[Key] = [KEY_J, KEY_L, KEY_N, KEY_R, KEY_T, KEY_V, KEY_X, KEY_Z]

var mapa: MapaEscaramuza
var _faccion := FlotaJugador.faccion


func _init() -> void:
	pantalla_previa = "res://escenas/escaramuza.tscn"
	texto_previa = "Cambiar mapa o flotas"
	if Capturas.argumento("--propia") != "":
		_faccion = Capturas.argumento("--propia")
	if Capturas.argumento("--enemiga") != "":
		AjustesEscaramuza.faccion_enemiga = Capturas.argumento("--enemiga")


## El mapa generado ocupa el sitio del de prueba antes de que este se prepare.
func _enter_tree() -> void:
	if mapa:
		return
	var viejo := $MapaPrueba
	remove_child(viejo)
	viejo.free()
	mapa = AjustesEscaramuza.crear_mapa()
	mapa.name = "MapaPrueba"
	add_child(mapa)
	move_child(mapa, 0)


func _avisar_ataque() -> void:
	_avisar("La flota enemiga sale del este. Hunde su Arca: %s." % _diseno_arca().casco.nombre, 8.0)


func _texto_victoria() -> String:
	return "%s enemigo destruido" % _diseno_arca().casco.nombre


# --- Flotas y salidas -----------------------------------------------------------------

func salida() -> Vector3:
	return mapa.salida_propia


func pos_arca() -> Vector3:
	return mapa.salida_enemiga


## Las tuyas, con los módulos de su clase en el astillero; las del enemigo salen de
## fábrica. Las capturas, siempre de fábrica.
func _disenos_flota(_n: int) -> Array[DisenoNave]:
	var lista: Array[DisenoNave] = [AjustesEscaramuza.arca(_faccion)]
	lista.append_array(AjustesEscaramuza.escoltas(_faccion, AjustesEscaramuza.propias))
	return FlotaJugador.equipar(lista, Capturas.argumento("--capturas") != "")


func _disenos_armada() -> Array[DisenoNave]:
	return AjustesEscaramuza.escoltas(AjustesEscaramuza.faccion_enemiga, AjustesEscaramuza.enemigas)


func _diseno_arca() -> DisenoNave:
	return AjustesEscaramuza.arca(AjustesEscaramuza.faccion_enemiga)


## Cada facción con su color. Si las dos son la misma, el enemigo lleva el del
## elemento contrario, para distinguir las flotas.
func _afinacion_enemiga() -> Afinacion:
	var suya := _diseno_arca().afinacion
	if AjustesEscaramuza.faccion_enemiga != _faccion:
		return suya
	return ZAFIRO if suya == CARMESI else CARMESI


func _ronda_ataque() -> Array[Vector3]:
	var s := salida()
	return [s, s + Vector3(0, 0, 350), s + Vector3(0, 0, -350), s + Vector3(400, 0, 0)]


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.keycode in TECLAS_DE_PRUEBA:
		return
	super(e)


# --- Capturas ------------------------------------------------------------------------

func _guion_capturas() -> String:
	return "res://escenas/capturas/escaramuza.gd"
