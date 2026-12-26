## Dibujo animado de cómo se comporta el enemigo en un rango (RangoDef.Conducta),
## visto desde arriba: tu flota a la izquierda, con el arco de lo que ve, y la enemiga
## a la derecha. Cada nave es una punta de flecha, como en DibujoFormacion.
class_name DibujoRango
extends Control

const COLOR_GUIA := Color(0.45, 0.6, 0.65, 0.7)
## Tamaño del dibujo en sus propias unidades, con el (0, 0) en el centro; se estira
## hasta llenar el control.
const COMPLETO := Vector2(360.0, 230.0)
const GROSOR := 2.5
const TU_FLOTA := Vector2(-140.0, 20.0)
## Puestos de una flota que mira a la derecha y media anchura de cada nave.
const PUESTOS: Array[Vector2] = [Vector2(0, 0), Vector2(-18, -26), Vector2(-18, 26)]
const TAMANOS: Array[float] = [13.0, 7.0, 7.0]
## Lo que tarda un disparo en llegar y cada cuánto sale otro (s).
const VUELO := 0.5
const CADENCIA := 0.9
## Lo que tarda en aparecer o irse una flota que no vuelve a donde empezó (s).
const FUNDIDO := 0.5

## Para cada conducta:
##   vision    radio del arco de tu flota (0 = sin arco)
##   patrulla  los dos extremos de su ronda (vacío = no patrulla)
##   tramos    [segundo, dónde está la flota enemiga, a qué punto mira]; el último
##             cierra el ciclo
##   aviso     segundo en que sabe de ti
##   oye       una onda sale de tu flota y le llega en el `aviso`
##   fuego     entre qué segundos se dispara
const GUIONES := {
	RangoDef.Conducta.AL_ENTRAR_EN_ALCANCE: {
		"vision": 195.0,
		"patrulla": [Vector2(30, -62), Vector2(110, 62)],
		"tramos": [
			[0.0, Vector2(110, 62), Vector2(30, -62)],
			[3.0, Vector2(30, -62), Vector2(-50, -186)],
			[3.6, Vector2(30, -62), TU_FLOTA],
			[6.8, Vector2(30, -62), TU_FLOTA],
			[7.4, Vector2(30, -62), Vector2(110, 62)],
			[10.4, Vector2(110, 62), Vector2(190, 186)],
			[11.0, Vector2(110, 62), Vector2(30, -62)],
		],
		"aviso": 3.0, "oye": false, "fuego": [3.6, 6.8],
	},
	RangoDef.Conducta.AL_ENTERARSE: {
		"vision": 95.0,
		"patrulla": [Vector2(80, -66), Vector2(80, 62)],
		"tramos": [
			[0.0, Vector2(80, 62), Vector2(80, -66)],
			[2.6, Vector2(80, -66), Vector2(80, -194)],
			[3.2, Vector2(80, -66), Vector2(80, 62)],
			[4.6, Vector2(80, 0), Vector2(80, 62)],
			[5.2, Vector2(80, 0), TU_FLOTA],
			[6.4, Vector2(20, 5), TU_FLOTA],
			[9.4, Vector2(20, 5), TU_FLOTA],
			[10.0, Vector2(20, 5), Vector2(80, 62)],
			[11.4, Vector2(80, 62), Vector2(140, 119)],
			[12.0, Vector2(80, 62), Vector2(80, -66)],
		],
		"aviso": 4.6, "oye": true, "fuego": [6.4, 9.4],
	},
	RangoDef.Conducta.BUSCA_Y_DESTRUYE: {
		"vision": 0.0,
		"patrulla": [],
		"tramos": [
			[0.0, Vector2(150, -70), Vector2(105, 45)],
			[2.0, Vector2(105, 45), Vector2(60, 160)],
			[2.6, Vector2(105, 45), Vector2(50, -40)],
			[4.2, Vector2(50, -40), Vector2(-5, -125)],
			[4.8, Vector2(50, -40), TU_FLOTA],
			[6.0, Vector2(0, -15), TU_FLOTA],
			[10.0, Vector2(-20, -10), TU_FLOTA],
		],
		"aviso": 4.2, "oye": false, "fuego": [5.0, 9.4],
	},
}

var conducta := RangoDef.Conducta.AL_ENTRAR_EN_ALCANCE

var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(delta: float) -> void:
	_t = fmod(_t + delta, GUIONES[conducta].tramos[-1][0])
	queue_redraw()


