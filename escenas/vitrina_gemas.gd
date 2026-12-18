## Vitrina: muestra diseños de nave y recorre los estados de sus gemas.
## Teclas: Tab cambia de nave, F flota a escala, 1-4 estado de las gemas,
## Q/E afinación, W/S empuje, L modo silencio, A Aliento de Batis (apagón),
## espacio pausa el ciclo.
extends Node3D

@export var disenos: Array[DisenoNave] = [
	preload("res://datos/cascos/forja/diseno_ascua.tres"),
	preload("res://datos/cascos/forja/diseno_martillo.tres"),
	preload("res://datos/cascos/forja/diseno_crisol.tres"),
	preload("res://datos/cascos/diseno_vigia_carmesi.tres"),
]
## Diseños que se ponen uno al lado del otro en la vista de flota (tecla F).
@export var flota: Array[DisenoNave] = [
	preload("res://datos/cascos/forja/diseno_ascua.tres"),
	preload("res://datos/cascos/forja/diseno_martillo.tres"),
	preload("res://datos/cascos/forja/diseno_crisol.tres"),
]
## Segundos a oscuras tras disparar el Aliento de Batis (facciones 4.15).
@export var segundos_apagon: float = 5.0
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
var _naves: Array[Node3D] = []
var _modo_flota := false
var _apagon := 0.0
var _i_diseno := 0
var _i_estado := 1
var _i_afin := 0
var _empuje := 0.3
var _silencio := false
var _tiempo := 0.0
var _ciclo := true
@onready var _texto: Label = $Interfaz/Texto
@onready var _camara: Camera3D = $Camara


func _ready() -> void:
	_cargar_nave()


func _diseno() -> DisenoNave:
	return disenos[_i_diseno] if not disenos.is_empty() else null


func _cargar_nave() -> void:
	for n in _naves:
		n.queue_free()
	_naves.clear()
	_nave = null
	_apagon = 0.0
	if _modo_flota:
		# Una al lado de la otra, a escala, con la proa hacia -Z. La lista
		# se recorre al revés para que las pequeñas queden cerca de la cámara.
		var raiz := Node3D.new()
		add_child(raiz)
		var x := 0.0
		for i in range(flota.size() - 1, -1, -1):
			var d := flota[i]
			if not (d and d.casco and d.casco.modelo):
				continue
			var n: Node3D = d.casco.modelo.instantiate()
			raiz.add_child(n)
			var caja := _caja_de(n)
			x += caja.size.x * 0.5 + 6.0
			n.position.x = x - caja.get_center().x
			x += caja.size.x * 0.5
		_nave = raiz
	else:
		var d := _diseno()
		if d and d.casco and d.casco.modelo:
			_nave = d.casco.modelo.instantiate()
			add_child(_nave)
	if _nave:
		_naves.append(_nave)
		_encuadrar(_nave)
	_aplicar()


func _tiene_aliento() -> bool:
	var d := _diseno()
	if _modo_flota or d == null or d.casco == null:
		return false
	return d.casco.anclajes.any(func(a): return a.tipo == Tipos.TipoAnclaje.ALIENTO)


## Aleja la cámara según el tamaño de la nave.
func _encuadrar(nave: Node3D) -> void:
	var caja := _caja_de(nave)
	var radio := maxf(caja.size.length() * 0.5, 1.0)
	var centro := caja.get_center()
	var dir := Vector3(1.0, 0.6, 1.0).normalized()
	_camara.position = centro + dir * radio * 2.2
	_camara.look_at(centro)
	_camara.far = radio * 20.0
	# La niebla escala con la nave: si no, el Crisol desaparecería en ella.
	var entorno := $Entorno as WorldEnvironment
	if entorno and entorno.environment:
		entorno.environment.fog_density = 0.1 / radio


func _caja_de(raiz: Node) -> AABB:
	var caja := AABB()
	var primera := true
	for nodo in CascoDef._todos_los_nodos(raiz):
		if nodo is MeshInstance3D:
			var c: AABB = (nodo as MeshInstance3D).global_transform * (nodo as MeshInstance3D).get_aabb()
			caja = c if primera else caja.merge(c)
			primera = false
	return caja


func _process(delta: float) -> void:
	if _nave and not _modo_flota:
		_nave.rotate_y(delta * 0.3)
	if _apagon > 0.0:
		_apagon -= delta
		if _apagon <= 0.0:
			_aplicar()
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
		KEY_TAB:
			_i_diseno = (_i_diseno + 1) % disenos.size()
			_modo_flota = false
			_tiempo = 0.0
			_cargar_nave()
			return
		KEY_F:
			_modo_flota = not _modo_flota
			_cargar_nave()
			return
		KEY_A:
			if not _tiene_aliento():
				return
			_apagon = segundos_apagon
		KEY_1, KEY_2, KEY_3, KEY_4:
			_i_estado = evento.keycode - KEY_1
		KEY_Q:
			_i_afin = (_i_afin - 1 + afinaciones.size()) % afinaciones.size()
		KEY_E:
			_i_afin = (_i_afin + 1) % afinaciones.size()
		KEY_W:
			_empuje = minf(_empuje + 0.1, 1.0)
		KEY_S:
			_empuje = maxf(_empuje - 0.1, 0.0)
		KEY_L:
			_silencio = not _silencio
		KEY_SPACE:
			_ciclo = not _ciclo
		_:
			return
	_tiempo = 0.0
	_aplicar()


func _aplicar() -> void:
	var d := _diseno()
	var estado := estados[_i_estado]
	var afin := afinaciones[_i_afin]
	if _apagon > 0.0:
		# Aliento de Batis: el núcleo queda vacío. Todo a oscuras menos el
		# escudo (que aún no se dibuja) y el metal caliente de las chimeneas.
		estado = estados[0]
	if _nave:
		AplicadorGemas.aplicar_a_todas(_nave, afin, estado)
		var luz_casco := 0.0 if _apagon > 0.0 else (0.15 if _silencio else 1.0)
		LucesNave.fijar(_nave, LucesNave.GRUPO_LUCES, luz_casco)
		LucesNave.fijar(_nave, LucesNave.GRUPO_TOBERAS, luz_casco * lerpf(0.15, 1.0, _empuje))
		var calor := 1.5 if _apagon > 0.0 else luz_casco * estado.intensidad_emision / 2.0
		LucesNave.fijar(_nave, LucesNave.GRUPO_BRASAS, calor)
	var ruido := d.calcular_ruido(_empuje, estado) if d else 0.0
	var luz := d.calcular_luz(estado) if d else 0.0
	var aviso := "   SILENCIO" if _silencio else ""
	if _apagon > 0.0:
		aviso = "   ALIENTO: SIN ENERGÍA"
	_texto.text = "%s · %s (%s)\nEstado: %s   Empuje: %d %%%s\nRuido: %.1f   Luz: %.1f   Eco: %.1f\n\nTab nave · F flota a escala · 1-4 estado · Q/E afinación · W/S empuje · L silencio · A Aliento · espacio pausa" % [
		"Flota a escala" if _modo_flota else (d.nombre if d else "-"), afin.nombre, Tipos.Elemento.keys()[afin.elemento].capitalize(),
		NOMBRES_ESTADO[estados.find(estado)], roundi(_empuje * 100.0), aviso,
		ruido, luz, d.calcular_eco() if d else 0.0]
