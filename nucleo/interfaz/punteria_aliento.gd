## Elegir a dónde dispara la superarma de un Arca (Aliento de Batis o Apagavelas)
## sin tener naves elegidas (biblia: juego/batallas.md#interfaz-de-batalla).
## Cada pulsación del botón Aliento o de E (`siguiente`) pasa a la siguiente Arca
## propia, le centra la cámara y enseña por dónde irá el disparo:
##   clic izquierdo   dispara hacia el cursor o, sobre un enemigo a la vista, lo sigue
##   clic derecho     sale; si el Arca está cargando, cancela la carga
##   Esc              sale
## Elegir naves o apuntar bengalas también sale. Cada clic cuenta al soltar el botón:
## con los dos a la vez se está moviendo el mapa (MandoCamara).
##
## El trazo se para donde se pararía el disparo, pero solo cuenta enemigos a la vista:
## no delata a los que oculta la niebla.
##
## No tiene reglas propias: lee la escena (prueba_ataque_arca.gd o una que la
## extienda) y dispara con su `disparar_aliento`.
class_name PunteriaAliento
extends RefCounted

## Blanco: DibujoOrdenes lo multiplica por su cian, y así sale el cian entero.
const COLOR := Color(1.0, 1.0, 1.0, 0.9)
## Opacidad del trazo si el Arca no puede disparar ahora.
const ALFA_NO_LISTA := 0.35

var escena: Node
## La que se está apuntando (null = ninguna).
var arca: MotorNave

var _turno := -1
var _raton := Vector2.ZERO
var _clic := ClicRaton.new()


func _init(escena_: Node) -> void:
	escena = escena_


func activa() -> bool:
	return is_instance_valid(arca) and arca in escena.motores and escena.seleccion.is_empty() and not escena.bengalas.activa


## Pasa a la siguiente Arca de la flota y le centra la cámara.
func siguiente() -> void:
	var arcas: Array[MotorNave] = escena.arcas()
	if arcas.is_empty():
		return
	escena.bengalas.cancelar()
	_turno = (_turno + 1) % arcas.size()
	arca = arcas[_turno]
	_clic.olvidar()
	_raton = escena.get_viewport().get_mouse_position()
	MandoCamara.ir_a(escena._camara, arca.nave.global_position)


func cancelar() -> void:
	arca = null


## Trata el ratón y Esc mientras se apunta. Devuelve true si el evento ya está atendido.
func entrada(e: InputEvent) -> bool:
	if e is InputEventMouseMotion:
		_raton = e.position
		return false
	if not activa():
		return false
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		cancelar()
		return true
	var paso := _clic.paso(e)
	if paso != ClicRaton.Paso.HECHO:
		return paso == ClicRaton.Paso.A_MEDIAS
	_raton = e.position
	if e.button_index == MOUSE_BUTTON_LEFT:
		_disparar()
	elif _cargando():
		_arm().cancelar_aliento()
	else:
		cancelar()
	return true


func _disparar() -> void:
	var enemigo := _enemigo()
	var punto: Variant = _punto(enemigo)
	if punto != null and escena.disparar_aliento(arca, punto, enemigo):
		cancelar()


func _arm() -> ArmamentoNave:
	return ArmamentoNave.de(arca.nave)


func _cargando() -> bool:
	return _arm().estado_aliento == ArmamentoNave.EstadoAliento.CARGANDO


## El enemigo a la vista bajo el cursor (null si no hay). Una marca de sonar no
## vale: seguirla diría dónde está de verdad.
func _enemigo() -> Node3D:
	var n: Node3D = escena.enemigo_bajo_raton(_raton)
	return n if n and escena.a_la_vista(n) else null


func _punto(enemigo: Node3D) -> Variant:
	return ArmamentoNave.centro_global_de(enemigo) if enemigo else escena._punto_bajo_raton(_raton)


## Qué se puede hacer ahora, para el aviso de la interfaz ("" si no se apunta).
func ayuda() -> String:
	if not activa():
		return ""
	var arm := _arm()
	var quien := "%s · %s" % [arca.nave.name, arm.nombre_superarma()]
	if _cargando():
		return "%s: cargando, %.0f s · clic der. cancela la carga · E: siguiente Arca" % [quien, ceilf(arm.segundos_aliento())]
	if not arm.aliento_listo():
		return "%s: aún no puede disparar, %.0f s · clic der. sale · E: siguiente Arca" % [quien, ceilf(maxf(arm.segundos_aliento(), arm.segundos_sin_energia()))]
	return "%s: clic izq. dispara hacia el cursor · clic der. sale · E: siguiente Arca" % quien


## Añade a `lineas` el camino del disparo. Mientras carga, el que saldría con la proa
## como está; si no, el que saldría hacia el cursor.
func dibujar(lineas: DibujoOrdenes) -> void:
	if not activa():
		cancelar()
		return
	var dir := arca.proa()
	if not _cargando():
		var punto: Variant = _punto(_enemigo())
		if punto == null:
			return
		dir = punto - arca.nave.global_position
	dir.y = 0.0
	if dir.length() < 1.0 and not _cargando():
		return
	var arm := _arm()
	var def: AlientoDef = arm.superarma()
	var t := trayecto(dir.normalized())
	var largo: float = t.desde.distance_to(t.hasta)
	var color := COLOR if arm.aliento_listo() or _cargando() else Color(COLOR, ALFA_NO_LISTA)
	if def is ApagavelasDef:
		lineas.banda(t.desde, t.hasta, def.radio_inicial, def.radio_a(largo), color)
		return
	lineas.banda(t.desde, t.hasta, def.ancho_haz * 0.5, def.ancho_haz * 0.5, color)
	if t.choca:
		lineas.circulo(t.hasta, def.radio_explosion_a(largo), color)


## Por dónde iría el disparo con la proa mirando a `dir`: `desde` la boca `hasta` lo
## primero que lo para, y si `choca` con algo o se pierde en el agua.
func trayecto(dir: Vector3) -> Dictionary:
	var arm := _arm()
	var def: AlientoDef = arm.superarma()
	var boca := arm.boca_superarma()
	# La nave gira sobre su centro: la boca queda delante, a la misma distancia.
	var desde := arca.nave.global_position + dir * MotorNave.distancia_plana(boca, arca.nave.global_position)
	desde.y = boca.y
	var hasta := desde + dir * def.alcance_max
	var roca: Variant = RocaBatalla.corte_proyectil(desde, hasta, 0.0)
	var choca := roca != null
	if choca:
		hasta = roca
	# La Apagavelas atraviesa las naves.
	if not def is ApagavelasDef:
		var golpe := ArmamentoNave.choque_segmento(escena.get_tree(), desde, hasta, arca.nave, arm.bando, def.ancho_haz * 0.5, escena.a_la_vista)
		if not golpe.is_empty():
			hasta = golpe.punto
			choca = true
	return {"desde": desde, "hasta": hasta, "choca": choca}
