## Vitrina: muestra un diseño de nave y recorre los estados de sus gemas.
## Teclas: 1-4 cambian el estado, Q/E cambian la afinación, espacio pausa el ciclo.
extends Node3D

@export var diseno: DisenoNave = preload("res://datos/cascos/diseno_vigia_carmesi.tres")
@export var afinaciones: Array[Afinacion] = [
	preload("res://datos/afinaciones/carmesi_fuego.tres"),
	preload("res://datos/afinaciones/zafiro_hielo.tres"),
]
@export var estados: Array[EstadoGemaDef] = [
	preload("res://datos/estados_gema/apagada.tres"),
	preload("res://datos/estados_gema/funcionando.tres"),
	preload("res://datos/estados_gema/sobrecargada.tres"),
	preload("res://datos/estados_gema/danada.tres"),
]
@export var segundos_por_estado: float = 2.5

const NOMBRES_ESTADO := ["Apagada", "Funcionando", "Sobrecargada", "Dañada"]

var _nave: Node3D
var _i_estado := 1
var _i_afin := 0
var _tiempo := 0.0
var _ciclo := true
@onready var _texto: Label = $Interfaz/Texto


func _ready() -> void:
	if diseno and diseno.casco and diseno.casco.modelo:
		_nave = diseno.casco.modelo.instantiate()
		add_child(_nave)
	_aplicar()


func _process(delta: float) -> void:
	if _nave:
		_nave.rotate_y(delta * 0.3)
	if not _ciclo:
		return
	_tiempo += delta
	if _tiempo >= segundos_por_estado:
		_tiempo = 0.0
		_i_estado = (_i_estado + 1) % estados.size()
		_aplicar()


func _unhandled_input(evento: InputEvent) -> void:
	if not (evento is InputEventKey and evento.pressed):
		return
	match evento.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			_i_estado = evento.keycode - KEY_1
		KEY_Q:
			_i_afin = (_i_afin - 1 + afinaciones.size()) % afinaciones.size()
		KEY_E:
			_i_afin = (_i_afin + 1) % afinaciones.size()
		KEY_SPACE:
			_ciclo = not _ciclo
		_:
			return
	_tiempo = 0.0
	_aplicar()


func _aplicar() -> void:
	var estado := estados[_i_estado]
	var afin := afinaciones[_i_afin]
	if _nave:
		AplicadorGemas.aplicar_a_todas(_nave, afin, estado)
	var ruido := diseno.calcular_ruido(0.0, estado) if diseno else 0.0
	var luz := diseno.calcular_luz(estado) if diseno else 0.0
	_texto.text = "%s · %s (%s)\nEstado: %s\nRuido: %.1f   Luz: %.1f   Eco: %.1f\n\n1-4 estado · Q/E afinación · espacio pausa" % [
		diseno.nombre if diseno else "-", afin.nombre, Tipos.Elemento.keys()[afin.elemento].capitalize(),
		NOMBRES_ESTADO[_i_estado], ruido, luz, diseno.calcular_eco() if diseno else 0.0]