func _draw() -> void:
	var guion: Dictionary = GUIONES[conducta]
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * minf(size.x / COMPLETO.x, size.y / COMPLETO.y))
	if guion.vision > 0.0:
		_arco_a_trazos(TU_FLOTA, guion.vision)
	if not guion.patrulla.is_empty():
		_ronda(guion.patrulla[0], guion.patrulla[1])
	if guion.oye and _t < guion.aviso:
		var onda: float = 1.0 - (guion.aviso - _t)
		if onda > 0.0:
			var hasta := TU_FLOTA.distance_to(_flota_en(guion.tramos, guion.aviso).origin)
			draw_arc(TU_FLOTA, hasta * onda, -PI * 0.5, PI * 0.5, 48, Color(EfectosArmas.COLOR_PROPIO, 1.0 - onda * 0.6), 1.5, true)
	var mia := Transform2D(0.0, TU_FLOTA)
	var suya := _flota_en(guion.tramos, _t)
	_flota(mia, EfectosArmas.COLOR_PROPIO)
	_flota(suya, Color(EfectosArmas.COLOR_ENEMIGO, _opacidad(guion.tramos)))
	if _t >= guion.aviso and _t < guion.fuego[1]:
		_aviso(suya.origin + Vector2(0, -34))
	if _t >= guion.fuego[0] and _t < guion.fuego[1]:
		var desde_que_tiran: float = _t - guion.fuego[0]
		_disparo(suya.origin, TU_FLOTA, desde_que_tiran, EfectosArmas.COLOR_ENEMIGO)
		_disparo(TU_FLOTA, suya.origin, desde_que_tiran - CADENCIA * 0.5, EfectosArmas.COLOR_PROPIO)


## Dónde está y hacia dónde mira la flota enemiga en el segundo `t`.
static func _flota_en(tramos: Array, t: float) -> Transform2D:
	var i := 1
	while i < tramos.size() - 1 and t > tramos[i][0]:
		i += 1
	var a: Array = tramos[i - 1]
	var b: Array = tramos[i]
	var avance := smoothstep(a[0], b[0], t)
	var rumbo_a: float = (a[2] - a[1]).angle()
	var rumbo_b: float = (b[2] - b[1]).angle()
	return Transform2D(lerp_angle(rumbo_a, rumbo_b, avance), a[1].lerp(b[1], avance))


func _opacidad(tramos: Array) -> float:
	if tramos[0][1] == tramos[-1][1]:
		return 1.0
	return clampf(minf(_t, tramos[-1][0] - _t) / FUNDIDO, 0.0, 1.0)


func _flota(donde: Transform2D, color: Color) -> void:
	for i in PUESTOS.size():
		var t := TAMANOS[i]
		DibujoFormacion.punta(self, donde * (PUESTOS[i] + Vector2(t, 0)), donde.x, t * 2.0, t, color, GROSOR + t * 0.1)


func _arco_a_trazos(centro: Vector2, radio: float) -> void:
	const TRAZO := 8.0
	var paso := TRAZO / radio
	var angulo := -PI * 0.5
	while angulo < PI * 0.5:
		draw_arc(centro, radio, angulo, angulo + paso, 4, Color(EfectosArmas.COLOR_PROPIO, 0.6), 1.5, true)
		angulo += paso * 2.0


## La línea entre los dos extremos y una flecha curva a cada lado: va y vuelve.
func _ronda(a: Vector2, b: Vector2) -> void:
	draw_dashed_line(a, b, COLOR_GUIA, 1.5, 7.0)
	for extremos: Array in [[a, b], [b, a]]:
		var recorrido: Vector2 = extremos[1] - extremos[0]
		var lado := -recorrido.normalized().orthogonal()
		var desde: Vector2 = extremos[0] + recorrido * 0.2 + lado * 40.0
		var hasta: Vector2 = extremos[0] + recorrido * 0.8 + lado * 40.0
		var tiron := (desde + hasta) * 0.5 + lado * 24.0
		var curva := PackedVector2Array()
		for i in 17:
			var w := i / 16.0
			curva.append(desde.lerp(tiron, w).lerp(tiron.lerp(hasta, w), w))
		draw_polyline(curva, COLOR_GUIA, 2.0, true)
		DibujoFormacion.punta(self, hasta, tiron.direction_to(hasta), 8.0, 6.0, COLOR_GUIA, 2.0)


## La flota enemiga sabe de ti.
func _aviso(donde: Vector2) -> void:
	draw_line(donde + Vector2(0, -14), donde + Vector2(0, -4), EfectosArmas.COLOR_ENEMIGO, 3.0, true)
	draw_circle(donde + Vector2(0, 2), 2.0, EfectosArmas.COLOR_ENEMIGO)


## Un disparo cada CADENCIA segundos; `t`, segundos desde el primero.
func _disparo(desde: Vector2, hasta: Vector2, t: float, color: Color) -> void:
	var vuelo := fmod(t, CADENCIA) / VUELO
	if t < 0.0 or vuelo > 1.0:
		return
	var dir := desde.direction_to(hasta)
	var bala := (desde + dir * 18.0).lerp(hasta - dir * 18.0, vuelo)
	draw_line(bala - dir * 5.0, bala + dir * 5.0, color, 2.5, true)
